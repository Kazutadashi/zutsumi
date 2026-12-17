// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the sleep module, from saving events to reading them back,
/// with real files in temporary folders.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/module.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/sleep/sleep_actions.dart';
import 'package:zutsumi/modules/sleep/sleep_log.dart';
import 'package:zutsumi/modules/sleep/sleep_module.dart';
import 'package:zutsumi/modules/sleep/time_span_bar.dart';
import 'package:zutsumi/modules/sleep/sleep_moment.dart';
import 'package:zutsumi/modules/sleep/sleep_times.dart';

final DateTime monday = DateTime(2026, 11, 16);
final DateTime tuesday = DateTime(2026, 11, 17);
const String mondayText = '2026-11-16';
const String tuesdayText = '2026-11-17';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;
  late SleepActions actions;

  SleepLog currentLog() => SleepLog.fromEvents(appState.eventLog!.events);

  Future<SleepLog> logFromDisk() async {
    await appState.reloadEvents();
    return currentLog();
  }

  Future<void> wokeUp(DateTime day, ClockTime time) {
    return actions.recordMoment(
      kind: MomentKind.wokeUp,
      day: day,
      at: wakeUpMoment(day, time),
    );
  }

  Future<void> fellAsleep(DateTime day, ClockTime time, ClockTime? woke) {
    return actions.recordMoment(
      kind: MomentKind.fellAsleep,
      day: day,
      at: fellAsleepMoment(day, time, woke),
    );
  }

  setUp(() async {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
    appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await appState.load();
    await appState.chooseLinuxDataFolder(dataFolder.path);
    actions = SleepActions(appState);
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  test('a bedtime after midnight is saved for the day before', () async {
    await wokeUp(monday, const ClockTime(7, 0));
    await fellAsleep(monday, const ClockTime(1, 0), const ClockTime(7, 0));

    final file = File('${dataFolder.path}/events/events.jsonl');
    final event =
        jsonDecode(file.readAsLinesSync().last) as Map<String, Object?>;
    expect(event['module'], 'sleep');
    expect(event['type'], 'fell_asleep_recorded');
    final data = event['data'] as Map<String, Object?>;
    expect(data['date'], mondayText);
    // The moment itself is on the next calendar day.
    expect(data['at'] as String, startsWith('2026-11-17T01:00:00'));

    final bedtime = (await logFromDisk()).fellAsleepOf(mondayText)!;
    expect(bedtime.clock, const ClockTime(1, 0));
    expect(bedtime.isAfterMidnight, isTrue);
    expect(bedtime.calendarDate, tuesdayText);
  });

  test('a bedtime before midnight stays on the same day', () async {
    await wokeUp(monday, const ClockTime(7, 0));
    await fellAsleep(monday, const ClockTime(23, 15), const ClockTime(7, 0));

    final bedtime = (await logFromDisk()).fellAsleepOf(mondayText)!;
    expect(bedtime.isAfterMidnight, isFalse);
  });

  test('sleep before a day: last bedtime to this wake-up', () async {
    await fellAsleep(monday, const ClockTime(23, 30), const ClockTime(7, 0));
    await wokeUp(tuesday, const ClockTime(6, 45));

    final log = await logFromDisk();
    expect(log.sleepBefore(tuesdayText), const Duration(hours: 7, minutes: 15));
    expect(log.sleepBefore(mondayText), isNull);
  });

  test('changing, deleting and restoring a wake-up', () async {
    await wokeUp(monday, const ClockTime(7, 0));
    final wakeUp = currentLog().wakeUpOn(mondayText)!;

    await actions.changeMoment(
      wakeUp,
      wakeUpMoment(monday, const ClockTime(6, 30)),
    );
    expect(
      (await logFromDisk()).wakeUpOn(mondayText)!.clock,
      const ClockTime(6, 30),
    );

    await actions.deleteMoment(wakeUp);
    expect((await logFromDisk()).wakeUpOn(mondayText), isNull);
    await actions.restoreMoment(wakeUp);
    expect((await logFromDisk()).wakeUpOn(mondayText), isNotNull);
  });

  test('the latest wake-up and bedtime give the starting guesses', () async {
    expect(currentLog().latest(MomentKind.wokeUp), isNull);
    await wokeUp(monday, const ClockTime(7, 0));
    await wokeUp(tuesday, const ClockTime(6, 15));

    final log = await logFromDisk();
    expect(log.latest(MomentKind.wokeUp)!.clock, const ClockTime(6, 15));
    expect(log.latest(MomentKind.fellAsleep), isNull);
  });

  test('naps are listed earliest first', () async {
    for (final start in [const ClockTime(16, 0), const ClockTime(13, 0)]) {
      await actions.recordNap(
        day: monday,
        period: napPeriod(
          monday,
          start,
          ClockTime(start.hour, start.minute + 20),
        ),
      );
    }

    final naps = (await logFromDisk()).napsOn(mondayText);
    expect(naps.map((nap) => nap.startClock), [
      const ClockTime(13, 0),
      const ClockTime(16, 0),
    ]);
  });

  group('home tile', () {
    const module = SleepModule();

    test('shows "–" until something is logged', () {
      expect(
        describeTile(module.homeTile(appState, currentDay(monday), monday)),
        '– | Not logged yet',
      );
      expect(module.weekRows(appState, currentDay(monday)), isEmpty);
    });

    test('the night before, awake since, and the usual', () async {
      await fellAsleep(
        DateTime(2026, 11, 15),
        const ClockTime(22, 0),
        const ClockTime(6, 0),
      );
      await wokeUp(monday, const ClockTime(6, 0));
      await fellAsleep(monday, const ClockTime(23, 0), const ClockTime(7, 0));
      await wokeUp(tuesday, const ClockTime(6, 30));

      final morning = DateTime(2026, 11, 17, 9, 15);
      final tile = module.homeTile(appState, currentDay(morning), morning);
      expect(
        describeTile(tile),
        '7 h 30 min slept | Awake for 2 h 45 min, Avg (7 nights) 8 h',
      );
      // The night is drawn as a bar.
      expect(tile.mark, isNotNull);
      final row = module.weekRows(appState, currentDay(morning)).single;
      expect(row.label, 'Sleep (h)');
      expect(row.cells.last, '7.5');
    });

    test('at 01:00 it is the new day, whose night is not over', () async {
      await fellAsleep(
        DateTime(2026, 11, 15),
        const ClockTime(23, 0),
        const ClockTime(7, 0),
      );
      await wokeUp(monday, const ClockTime(7, 0));
      final lateNight = DateTime(2026, 11, 17, 1, 0);

      expect(
        describeTile(
          module.homeTile(appState, currentDay(lateNight), lateNight),
        ),
        '– | Not logged yet, Avg (7 nights) 8 h',
      );
    });

    test('a bedtime after midnight is the day before\'s', () async {
      await fellAsleep(
        DateTime(2026, 11, 15),
        const ClockTime(23, 0),
        const ClockTime(7, 0),
      );
      await wokeUp(monday, const ClockTime(7, 0));
      await fellAsleep(monday, const ClockTime(1, 0), const ClockTime(7, 0));
      final lateNight = DateTime(2026, 11, 17, 2, 0);

      expect(
        describeTile(
          module.homeTile(appState, currentDay(lateNight), lateNight),
        ),
        '– | Wake-up not logged, Avg (7 nights) 8 h',
      );
    });
  });

  test('invalid sleep data from other tools is counted', () async {
    await appState.writeEvent(
      module: 'sleep',
      type: 'woke_up_recorded',
      data: {'date': mondayText, 'at': 'this morning'},
    );
    await appState.writeEvent(
      module: 'sleep',
      type: 'nap_recorded',
      data: {
        'date': mondayText,
        // Ends before it starts.
        'started_at': '2026-11-16T15:00:00.000+00:00',
        'ended_at': '2026-11-16T14:00:00.000+00:00',
      },
    );

    final log = await logFromDisk();
    expect(log.invalidCount, 2);
    expect(log.wakeUpOn(mondayText), isNull);
  });

  test('clock times are shown as lived, in any time zone', () async {
    await appState.writeEvent(
      module: 'sleep',
      type: 'fell_asleep_recorded',
      data: {'date': mondayText, 'at': '2026-11-17T00:30:00.000+09:00'},
    );

    final bedtime = (await logFromDisk()).fellAsleepOf(mondayText)!;
    expect(bedtime.clock, const ClockTime(0, 30));
    expect(bedtime.calendarDate, tuesdayText);
  });
}

/// Writes a home tile as `value note | its note (or what its empty bar
/// says), then each row as "label value"`, for comparing.
String describeTile(HomeTile tile) {
  final mark = tile.mark;
  final note = tile.note ?? (mark is TimeSpanBar ? mark.emptyLabel : null);
  return '${tile.value}${tile.valueNote == null ? '' : ' ${tile.valueNote}'} | '
      '${[if (note != null) note, for (final row in tile.rows) '${row.label} ${row.value}'].join(', ')}';
}
