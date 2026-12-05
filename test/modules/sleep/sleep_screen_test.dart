// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks the sleep screen: woke up on the left, went to bed on the
/// right, as dates and times, with one Save.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ippo/core/widgets/section_card.dart';
import 'package:ippo/core/app_state.dart';
import 'package:ippo/core/dates.dart';
import 'package:ippo/core/storage/settings_file.dart';
import 'package:ippo/modules/sleep/screens/nap_form_screen.dart';
import 'package:ippo/modules/sleep/screens/sleep_screen.dart';
import 'package:ippo/modules/sleep/sleep_actions.dart';
import 'package:ippo/modules/sleep/sleep_goal.dart';
import 'package:ippo/modules/sleep/sleep_log.dart';
import 'package:ippo/modules/sleep/sleep_moment.dart';
import 'package:ippo/modules/sleep/sleep_times.dart';
import 'package:ippo/modules/sleep/time_span_bar.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;

  setUp(() {
    settingsFolder = Directory.systemTemp.createTempSync('ippo_settings_');
    dataFolder = Directory.systemTemp.createTempSync('ippo_data_');
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  Future<void> openSleepScreen(WidgetTester tester) async {
    appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    // Real file access needs runAsync inside widget tests.
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
    });
    await tester.pumpWidget(MaterialApp(home: SleepScreen(appState: appState)));
  }

  testWidgets('woke up on the left, went to bed on the right, no Save', (
    tester,
  ) async {
    await openSleepScreen(tester);

    final wokeUpLeft = tester.getTopLeft(find.text('Woke up')).dx;
    final wentToBedLeft = tester.getTopLeft(find.text('Went to bed')).dx;
    expect(wokeUpLeft, lessThan(wentToBedLeft));
    expect(find.text('Save'), findsNothing);
    // Woke up starts at the usual time; went to bed is not set yet.
    final day = today();
    expect(find.text(formatShortDate(day)), findsOneWidget);
    expect(find.text('07:00'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget);
    expect(find.byTooltip('Clear this day'), findsNothing);
  });

  testWidgets('a picked wake-up is saved at once, and alone', (tester) async {
    await openSleepScreen(tester);

    // Open the clock at the usual time and accept it.
    await tester.tap(find.text('07:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    // The save starts as the picker closes. Real file access needs real
    // time, and its steps continue on the test's clock: alternate both.
    for (var step = 0; step < 10; step++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }

    final date = formatDate(today());
    final log = SleepLog.fromEvents(appState.eventLog!.events);
    expect(log.wakeUpOn(date)!.clock, const ClockTime(7, 0));
    expect(log.bedtimeOf(date), isNull);
    // The header's one action: Clear, or in the evening "Going to bed
    // now", which comes first.
    expect(
      find.byTooltip('Clear this day').evaluate().length +
          find.text('Going to bed now').evaluate().length,
      1,
    );
  });

  testWidgets('one tap saves waking up now; going to bed in the evening', (
    tester,
  ) async {
    await openSleepScreen(tester);

    // In the small hours, going to bed comes first, for the day before:
    // you have not slept yet.
    if (DateTime.now().hour < nightEndHour) {
      await tester.runAsync(() async {
        await tester.tap(find.text('Going to bed now'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      final dayBefore = formatDate(addDays(today(), -1));
      final log = SleepLog.fromEvents(appState.eventLog!.events);
      expect(log.bedtimeOf(dayBefore), isNotNull);
      expect(log.bedtimeOf(formatDate(today())), isNull);
    }

    final before = DateTime.now();
    await tester.runAsync(() async {
      await tester.tap(find.text('Woke up now'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    final date = formatDate(today());
    var log = SleepLog.fromEvents(appState.eventLog!.events);
    final wakeUp = log.wakeUpOn(date)!;
    expect(wakeUp.clock, ClockTime(before.hour, before.minute));
    expect(find.text('Woke up now'), findsNothing);
    // Next comes the bedtime, also in one tap, but only in the evening:
    // in the morning it would make no sense.
    final hour = DateTime.now().hour;
    if (hour < 18) {
      expect(find.text('Going to bed now'), findsNothing);
      return;
    }
    expect(find.text('Going to bed now'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Going to bed now'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    log = SleepLog.fromEvents(appState.eventLog!.events);
    expect(log.bedtimeOf(date), isNotNull);
    expect(find.text('Going to bed now'), findsNothing);
  });

  testWidgets('saved times are shown, and can be cleared', (tester) async {
    await openSleepScreen(tester);
    final day = today();
    await tester.runAsync(() async {
      final actions = SleepActions(appState);
      // The night before too, so in the small hours the header offers
      // Clear, not "Going to bed now" for the day before.
      await actions.recordMoment(
        kind: MomentKind.wentToBed,
        day: addDays(day, -1),
        at: bedtimeMoment(addDays(day, -1), const ClockTime(23, 0), null),
      );
      await actions.recordMoment(
        kind: MomentKind.wokeUp,
        day: day,
        at: wakeUpMoment(day, const ClockTime(6, 15)),
      );
      await actions.recordMoment(
        kind: MomentKind.wentToBed,
        day: day,
        at: bedtimeMoment(day, const ClockTime(1, 30), const ClockTime(6, 15)),
      );
    });
    await tester.pump();

    // 06:15 also labels last night's bar.
    expect(find.text('06:15'), findsWidgets);
    expect(find.text('01:30'), findsOneWidget);
    // The bedtime is after midnight: the next calendar day is shown.
    expect(find.text(formatShortDate(addDays(day, 1))), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Clear this day'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    final date = formatDate(day);
    final log = SleepLog.fromEvents(appState.eventLog!.events);
    expect(log.wakeUpOn(date), isNull);
    expect(log.bedtimeOf(date), isNull);
  });

  testWidgets('the layout fits a narrow phone screen', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await openSleepScreen(tester);

    // An overflow would make the test framework report an error.
    expect(tester.takeException(), isNull);
  });

  testWidgets('a nap length sets the start, keeping the end', (tester) async {
    await openSleepScreen(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: NapFormScreen.addNap(appState: appState, day: today()),
      ),
    );

    await tester.tap(find.text('30 min'));
    await tester.pump();

    // The length, shown large, and its button.
    expect(find.text('30 min'), findsNWidgets(2));
  });

  testWidgets('naps: a Naps card with Add, and no rows when there are none', (
    tester,
  ) async {
    await openSleepScreen(tester);

    expect(find.text('Naps'), findsOneWidget);
    expect(find.widgetWithText(ActionButton, 'Add'), findsOneWidget);
    expect(find.byTooltip('Edit nap'), findsNothing);
  });

  test('the bar\'s scale names hours plainly', () {
    final before = showTimesIn24Hours;
    addTearDown(() => showTimesIn24Hours = before);

    showTimesIn24Hours = true;
    expect(hourLabel(20), '20:00');

    showTimesIn24Hours = false;
    expect(hourLabel(18), '6 pm');
    expect(hourLabel(6), '6 am');
    // The same form for every hour: no "noon" or "midnight".
    expect(hourLabel(12), '12 pm');
    expect(hourLabel(0), '12 am');
  });
}
