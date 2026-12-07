// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for [AppState.startDemo] and [AppState.endDemo]: the demo never
/// touches the real data folder.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/modules/sleep/sleep_goal.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/day_goal.dart';
import 'package:zutsumi/core/storage/memory_data_folder.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/all_modules.dart';
import 'package:zutsumi/modules/habits/habit_actions.dart';
import 'package:zutsumi/modules/habits/habit_log.dart';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;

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
    await HabitActions(appState).createHabit('Read 10 pages');
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  /// Every file in the real data folder, with its contents.
  Map<String, String> realFiles() => {
    for (final file in dataFolder.listSync(recursive: true).whereType<File>())
      file.path: file.readAsStringSync(),
  };

  test(
    'the demo shows made-up data and leaves the real folder alone',
    () async {
      final before = realFiles();

      await startDemo(appState);
      expect(appState.isDemo, isTrue);
      expect(appState.dataFolder, isA<MemoryDataFolder>());
      var habits = HabitLog.fromEvents(appState.eventLog!.events);
      expect(habits.shownHabits, hasLength(12));

      // Things done during the demo stay in memory.
      await HabitActions(appState).createHabit('Stretch more');
      expect(realFiles(), before);

      await appState.endDemo();
      expect(appState.isDemo, isFalse);
      habits = HabitLog.fromEvents(appState.eventLog!.events);
      expect(habits.habits.values.map((habit) => habit.name), [
        'Read 10 pages',
      ]);
      expect(realFiles(), before);
    },
  );

  test('the demo opens on a full day, with full days before it', () async {
    await startDemo(appState);
    List<DayGoal> goalsOn(DateTime day) => [
      for (final module in allModules) ...module.dayGoals(appState, day),
    ];

    final todaysGoals = goalsOn(today());
    expect(todaysGoals.where((goal) => goal.counts), isNotEmpty);
    // Full once the night is over: in the small hours nobody has woken
    // up yet, so the sleep goal cannot be met.
    if (DateTime.now().hour >= nightEndHour) {
      expect(isFullDay(todaysGoals), isTrue);
    }
    // Food, habits, steps and sleep count every day; exercise on
    // planned days.
    expect(todaysGoals.where((goal) => goal.counts).length, greaterThan(3));

    // Some full days, and some not, over the last two months.
    var full = 0;
    for (var back = 1; back <= 60; back++) {
      if (isFullDay(goalsOn(addDays(today(), -back)))) {
        full++;
      }
    }
    expect(full, inInclusiveRange(10, 40));
  });

  test('the demo works before a data folder is chosen', () async {
    final emptySettings = Directory.systemTemp.createTempSync('zutsumi_s_');
    addTearDown(() => emptySettings.deleteSync(recursive: true));
    final firstRun = AppState(
      settingsFile: SettingsFile(emptySettings.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await firstRun.load();
    expect(firstRun.dataFolder, isNull);

    await startDemo(firstRun);
    expect(firstRun.eventLog!.events, isNotEmpty);
    await firstRun.endDemo();
    expect(firstRun.dataFolder, isNull);
  });

  test('choosing a real folder ends the demo', () async {
    await startDemo(appState);
    await appState.chooseLinuxDataFolder(dataFolder.path);
    expect(appState.isDemo, isFalse);
  });
}
