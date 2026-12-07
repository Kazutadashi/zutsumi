// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the habits module: saving habits and days, the ✓ / ✗
/// cycle, the home tiles, and the grid.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/module.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/habits/habit_actions.dart';
import 'package:zutsumi/modules/habits/habit_log.dart';
import 'package:zutsumi/modules/habits/habits_module.dart';
import 'package:zutsumi/modules/habits/habit_marks.dart';
import 'package:zutsumi/modules/habits/screens/habits_screen.dart';
import 'package:material_ui/material_ui.dart';

const String day = '2026-11-17';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;
  late HabitActions actions;

  HabitLog currentLog() => HabitLog.fromEvents(appState.eventLog!.events);

  Future<HabitLog> logFromDisk() async {
    await appState.reloadEvents();
    return currentLog();
  }

  Future<void> setUpApp() async {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
    appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await appState.load();
    await appState.chooseLinuxDataFolder(dataFolder.path);
    actions = HabitActions(appState);
  }

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  group('data', () {
    setUp(setUpApp);

    test('a new habit is a yes/no habit, once a day', () async {
      await actions.createHabit(' Read 10 pages ');

      final file = File('${dataFolder.path}/events/events.jsonl');
      final event =
          jsonDecode(file.readAsLinesSync().last) as Map<String, Object?>;
      expect(event['module'], 'habits');
      expect(event['type'], 'habit_created');
      expect(event['data'], {
        'name': 'Read 10 pages',
        'value_type': 'yes_no',
        'frequency': {'times': 1, 'per_days': 1},
      });
      expect((await logFromDisk()).shownHabits.single.name, 'Read 10 pages');
    });

    test(
      'a description says what a short name means, and can be cleared',
      () async {
        await actions.createHabit('Anki', description: ' Review the cards ');
        var habit = (await logFromDisk()).shownHabits.single;
        expect(habit.description, 'Review the cards');

        await actions.changeHabit(
          habit,
          habit.name,
          habit.color,
          newDescription: 'Review the day\'s cards',
        );
        habit = (await logFromDisk()).shownHabits.single;
        expect(habit.description, 'Review the day\'s cards');

        await actions.changeHabit(
          habit,
          habit.name,
          habit.color,
          newDescription: '',
        );
        expect((await logFromDisk()).shownHabits.single.description, isNull);
      },
    );

    test('tapping a day cycles: nothing, done, not done, nothing', () async {
      final habitId = (await actions.createHabit('Read')).id;

      expect(currentLog().markOn(habitId, day), DayMark.none);
      await actions.cycleDay(habitId, day, currentLog());
      expect((await logFromDisk()).markOn(habitId, day), DayMark.done);
      await actions.cycleDay(habitId, day, currentLog());
      expect((await logFromDisk()).markOn(habitId, day), DayMark.notDone);
      await actions.cycleDay(habitId, day, currentLog());
      expect((await logFromDisk()).markOn(habitId, day), DayMark.none);
    });

    test('"not done" is saved as an explicit no', () async {
      final habitId = (await actions.createHabit('Read')).id;
      await actions.recordDay(habitId, day, done: false);

      final entry = (await logFromDisk()).entriesOn(habitId, day).single;
      expect(entry.value, false);
    });

    test('days are kept apart', () async {
      final habitId = (await actions.createHabit('Read')).id;
      await actions.recordDay(habitId, day, done: true);

      final log = await logFromDisk();
      expect(log.markOn(habitId, day), DayMark.done);
      expect(log.markOn(habitId, '2026-11-16'), DayMark.none);
    });

    test('renaming, deleting and restoring a habit', () async {
      final habitId = (await actions.createHabit('Read')).id;
      await actions.recordDay(habitId, day, done: true);

      final habit = (await logFromDisk()).shownHabits.single;
      await actions.changeHabit(habit, 'Read a book', habit.color);
      expect((await logFromDisk()).shownHabits.single.name, 'Read a book');

      await actions.deleteHabit(habitId);
      final log = await logFromDisk();
      expect(log.shownHabits, isEmpty);
      // The past days stay in the data.
      expect(log.markOn(habitId, day), DayMark.done);

      await actions.restoreHabit(habitId);
      expect((await logFromDisk()).shownHabits, hasLength(1));
    });

    test(
      'a color is saved as #RRGGBB, and only real changes are written',
      () async {
        const orange = Color(0xFFFB8C00);
        final habitId = (await actions.createHabit('Read', color: orange)).id;
        var habit = (await logFromDisk()).habits[habitId]!;
        expect(habit.color?.toARGB32(), orange.toARGB32());

        // Saving without changing anything writes nothing.
        expect(await actions.changeHabit(habit, 'Read', orange), isNull);

        // Only the color changed, so only the color is written.
        final changed = await actions.changeHabit(habit, 'Read', null);
        expect(changed!.data['changes'], {'color': null});
        habit = (await logFromDisk()).habits[habitId]!;
        expect(habit.color, isNull);
      },
    );

    test('without a color, a habit uses the accent color', () async {
      final habitId = (await actions.createHabit('Read')).id;
      final habit = (await logFromDisk()).habits[habitId]!;
      final theme = ThemeData(colorSchemeSeed: Colors.teal);
      expect(habit.displayColor(theme), theme.colorScheme.primary);
    });

    test('home tile: done today, the streak, and the usual', () async {
      const module = HabitsModule();
      final now = DateTime(2026, 11, 17, 20);
      expect(
        describeTile(module.homeTile(appState, currentDay(now), now)),
        '– | No habits yet',
      );
      expect(module.weekRows(appState, currentDay(now)), isEmpty);

      final read = (await actions.createHabit('Read')).id;
      final stretch = (await actions.createHabit('Stretch')).id;
      final study = (await actions.createHabit('Study')).id;
      // The habits are made today, after these days: a mark early in
      // the month says they were kept already then (a habit counts from
      // the day it was made or first marked).
      for (final id in [read, stretch, study]) {
        await actions.recordDay(id, '2026-11-01', done: false);
      }
      await actions.recordDay(read, day, done: true);
      await actions.recordDay(read, '2026-11-16', done: true);
      await actions.recordDay(read, '2026-11-15', done: true);
      await actions.recordDay(stretch, '2026-11-16', done: true);

      // The week before: 2 done on the 16th and 1 on the 15th.
      expect(
        describeTile(module.homeTile(appState, currentDay(now), now)),
        '1 of 3 done | Best streak 3 days, Avg (7 days) 50 % done',
      );
      final row = module.weekRows(appState, currentDay(now)).single;
      expect(row.label, 'Habits (%)');
      expect(row.cells, [null, null, null, null, '33', '67', '33']);
    });
  });

  test('a streak counts days done in a row', () async {
    await setUpApp();
    final read = (await actions.createHabit('Read')).id;
    final log0 = HabitLog.fromEvents(appState.eventLog!.events);
    final tuesday = DateTime(2026, 11, 17);
    expect(log0.streakOn(log0.habits[read]!, tuesday), 0);

    await actions.recordDay(read, '2026-11-14', done: true);
    await actions.recordDay(read, '2026-11-15', done: false);
    await actions.recordDay(read, '2026-11-16', done: true);
    var log = HabitLog.fromEvents(appState.eventLog!.events);
    // Tuesday has no mark yet: the streak still counts up to Monday.
    expect(log.streakOn(log.habits[read]!, tuesday), 1);

    await actions.recordDay(read, '2026-11-17', done: true);
    log = HabitLog.fromEvents(appState.eventLog!.events);
    // Saturday's "not done" ends the run before it.
    expect(log.streakOn(log.habits[read]!, tuesday), 2);
  });

  testWidgets('the grid: habits down, today on the left, tap to mark', (
    tester,
  ) async {
    await tester.runAsync(setUpApp);
    late String habitId;
    await tester.runAsync(() async {
      habitId = (await actions.createHabit('Read 10 pages')).id;
      await actions.createHabit('Stretch');
    });
    await tester.pumpWidget(
      MaterialApp(home: HabitsScreen(appState: appState)),
    );

    expect(find.text('Read 10 pages'), findsOneWidget);
    expect(find.text('Stretch'), findsOneWidget);
    // Today's column is first: its date is left of yesterday's.
    final now = today();
    final todayLeft = tester.getTopLeft(find.text('${now.day}').first).dx;
    final yesterday = addDays(now, -1);
    final yesterdayLeft = tester
        .getTopLeft(find.text('${yesterday.day}').first)
        .dx;
    expect(todayLeft, lessThan(yesterdayLeft));

    // Tap today's cell for the first habit: it becomes done.
    final todayText = formatShortDate(now);
    await tester.runAsync(() async {
      await tester.tap(
        find.bySemanticsLabel('Read 10 pages, $todayText: not recorded'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    expect(currentLog().markOn(habitId, formatDate(now)), DayMark.done);
    expect(find.byType(BoldCheck), findsOneWidget);
  });
}

/// Writes a home tile as `value note | its note, then each row as
/// "label value"`, for comparing.
String describeTile(HomeTile tile) =>
    '${tile.value}${tile.valueNote == null ? '' : ' ${tile.valueNote}'} | '
    '${[if (tile.note != null) tile.note!, for (final row in tile.rows) '${row.label} ${row.value}'].join(', ')}';
