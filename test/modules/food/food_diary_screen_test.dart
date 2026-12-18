// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks that the food diary screen shows today's entries and total.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/food/food_actions.dart';
import 'package:zutsumi/modules/food/food_entry.dart';
import 'package:zutsumi/modules/food/nutrients.dart';
import 'package:zutsumi/modules/food/screens/food_diary_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;

  setUp(() {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  testWidgets('today\'s entries are listed newest first, with the total', (
    tester,
  ) async {
    // A tall screen, so every meal card is drawn at once.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    // Real file access needs runAsync inside widget tests.
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      final actions = FoodActions(appState);
      final todayText = formatDate(today());
      await actions.recordQuickEntry(
        date: todayText,
        time: null,
        name: 'Porridge',
        nutrients: const Nutrients({'energy_kcal': 300, 'proteins_g': 10}),
      );
      await actions.recordQuickEntry(
        date: todayText,
        time: null,
        name: 'Apple',
        nutrients: const Nutrients({'energy_kcal': 80}),
      );
    });

    await tester.pumpWidget(
      MaterialApp(home: FoodDiaryScreen(appState: appState)),
    );

    expect(find.text('TODAY'), findsOneWidget);
    // The day's weight can be typed in right here.
    expect(find.text('Weight'), findsOneWidget);
    // No limit set: the energy eaten is the hero.
    expect(find.text('380 kcal eaten', findRichText: true), findsOneWidget);
    expect(find.text('Protein'), findsOneWidget);
    expect(find.textContaining('10 / ', findRichText: true), findsOneWidget);
    // One list, no meals; adding is done with the two buttons pinned at
    // the bottom.
    expect(find.text('Quick food'), findsOneWidget);
    expect(find.text('Add food'), findsOneWidget);
    expect(find.text('Breakfast'), findsNothing);
    // Each row: the name, "Quick entry" below it, its energy on the right.
    expect(find.text('Quick entry'), findsNWidgets(2));
    expect(find.text('300 kcal', findRichText: true), findsOneWidget);
    expect(find.text('80 kcal', findRichText: true), findsOneWidget);
    // Newest on top: the apple, logged after the porridge, comes first.
    final porridgeTop = tester.getTopLeft(find.text('Porridge')).dy;
    final appleTop = tester.getTopLeft(find.text('Apple')).dy;
    expect(appleTop, lessThan(porridgeTop));
  });

  testWidgets('other nutrients show when asked for', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      await FoodActions(appState).recordQuickEntry(
        date: formatDate(today()),
        time: null,
        name: 'Lentils',
        nutrients: const Nutrients({'energy_kcal': 120, 'fiber_g': 8}),
      );
    });
    await tester.pumpWidget(
      MaterialApp(home: FoodDiaryScreen(appState: appState)),
    );

    expect(find.text('Fiber'), findsNothing);
    await tester.tap(find.text('All nutrients · 1 more'));
    await tester.pump();
    expect(find.text('Fiber'), findsOneWidget);
    expect(find.text('8 / 25 g', findRichText: true), findsOneWidget);
  });

  testWidgets('swiping a meal left removes it, with an undo', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      await FoodActions(appState).recordQuickEntry(
        date: formatDate(today()),
        time: null,
        name: 'Apple',
        nutrients: const Nutrients({'energy_kcal': 80}),
      );
    });
    await tester.pumpWidget(
      MaterialApp(home: FoodDiaryScreen(appState: appState)),
    );

    // Swipe in small steps, as a finger does.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Apple')),
    );
    for (var step = 0; step < 12; step++) {
      await gesture.moveBy(const Offset(-50, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));
    // Letting go saves the removal, which writes real files. Each step of
    // that needs real time (outside the test clock) and then a frame.
    for (var step = 0; step < 8; step++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();

    expect(find.text('Apple'), findsNothing);
    expect(find.text('Removed Apple'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
  });

  testWidgets('each meal shows its time, if any, then its amount', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      final actions = FoodActions(appState);
      final todayText = formatDate(today());
      // Times of different widths, and one with none.
      for (final (name, time) in [
        ('Toast', '07:05'),
        ('Soup', '11:11'),
        ('Pasta', '20:48'),
        ('Tea', null),
      ]) {
        await actions.recordQuickEntry(
          date: todayText,
          time: time,
          name: name,
          nutrients: const Nutrients({'energy_kcal': 50}),
        );
      }
    });

    await tester.pumpWidget(
      MaterialApp(home: FoodDiaryScreen(appState: appState)),
    );

    for (final time in ['07:05', '11:11', '20:48']) {
      expect(find.text('$time  ·  Quick entry'), findsOneWidget);
    }
    expect(find.text('Quick entry'), findsOneWidget);
  });

  test('newest first: by time eaten, untimed after, last logged first', () {
    FoodEntry entry(String name, String? time) => FoodEntry(
      id: name,
      date: '2026-11-20',
      time: time,
      foodId: null,
      name: name,
      amount: null,
      measuredIn: null,
      unitCount: null,
      unitName: null,
      nutrients: const Nutrients({'energy_kcal': 1}),
      note: null,
      isDeleted: false,
    );
    final order = newestFirst([
      entry('Breakfast', '07:30'),
      entry('Snack, no time', null),
      entry('Dinner', '19:00'),
      entry('Lunch', '12:30'),
      entry('Late snack, no time', null),
    ]);
    expect(
      [for (final item in order) item.name],
      ['Dinner', 'Lunch', 'Breakfast', 'Late snack, no time', 'Snack, no time'],
    );
  });
}
