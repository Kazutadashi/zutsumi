// SPDX-License-Identifier: GPL-3.0-or-later

/// Reads the example data folder at the top of the repository and checks
/// what the app makes of it.
///
/// The Python package checks the same answers in
/// `python/tests/test_example_folder.py`, so the app and the package are
/// known to agree. The folder holds every awkward case on purpose: a sync
/// conflict copy, a hidden file, a cut-off line, a backup, changes,
/// deletions, a bedtime after midnight and a time zone change.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/clock_time.dart';
import 'package:zutsumi/core/events/event_log.dart';
import 'package:zutsumi/core/events/event_log_reader.dart';
import 'package:zutsumi/core/storage/local_data_folder.dart';
import 'package:zutsumi/modules/body/body_log.dart';
import 'package:zutsumi/modules/exercise/day_goals.dart';
import 'package:zutsumi/modules/exercise/exercise.dart';
import 'package:zutsumi/modules/exercise/exercise_log.dart';
import 'package:zutsumi/modules/food/food_diary.dart';
import 'package:zutsumi/modules/food/food_table.dart';
import 'package:zutsumi/core/tables/object_table.dart';
import 'package:zutsumi/modules/habits/habit_log.dart';
import 'package:zutsumi/modules/sleep/sleep_goal.dart';
import 'package:zutsumi/modules/sleep/sleep_log.dart';

void main() {
  late EventLog eventLog;

  setUpAll(() async {
    // Only read: nothing is ever written into the example folder.
    eventLog = await readEventLog(
      LocalDataFolder('example-data'),
      now: DateTime.utc(2026, 3, 5),
    );
  });

  test('every event is read once; the cut-off line is reported', () {
    expect(eventLog.events, hasLength(70));
    expect(eventLog.problems, hasLength(1));
    expect(eventLog.problems.single.reason, 'not valid JSON');
    expect(eventLog.newerVersionEventCount, 1);
    expect(eventLog.futureEventCount, 0);
  });

  test('habits: renames, deletions, latest value wins, cleared days', () {
    final log = HabitLog.fromEvents(eventLog.events);
    final habits = {for (final habit in log.shownHabits) habit.name: habit.id};
    expect(habits.keys, ['Read', 'Evening walk']);

    final read = habits['Read']!;
    final walk = habits['Evening walk']!;
    expect(log.markOn(read, '2026-03-01'), DayMark.done);
    expect(log.markOn(read, '2026-03-02'), DayMark.notDone);
    expect(log.markOn(read, '2026-03-03'), DayMark.done);
    expect(log.markOn(walk, '2026-03-01'), DayMark.notDone);
    expect(log.markOn(walk, '2026-03-02'), DayMark.none);
  });

  test('food: changed and deleted entries', () {
    final diary = FoodDiary.fromEvents(eventLog.events);
    expect(diary.totalOn('2026-03-01').energyKcal, 1040);
    expect(diary.totalOn('2026-03-02').energyKcal, 285);
  });

  test('food: the latest mark of a day counts; unmarked days are null', () {
    final diary = FoodDiary.fromEvents(eventLog.events);
    expect(diary.markOn('2026-03-01'), isTrue);
    expect(diary.markOn('2026-03-02'), isFalse);
    expect(diary.markOn('2026-03-03'), isNull);
  });

  test('body: an own nutrient goal applies from its day on', () {
    final body = BodyLog.fromEvents(eventLog.events);
    expect(body.nutrientTargetOn('fat_g', '2026-03-01'), isNull);
    final goal = body.nutrientTargetOn('fat_g', '2026-03-02')!;
    expect((goal.amount, goal.kind), (60, GoalKind.atMost));
  });

  test('events keep their app version and time zone when given', () {
    final marked = eventLog.events.firstWhere(
      (event) => event.id == '019c0040-0000-7000-8000-000000000040',
    );
    expect(marked.appVersion, '0.1.0');
    expect(marked.timeZone, 'America/New_York');
    expect(eventLog.events.first.timeZone, isNull);
  });

  test('exercise: changed and deleted sets', () {
    final log = ExerciseLog.fromEvents(eventLog.events);
    final ids = {for (final e in log.activeExercises) e.name: e.id};
    final pushUps = log.setsOn('2026-03-01', ids['Push-up']!);
    expect(pushUps.map((set) => set.value), [10, 12, 11]);
    expect(log.setsOn('2026-03-02', ids['Push-up']!).single.value, 14);
    expect(log.setsOn('2026-03-01', ids['Plank']!).single.value, 60);
  });

  test(
    'exercise: a changed unit, each set keeps its own; deleted, sets stay',
    () {
      final log = ExerciseLog.fromEvents(eventLog.events);
      final hold = log.exercises.values.singleWhere(
        (exercise) => exercise.name == 'Hollow hold',
      );
      expect(hold.measuredIn, MeasuredIn.seconds);
      expect(hold.description, 'Arms overhead');
      // Deleted: no longer offered, but its sets stay.
      expect(hold.isDeleted, isTrue);
      expect(log.setsOn('2026-03-03', hold.id).first.time.toString(), '07:30');
      final sets = log.setsOn('2026-03-03', hold.id);
      expect(sets.map((set) => (set.value, set.measuredIn)), [
        (10, MeasuredIn.reps),
        (30, MeasuredIn.seconds),
      ]);
    },
  );

  test('exercise: the goal of a day, from its date on', () {
    final log = ExerciseLog.fromEvents(eventLog.events);
    final ids = {for (final e in log.activeExercises) e.name: e.id};
    String? goalOn(String name, String date) {
      final goal = log.goalOn(ids[name]!, date);
      return goal == null ? null : '${goal.days} ${goal.sets}x${goal.value}';
    }

    // Recorded on 4 March, but starting on 1 March.
    expect(goalOn('Push-up', '2026-02-28'), isNull);
    expect(goalOn('Push-up', '2026-03-01'), '[1, 3, 7] 3x10');
    expect(goalOn('Push-up', '2026-03-03'), '[1, 3, 7] 3x10');
    // Two goals from 4 March: the one recorded last counts.
    expect(goalOn('Push-up', '2026-03-04'), '[1] 3x15');
    // In seconds; removed from 4 March.
    expect(goalOn('Plank', '2026-03-01'), isNull);
    expect(goalOn('Plank', '2026-03-03'), '[6, 7] 3x60');
    expect(goalOn('Plank', '2026-03-04'), isNull);
    // From 5 March: a goal planned on no day.
    expect(goalOn('Plank', '2026-03-05'), '[] 2x45');
  });

  test('sleep: after midnight, a changed wake-up, a time zone change', () {
    final log = SleepLog.fromEvents(eventLog.events);
    expect(log.fellAsleepOf('2026-03-01')!.isAfterMidnight, isTrue);
    // In bed before midnight, asleep after it.
    expect(log.wentToBedOf('2026-03-01')!.clock, const ClockTime(23, 45));
    expect(log.wentToBedOf('2026-03-01')!.isAfterMidnight, isFalse);
    expect(
      log.sleepBefore('2026-03-02'),
      const Duration(hours: 6, minutes: 45),
    );
    expect(log.sleepBefore('2026-03-03'), const Duration(hours: 13));
    expect(log.napsOn('2026-03-02').single.duration.inMinutes, 30);
  });

  test('steps: changed in place, and deleted', () {
    final log = ExerciseLog.fromEvents(eventLog.events);
    expect(log.stepsOn('2026-03-02')!.steps, 6400);
    expect(log.stepsOn('2026-03-03'), isNull);
  });

  test('full-day goals: from their dates on, changed and removed', () {
    final exercise = ExerciseLog.fromEvents(eventLog.events);
    expect(exercise.stepsGoalOn('2026-02-28'), isNull);
    expect(exercise.stepsGoalOn('2026-03-02'), 8000);
    expect(exercise.stepsGoalOn('2026-03-03'), isNull);
    // Before any rule, every planned set; then "at least 1 set"; then
    // exercise left out.
    expect(exercise.dayGoalOn('2026-03-01').rule, ExerciseDayRule.allPlanned);
    final atLeast = exercise.dayGoalOn('2026-03-03');
    expect((atLeast.rule, atLeast.sets), (ExerciseDayRule.atLeast, 1));
    expect(exercise.dayGoalOn('2026-03-04').rule, isNull);

    final sleep = SleepLog.fromEvents(eventLog.events);
    final goal = sleep.goalOn('2026-03-02')!;
    expect(('${goal.asleepBy}', '${goal.upBy}'), ('23:00', '07:30'));
    // The night before 2 March: in bed at 00:30, after midnight, so
    // late; up at 07:15 (changed from 07:30), on time.
    final bedtime = sleep.fellAsleepOf('2026-03-01')!.clock;
    final wakeUp = sleep.wakeUpOn('2026-03-02')!.clock;
    expect(isNoLaterThan(bedtime, goal.asleepBy!), isFalse);
    expect(isNoLaterThan(wakeUp, goal.upBy!), isTrue);
    expect(sleep.goalOn('2026-03-03')!.upBy, isNull);
    expect(sleep.goalOn('2026-03-04'), isNull);
  });

  test('body: profile fields replaced one by one, a changed weight, '
      'a limit from its day', () {
    final log = BodyLog.fromEvents(eventLog.events);
    expect(log.sex, Sex.female);
    expect(log.birthYear, 1990);
    expect(log.heightCm, 169);
    expect(log.weightAsOf('2026-03-03'), 70.2);
    expect(log.energyTargetOn('2026-03-01'), isNull);
    expect(log.energyTargetOn('2026-03-03'), 1900);
  });

  test('food: the list is the table, with its conflict copy merged', () {
    ObjectTable table(String name) => ObjectTable.parse(
      foodTableSpec,
      File('example-data/tables/$name').readAsStringSync(),
    );
    final merged = table('foods.csv')
        .mergedWith(table('foods.sync-conflict-20260304-150000-HIJKLMN.csv'));
    final names = [for (final row in merged.rows.values) foodFromRow(row)!.name]
      ..sort();
    expect(names, [
      'Apple',
      'Fortified milk',
      'Peanut butter, crunchy',
      'Rolled oats',
    ]);
    // A column added by hand is kept.
    expect(merged.header, contains('brand'));
    final peanut = merged.rows.values
        .map(foodFromRow)
        .singleWhere((food) => food!.name.startsWith('Peanut'))!;
    expect(peanut.ingredients, 'Peanuts, salt, "a little" palm oil');
    expect(peanut.serving!.amountPerUnit, 16);
  });

  test('food: vitamins and ingredients are kept', () {
    final diary = FoodDiary.fromEvents(
      eventLog.events,
      foodTable: ObjectTable.parse(
        foodTableSpec,
        File('example-data/tables/foods.csv').readAsStringSync(),
      ),
    );
    final milk = diary.foods.values.singleWhere(
      (food) => food.name == 'Fortified milk',
    );
    expect(milk.nutrientsPer100.values['vitamin_d_ug'], 1.1);
    expect(milk.nutrientsPer100.values['calcium_mg'], 120);
    expect(milk.ingredients, 'Milk, vitamin D3.');
  });
}
