// SPDX-License-Identifier: GPL-3.0-or-later

/// The exercise module's current state, worked out from the event log.
library;

import '../../core/app_state.dart';
import '../../core/dates.dart';
import '../../core/events/event.dart';
import '../../core/events/things.dart';
import 'day_goals.dart';
import 'exercise.dart';
import 'exercise_goal.dart';
import 'exercise_set.dart';
import 'step_count.dart';

/// The module's name in event files. Never change it.
const String exerciseModuleName = 'exercise';

/// All exercises and sets, with every change applied.
class ExerciseLog {
  /// Creates a log. Normal code uses [ExerciseLog.fromEvents].
  ExerciseLog({
    required this.exercises,
    required this.sets,
    required this.steps,
    required this.goals,
    this.dayGoals = const [],
    this.stepsGoals = const [],
    required this.invalidCount,
  });

  /// The current state for [appState], worked out once per change of
  /// the data and shared by every screen (see `AppState.derived`).
  static ExerciseLog of(AppState appState) => appState.derived(
    'exercise_log',
    ExerciseLog.fromEvents,
    module: exerciseModuleName,
  );

  /// Builds the log from the event log's events (oldest first).
  factory ExerciseLog.fromEvents(List<Event> events) {
    var invalidCount = 0;

    final exercises = <String, Exercise>{};
    for (final record in _collect(events, 'exercise_created', 'exercise')) {
      final exercise = Exercise.fromRecord(record);
      if (exercise == null) {
        invalidCount++;
      } else {
        exercises[exercise.id] = exercise;
      }
    }

    final sets = <ExerciseSet>[];
    for (final record in _collect(events, 'set_recorded', 'set')) {
      final set = ExerciseSet.fromRecord(record);
      if (set == null) {
        invalidCount++;
      } else {
        sets.add(set);
      }
    }

    final steps = <StepCount>[];
    for (final record in _collect(events, 'steps_recorded', 'steps')) {
      final count = StepCount.fromRecord(record);
      if (count == null) {
        invalidCount++;
      } else {
        steps.add(count);
      }
    }

    final goals = <GoalRecord>[];
    final dayGoals = <ExerciseDayGoal>[];
    final stepsGoals = <StepsGoal>[];
    for (final event in events) {
      if (event.module != exerciseModuleName) {
        continue;
      }
      final data = event.data;
      if (event.type == 'goal_recorded') {
        final record = _readGoal(data);
        if (record == null) {
          invalidCount++;
        } else {
          goals.add(record);
        }
      } else if (event.type == 'day_goal_recorded') {
        final goal = ExerciseDayGoal.fromJson(data);
        if (goal == null) {
          invalidCount++;
        } else {
          dayGoals.add(goal);
        }
      } else if (event.type == 'steps_goal_recorded') {
        final goal = StepsGoal.fromJson(data);
        if (goal == null) {
          invalidCount++;
        } else {
          stepsGoals.add(goal);
        }
      }
    }

    return ExerciseLog(
      exercises: exercises,
      sets: sets,
      steps: steps,
      goals: goals,
      dayGoals: dayGoals,
      stepsGoals: stepsGoals,
      invalidCount: invalidCount,
    );
  }

  /// Every exercise by id, including deleted ones.
  final Map<String, Exercise> exercises;

  /// Every set, including deleted ones, in the order they were logged.
  final List<ExerciseSet> sets;

  /// Every step count, including deleted ones, in the order logged.
  final List<StepCount> steps;

  /// The steps on [date] (`YYYY-MM-DD`): the count logged last for that
  /// day that is not deleted, or null if none. (Normally there is one per
  /// day, changed in place; two can arrive from two devices.)
  StepCount? stepsOn(String date) => _latestSteps[date];

  /// The last count on each day that is not deleted. Built once, the
  /// first time it is needed (a later count for a day replaces an
  /// earlier one in the map, so the last one counts).
  late final Map<String, StepCount> _latestSteps = {
    for (final count in steps)
      if (!count.isDeleted) count.date: count,
  };

  /// Every goal ever recorded, in the order recorded.
  final List<GoalRecord> goals;

  /// The goal of [exerciseId] on [date] (`YYYY-MM-DD`): of the goals
  /// starting on or before that day, the one with the latest date (of two
  /// with the same date, the one recorded last). Null if there is none,
  /// or it was removed. So a new goal never changes past days.
  ExerciseGoal? goalOn(String exerciseId, String date) {
    GoalRecord? found;
    for (final record in goals) {
      final applies =
          record.exerciseId == exerciseId && record.date.compareTo(date) <= 0;
      final isLater = found == null || record.date.compareTo(found.date) >= 0;
      if (applies && isLater) {
        found = record;
      }
    }
    return found?.goal;
  }

  /// Every rule for how much exercise a full day needs, in the order
  /// recorded.
  final List<ExerciseDayGoal> dayGoals;

  /// Every daily steps goal, in the order recorded.
  final List<StepsGoal> stepsGoals;

  /// The rule for how much exercise a full day needs on [date]: the one
  /// in effect then, or [defaultExerciseDayGoal] before any was set.
  ExerciseDayGoal dayGoalOn(String date) =>
      inEffectOn(dayGoals, date, (goal) => goal.date) ?? defaultExerciseDayGoal;

  /// The steps goal on [date], or null for none.
  int? stepsGoalOn(String date) =>
      inEffectOn(stepsGoals, date, (goal) => goal.date)?.steps;

  /// How many things were skipped because their data was not valid.
  final int invalidCount;

  /// The exercises that are not deleted, in the order they were created.
  List<Exercise> get activeExercises =>
      exercises.values.where((exercise) => !exercise.isDeleted).toList();

  /// The sets of [exerciseId] on [date] that are not deleted, in the
  /// order they were logged.
  List<ExerciseSet> setsOn(String date, String exerciseId) =>
      _setsByDayAndExercise['$date $exerciseId'] ?? const [];

  /// The added weight of the last set of [exerciseId] done with weight on
  /// [date] or before, in kilograms, or null if there is none: shown
  /// faintly in an empty weight field as the weight last used.
  double? lastWeight(String exerciseId, String date) {
    final weighted = _weightedSets[exerciseId] ?? const <ExerciseSet>[];
    double? last;
    var lastDate = '';
    for (final set in weighted) {
      if (set.date.compareTo(date) <= 0 && set.date.compareTo(lastDate) >= 0) {
        last = set.weightKg;
        lastDate = set.date;
      }
    }
    return last;
  }

  /// The sets of [exerciseId] on the last day before [date] that has
  /// any, in the order logged (empty if there is none): last time's
  /// sets, shown as ghosts in the day's empty fields.
  List<ExerciseSet> lastSessionBefore(String exerciseId, String date) {
    var lastDate = '';
    for (final day in _datesByExercise[exerciseId] ?? const <String>{}) {
      if (day.compareTo(date) < 0 && day.compareTo(lastDate) > 0) {
        lastDate = day;
      }
    }
    return lastDate.isEmpty ? const [] : setsOn(lastDate, exerciseId);
  }

  /// The days with sets that are not deleted, by exercise. Built once,
  /// the first time it is needed.
  late final Map<String, Set<String>> _datesByExercise = () {
    final byExercise = <String, Set<String>>{};
    for (final set in sets) {
      if (!set.isDeleted) {
        (byExercise[set.exerciseId] ??= {}).add(set.date);
      }
    }
    return byExercise;
  }();

  /// The sets with a weight that are not deleted, by exercise, in the
  /// order logged. Built once, the first time it is needed.
  late final Map<String, List<ExerciseSet>> _weightedSets = () {
    final byExercise = <String, List<ExerciseSet>>{};
    for (final set in sets) {
      if (!set.isDeleted && set.weightKg != null) {
        (byExercise[set.exerciseId] ??= []).add(set);
      }
    }
    return byExercise;
  }();

  /// The sets that are not deleted, by `"<date> <exercise id>"`, in the
  /// order logged. Built once, the first time it is needed: the screens
  /// and charts look up many days, and must not search every set each
  /// time.
  late final Map<String, List<ExerciseSet>> _setsByDayAndExercise = () {
    final byKey = <String, List<ExerciseSet>>{};
    for (final set in sets) {
      if (!set.isDeleted) {
        (byKey['${set.date} ${set.exerciseId}'] ??= []).add(set);
      }
    }
    return byKey;
  }();
}

/// Reads a `goal_recorded` event's [data], or returns null if it is not
/// valid. Without `sets`, it removes the goal from its date on.
GoalRecord? _readGoal(Map<String, Object?> data) {
  final exerciseId = data['exercise_id'];
  final date = data['date'];
  if (exerciseId is! String || date is! String || !isValidDate(date)) {
    return null;
  }
  if (data['sets'] == null) {
    return GoalRecord(exerciseId: exerciseId, date: date, goal: null);
  }
  final goal = ExerciseGoal.fromJson(data);
  if (goal == null) {
    return null;
  }
  return GoalRecord(exerciseId: exerciseId, date: date, goal: goal);
}

/// Collects one kind of thing of this module.
Iterable<ThingRecord> _collect(
  List<Event> events,
  String createdType,
  String thingName,
) {
  return collectThings(
    events,
    module: exerciseModuleName,
    createdType: createdType,
    thingName: thingName,
  ).values;
}
