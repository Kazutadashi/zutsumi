// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the demo's made-up data (`demo_plan.dart` and each module's
/// `demoEvents`).
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/events/event.dart';
import 'package:zutsumi/core/tables/object_table.dart';
import 'package:zutsumi/modules/all_modules.dart';
import 'package:zutsumi/modules/body/body_log.dart';
import 'package:zutsumi/modules/exercise/exercise_log.dart';
import 'package:zutsumi/modules/food/food_diary.dart';
import 'package:zutsumi/modules/food/food_table.dart';
import 'package:zutsumi/modules/habits/habit_log.dart';
import 'package:zutsumi/modules/sleep/sleep_log.dart';

void main() {
  // An afternoon, so today already has some entries but not all.
  final now = DateTime(2026, 11, 20, 15, 30);
  final files = demoFilesForAllModules(now);
  final text = files['events/events.jsonl']!;
  final events = [
    for (final line in const LineSplitter().convert(text))
      Event.fromJsonLine(line),
  ];

  test('every line is a valid event, oldest first, none in the future', () {
    expect(events, isNotEmpty);
    for (var index = 1; index < events.length; index++) {
      expect(
        events[index].recordedAtUtc.isBefore(events[index - 1].recordedAtUtc),
        isFalse,
      );
    }
    expect(events.last.recordedAtUtc.isAfter(now.toUtc()), isFalse);
    expect({for (final event in events) event.id}.length, events.length);
  });

  test('it stays small enough to keep in memory: under 3 MB', () {
    final size = files.values.fold(0, (sum, file) => sum + file.length);
    expect(size, lessThan(3 * 1000 * 1000));
  });

  test('every module has data, ending today', () {
    final day = formatDate(now);
    final habits = HabitLog.fromEvents(events);
    // A dozen shown; one given up (archived) and one deleted are hidden;
    // one was renamed and shows under its new name.
    expect(habits.shownHabits, hasLength(12));
    final names = [for (final habit in habits.shownHabits) habit.name];
    // In the order they were added, the same every time.
    expect(names.take(3), ['Read 10 pages', 'Stretch', 'Walk outside']);
    expect(names, isNot(contains('Read')));
    expect(names, isNot(contains('Cold shower')));
    expect(names, isNot(contains('Strech')));
    expect(habits.entries.any((entry) => entry.date == day), isTrue);

    final food = FoodDiary.fromEvents(
      events,
      foodTable: ObjectTable.parse(foodTableSpec, files['tables/foods.csv']!),
    );
    expect(food.foods, hasLength(10));
    // Breakfast and lunch are eaten by 15:30; dinner is not, yet.
    final today = food.entries.where((entry) => entry.date == day).toList();
    expect(today, isNotEmpty);
    expect(today.every((entry) => entry.time!.compareTo('15:30') < 0), isTrue);

    final exercise = ExerciseLog.fromEvents(events);
    expect(exercise.activeExercises, hasLength(12));
    // Today (a Friday) is a pull day, done in full: four exercises.
    final doneToday = exercise.activeExercises
        .where((item) => exercise.setsOn(day, item.id).isNotEmpty)
        .length;
    expect(doneToday, 4);
    expect(exercise.sets, isNotEmpty);
    expect(exercise.steps.any((steps) => steps.date == day), isTrue);

    final sleep = SleepLog.fromEvents(events);
    expect(sleep.wakeUpOn(day), isNotNull);
    expect(sleep.naps, isNotEmpty);

    final body = BodyLog.fromEvents(events);
    expect(body.sex, isNotNull);
    expect(body.weights, isNotEmpty);
    expect(body.targets, isNotEmpty);
  });

  test('the same moment gives the same demo', () {
    expect(demoFilesForAllModules(now), files);
  });
}
