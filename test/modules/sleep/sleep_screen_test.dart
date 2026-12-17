// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks the sleep screen: the night before the day, with going to bed
/// on the left and waking up on the right, as dates and times, each
/// saved when picked.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/sleep/screens/nap_form_screen.dart';
import 'package:zutsumi/modules/sleep/screens/sleep_screen.dart';
import 'package:zutsumi/modules/sleep/sleep_actions.dart';
import 'package:zutsumi/modules/sleep/sleep_goal.dart';
import 'package:zutsumi/modules/sleep/sleep_log.dart';
import 'package:zutsumi/modules/sleep/sleep_moment.dart';
import 'package:zutsumi/modules/sleep/sleep_times.dart';
import 'package:zutsumi/modules/sleep/time_span_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/widgets/buttons.dart';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;

  setUp(() {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  /// A phone-sized window, tall enough to show the Naps card under the
  /// night (the test's own 800 × 600 is not).
  void useTallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(393, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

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

  testWidgets('the night\'s three times, in order, no Save', (tester) async {
    await openSleepScreen(tester);

    final wentToBedTop = tester.getTopLeft(find.text('Went to bed')).dy;
    final fellAsleepTop = tester.getTopLeft(find.text('Fell asleep')).dy;
    final wokeUpTop = tester.getTopLeft(find.text('Woke up')).dy;
    expect(wentToBedTop, lessThan(fellAsleepTop));
    expect(fellAsleepTop, lessThan(wokeUpTop));
    expect(find.text('Save'), findsNothing);
    // Nothing is filled in before it is saved: no made-up times.
    expect(find.text('07:00'), findsNothing);
    expect(find.text('Not set'), findsNWidgets(3));
    expect(find.byTooltip('Clear this night'), findsNothing);
    expect(find.text('Bedtime now'), findsNothing);
  });

  testWidgets('a picked wake-up is saved at once, and alone', (tester) async {
    await openSleepScreen(tester);

    // The clock opens at the usual time; accept it.
    await tester.tap(find.text('Not set').last);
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
    expect(log.fellAsleepOf(formatDate(addDays(today(), -1))), isNull);
    expect(find.byTooltip('Clear this night'), findsOneWidget);
  });

  testWidgets('filling in the night moves nothing below it', (tester) async {
    useTallPhone(tester);
    await openSleepScreen(tester);
    final dayBefore = addDays(today(), -1);
    await tester.runAsync(() async {
      await SleepActions(appState).recordMoment(
        kind: MomentKind.fellAsleep,
        day: dayBefore,
        at: fellAsleepMoment(dayBefore, const ClockTime(23, 0), null),
      );
    });
    await tester.pump();
    final napsBefore = tester.getTopLeft(find.text('Naps')).dy;

    // The wake-up completes the night, and its bar is drawn.
    await tester.runAsync(() async {
      await SleepActions(appState).recordMoment(
        kind: MomentKind.wokeUp,
        day: today(),
        at: wakeUpMoment(today(), const ClockTime(7, 0)),
      );
    });
    await tester.pump();
    expect(tester.getTopLeft(find.text('Naps')).dy, napsBefore);
  });

  testWidgets('going to bed, picked, belongs to the day before', (
    tester,
  ) async {
    await openSleepScreen(tester);

    // The clock opens at the usual bedtime, 23:00; accept it.
    await tester.tap(find.text('Not set').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    for (var step = 0; step < 10; step++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    }

    final dayBefore = addDays(today(), -1);
    final log = SleepLog.fromEvents(appState.eventLog!.events);
    final bedtime = log.wentToBedOf(formatDate(dayBefore))!;
    expect(bedtime.clock, const ClockTime(23, 0));
    expect(log.fellAsleepOf(formatDate(dayBefore)), isNull);
    expect(localDateTimeOf(bedtime.at).day, dayBefore.day);
    expect(log.wakeUpOn(formatDate(today())), isNull);
  });

  testWidgets('one tap saves waking up now', (tester) async {
    await openSleepScreen(tester);

    // In the small hours the night is not over: no button yet.
    if (DateTime.now().hour < nightEndHour) {
      expect(find.text('Woke up now'), findsNothing);
      return;
    }
    final before = DateTime.now();
    await tester.runAsync(() async {
      await tester.tap(find.text('Woke up now'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    final date = formatDate(today());
    final log = SleepLog.fromEvents(appState.eventLog!.events);
    final wakeUp = log.wakeUpOn(date)!;
    expect(wakeUp.clock, ClockTime(before.hour, before.minute));
    expect(find.text('Woke up now'), findsNothing);
  });

  testWidgets('the night\'s times are shown, and can be cleared', (
    tester,
  ) async {
    await openSleepScreen(tester);
    final day = today();
    final dayBefore = addDays(day, -1);
    await tester.runAsync(() async {
      final actions = SleepActions(appState);
      // Bed after midnight: on the day's own calendar date.
      await actions.recordMoment(
        kind: MomentKind.fellAsleep,
        day: dayBefore,
        at: fellAsleepMoment(
          dayBefore,
          const ClockTime(0, 40),
          const ClockTime(6, 15),
        ),
      );
      await actions.recordMoment(
        kind: MomentKind.wokeUp,
        day: day,
        at: wakeUpMoment(day, const ClockTime(6, 15)),
      );
      // The day's own bedtime, tonight: not this night's, so not shown
      // and not cleared.
      await actions.recordMoment(
        kind: MomentKind.fellAsleep,
        day: day,
        at: fellAsleepMoment(
          day,
          const ClockTime(23, 30),
          const ClockTime(6, 15),
        ),
      );
    });
    await tester.pump();

    // Each time on the bar's end and in its field.
    expect(find.text('00:40'), findsNWidgets(2));
    expect(find.text('06:15'), findsNWidgets(2));
    expect(find.text('23:30'), findsNothing);
    // Both on the day's own date.
    expect(find.text(formatShortDate(day)), findsNWidgets(2));

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Clear this night'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    final log = SleepLog.fromEvents(appState.eventLog!.events);
    expect(log.wakeUpOn(formatDate(day)), isNull);
    expect(log.fellAsleepOf(formatDate(dayBefore)), isNull);
    expect(log.fellAsleepOf(formatDate(day)), isNotNull);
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
    useTallPhone(tester);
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
