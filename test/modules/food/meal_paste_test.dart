// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks the "Paste a meal" screen: new foods are added, known ones are
/// reused, and every food is logged with the amount eaten.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/food/food_actions.dart';
import 'package:zutsumi/modules/food/food_diary.dart';
import 'package:zutsumi/modules/food/nutrients.dart';
import 'package:zutsumi/modules/food/screens/meal_paste_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Four foods as an assistant might send them; the cherries are already
/// in the list (under a name in other capitals).
const String _meal = '''
name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,proteins_g,fat_g,amount,time
Ham,g,100,,,,110,21,,39,12:30
Cheese,g,100,,,,400,,33,76,
Crackers,g,serving,crackers,27,30,150,,,46,
cherries,g,100,,,,999,,,86,
''';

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

  testWidgets('a pasted meal adds new foods and logs every amount', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    final date = formatDate(today());
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      await FoodActions(appState).createFood(
        name: 'Cherries',
        measuredIn: 'g',
        nutrientsPer100: const Nutrients({'energy_kcal': 63}),
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (context) => MealPasteScreen(
                    appState: appState,
                    date: date,
                    isToday: true,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), _meal);
    await tester.pump();
    expect(find.text('Ham'), findsOneWidget);
    expect(find.textContaining('Already in your foods'), findsOneWidget);
    expect(find.textContaining('New in your foods'), findsNWidgets(3));
    // The known cherries are shown, and logged, with their own 63 kcal
    // per 100 g (54 kcal for 86 g), not the pasted 999.
    expect(find.text('54 kcal'), findsOneWidget);
    expect(find.text('Log 4 foods'), findsOneWidget);
    expect(find.text('12:30'), findsOneWidget);

    await tester.tap(find.text('Log 4 foods'));
    // A second tap while it saves does nothing: the meal is logged once.
    await tester.pump();
    expect(find.text('Logging…'), findsOneWidget);
    await tester.tap(find.text('Logging…'), warnIfMissed: false);
    // Saving needs real time (files), and its steps continue on the
    // test's clock: alternate both until it is done.
    for (
      var step = 0;
      step < 400 && FoodDiary.of(appState).entriesOn(date).length < 4;
      step++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();

    final diary = FoodDiary.of(appState);
    final entries = diary.entriesOn(date);
    expect(entries, hasLength(4));
    expect(entries.map((entry) => entry.name), [
      'Ham',
      'Cheese',
      'Crackers',
      'Cherries',
    ]);
    expect(entries.map((entry) => entry.amount), [39, 76, 46, 86]);
    expect(entries.every((entry) => entry.time == '12:30'), isTrue);
    // Three new foods; the cherries were not added again, and keep their
    // own values.
    expect(diary.foods.values.where((food) => !food.isDeleted), hasLength(4));
    expect(entries.last.nutrients.energyKcal, closeTo(54.2, 0.05));
    // 150 kcal per 30 g serving, 46 g eaten.
    expect(entries[2].nutrients.energyKcal, 230);
  });
}
