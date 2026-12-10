// SPDX-License-Identifier: GPL-3.0-or-later

/// Saving changes in the exercise module, as events.
///
/// Every change the exercise screens make goes through this class, so
/// the event types and fields written are all in one place. They follow
/// `docs/data-format.md`, section "Module: exercise".
library;

import '../../core/app_state.dart';
import '../../core/events/event.dart';
import '../../core/number_input.dart';
import 'day_goals.dart';
import 'exercise.dart';
import 'exercise_goal.dart';
import 'exercise_log.dart';
import 'exercise_set.dart';
import 'step_count.dart';

/// Writes the exercise module's events through [appState].
///
/// Every method throws `DataFolderException` if the event cannot be
/// saved; nothing more is saved then.
class ExerciseActions {
  /// Creates the actions for [appState].
  ExerciseActions(this.appState);

  /// The app state that writes the events.
  final AppState appState;

  /// Creates an exercise. Returns the event, whose id is the exercise's.
  Future<Event> createExercise({
    required String name,
    required MeasuredIn measuredIn,
    String? description,
    bool withWeight = false,
  }) {
    final trimmed = description?.trim() ?? '';
    return _write('exercise_created', {
      'name': name.trim(),
      'measured_in': measuredIn.name,
      if (trimmed.isNotEmpty) 'description': trimmed,
      if (withWeight) 'with_weight': true,
    });
  }

  /// Changes an exercise's name, unit, description and whether it is done
  /// with weight. An empty [description] removes it.
  ///
  /// Only what changed is written. Returns null if nothing changed
  /// (nothing is written then). Changing the unit never changes past
  /// sets: each set keeps the unit it was saved in.
  Future<Event?> changeExercise(
    Exercise exercise, {
    required String name,
    required MeasuredIn measuredIn,
    required String description,
    bool? withWeight,
  }) async {
    final newDescription = description.trim().isEmpty
        ? null
        : description.trim();
    final changes = <String, Object?>{
      if (name.trim() != exercise.name) 'name': name.trim(),
      if (measuredIn != exercise.measuredIn) 'measured_in': measuredIn.name,
      if (newDescription != exercise.description) 'description': newDescription,
      if (withWeight != null && withWeight != exercise.withWeight)
        'with_weight': withWeight,
    };
    if (changes.isEmpty) {
      return null;
    }
    return _write('exercise_changed', {
      'target_id': exercise.id,
      'changes': changes,
    });
  }

  /// Deletes an exercise: it is no longer shown for logging. Its sets
  /// and goals stay in the data, and can still be charted and
  /// analyzed.
  Future<Event> deleteExercise(String exerciseId) =>
      _write('exercise_deleted', {'target_id': exerciseId});

  /// Undoes [deleteExercise].
  Future<Event> restoreExercise(String exerciseId) =>
      _write('exercise_restored', {'target_id': exerciseId});

  /// Sets the goal of [exerciseId] from [date] on (the screens pass
  /// today); a null [goal] removes it. Days before [date] keep the goal
  /// they had.
  Future<Event> setGoal({
    required String exerciseId,
    required String date,
    required ExerciseGoal? goal,
  }) {
    return _write('goal_recorded', {
      'exercise_id': exerciseId,
      'date': date,
      ...?goal?.toJson(),
    });
  }

  /// Records one set of [exercise] on [date], in the exercise's unit.
  ///
  /// [value] is reps or seconds. [setNumber] counts the sets of this
  /// exercise on this day, from 1. [weightKg] is added weight, if any.
  Future<Event> recordSet({
    required String date,
    required Exercise exercise,
    required int setNumber,
    required int value,
    double? weightKg,
  }) {
    return _write('set_recorded', {
      'exercise_id': exercise.id,
      'date': date,
      'set_number': setNumber,
      _valueField(exercise.measuredIn): value,
      if (weightKg != null) 'weight_kg': jsonNumber(weightKg),
    });
  }

  /// Changes the reps (or seconds) of [set], in the set's own unit.
  Future<Event> setValue(ExerciseSet set, int value) =>
      _changeSet(set, {_valueField(set.measuredIn): value});

  /// Changes the added weight of [set], in kilograms; null removes it
  /// (body weight only).
  Future<Event> setWeight(ExerciseSet set, double? weightKg) => _changeSet(
    set,
    {'weight_kg': weightKg == null ? null : jsonNumber(weightKg)},
  );

  Future<Event> _changeSet(ExerciseSet set, Map<String, Object?> changes) {
    return _write('set_changed', {'target_id': set.id, 'changes': changes});
  }

  /// Deletes a set.
  Future<Event> deleteSet(String setId) =>
      _write('set_deleted', {'target_id': setId});

  /// Undoes [deleteSet].
  Future<Event> restoreSet(String setId) =>
      _write('set_restored', {'target_id': setId});

  /// Saves the steps walked on [date]: a new count, or a change to the
  /// day's count if there is one ([existing]), so a day has one count.
  Future<Event> saveSteps({
    required String date,
    required int steps,
    required StepCount? existing,
  }) {
    if (existing == null) {
      return _write('steps_recorded', {'date': date, 'steps': steps});
    }
    return _write('steps_changed', {
      'target_id': existing.id,
      'changes': {'steps': steps},
    });
  }

  /// Sets how much exercise a full day needs, from [date] on: [rule],
  /// with [sets] for "at least"; a null [rule] leaves exercise out of a
  /// full day.
  Future<Event> setDayGoal({
    required String date,
    required ExerciseDayRule? rule,
    int? sets,
  }) {
    return _write('day_goal_recorded', {
      'date': date,
      if (rule != null) 'rule': rule.jsonName,
      if (rule == ExerciseDayRule.atLeast) 'sets': sets ?? 1,
    });
  }

  /// Sets the daily steps goal from [date] on; null removes it.
  Future<Event> setStepsGoal({required String date, required int? steps}) {
    return _write('steps_goal_recorded', {
      'date': date,
      if (steps != null) 'steps': steps,
    });
  }

  Future<Event> _write(String type, Map<String, Object?> data) {
    return appState.writeEvent(
      module: exerciseModuleName,
      type: type,
      data: data,
    );
  }
}

/// The field a set's value is stored in: `reps` or `seconds`.
String _valueField(MeasuredIn measuredIn) =>
    measuredIn == MeasuredIn.reps ? 'reps' : 'seconds';
