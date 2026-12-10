// SPDX-License-Identifier: GPL-3.0-or-later

/// Made-up workouts and steps for the demo (see `demo_plan.dart`).
library;

import '../../core/dates.dart';
import '../../core/module.dart';
import 'exercise_log.dart';

/// One made-up exercise: its name, reps or seconds, its best set on the
/// first day, and its workout (push, pull or legs).
typedef _DemoExercise = ({
  String name,
  String measuredIn,
  int start,
  String workout,
});

/// A dozen common bodyweight exercises, in three workouts.
const List<_DemoExercise> _exercises = [
  (name: 'Push-up', measuredIn: 'reps', start: 12, workout: 'push'),
  (name: 'Dip', measuredIn: 'reps', start: 6, workout: 'push'),
  (name: 'Pike push-up', measuredIn: 'reps', start: 8, workout: 'push'),
  (name: 'Plank', measuredIn: 'seconds', start: 40, workout: 'push'),
  (name: 'Pull-up', measuredIn: 'reps', start: 4, workout: 'pull'),
  (name: 'Australian row', measuredIn: 'reps', start: 10, workout: 'pull'),
  (name: 'Hanging leg raise', measuredIn: 'reps', start: 6, workout: 'pull'),
  (name: 'Dead hang', measuredIn: 'seconds', start: 30, workout: 'pull'),
  (name: 'Squat', measuredIn: 'reps', start: 20, workout: 'legs'),
  (name: 'Lunge', measuredIn: 'reps', start: 12, workout: 'legs'),
  (name: 'Glute bridge', measuredIn: 'reps', start: 15, workout: 'legs'),
  (name: 'Calf raise', measuredIn: 'reps', start: 20, workout: 'legs'),
];

/// The days of the week (ISO numbers, 1 is Monday) each workout is
/// planned for: push Monday, Thursday and Sunday, pull Tuesday and
/// Friday, legs Wednesday and Saturday. Every day has a workout, so the
/// demo (and the README's pictures of it) never opens on an empty
/// Exercise tab.
const Map<String, List<int>> _workoutDays = {
  'push': [1, 4, 7],
  'pull': [2, 5],
  'legs': [3, 6],
};

/// How many days apart the goals are raised, as the sets get easier.
const int _goalStep = 30;

/// The exercises above, each with a goal of 3 sets on its workout's
/// days, raised every month as they get better; trained on most planned
/// days, every planned set met on a full day (see `DemoPlan.isFullDay`),
/// sometimes short or skipped on others. The day's steps are typed in
/// each evening (at lunch today), slowly going up, against a goal of
/// 8,000 that every full day meets.
List<DemoEvent> exerciseDemoEvents(DemoPlan plan) {
  final events = <DemoEvent>[];
  final ids = <String, String>{};
  for (final (index, exercise) in _exercises.indexed) {
    // A minute apart, so they keep the order of the list.
    final created = plan.event(
      plan.at(plan.firstDay, 7 + index / 60),
      exerciseModuleName,
      'exercise_created',
      {
        'name': exercise.name,
        'measured_in': exercise.measuredIn,
        // Done with weight: a weight beside each set's reps.
        if (exercise.name == 'Dip') 'with_weight': true,
        // Notes with links, as people keep them: how it is done.
        if (exercise.name == 'Pike push-up')
          'description':
              'Hips high, head between the arms. Progressions: '
              'https://example.com/pike-push-up and a video: '
              'https://example.org/videos/pike-push-up-form',
      },
    );
    ids[exercise.name] = created.id;
    events.add(created);
  }
  events.add(
    plan.event(
      plan.at(plan.firstDay, 7.3),
      exerciseModuleName,
      'steps_goal_recorded',
      {'date': formatDate(plan.firstDay), 'steps': 8000},
    ),
  );

  /// The best set of [exercise] on a day [ago] days before today: from
  /// its start on the first day to about 60 % more today.
  int bestOn(_DemoExercise exercise, int ago) {
    final progress = 1 - ago / (plan.dayCount - 1);
    return (exercise.start * (1 + 0.6 * progress)).round();
  }

  /// The goal's reps or seconds: a little under the best, so the goal is
  /// met on a good day and not always on others.
  int goalOn(_DemoExercise exercise, int ago) {
    final isReps = exercise.measuredIn == 'reps';
    final value = bestOn(exercise, ago) - (isReps ? 3 : 8);
    return value < 1 ? 1 : value;
  }

  for (final day in plan.days) {
    final date = formatDate(day);
    final ago = plan.daysAgo(day);
    final isToday = ago == 0;
    final isFull = plan.isFullDay(day);

    // Every month (and on the first day), each goal is raised to fit.
    final sinceStart = plan.dayCount - 1 - ago;
    if (sinceStart % _goalStep == 0) {
      for (final (index, exercise) in _exercises.indexed) {
        events.add(
          plan.event(
            plan.at(day, 7.2 + index / 600),
            exerciseModuleName,
            'goal_recorded',
            {
              'exercise_id': ids[exercise.name],
              'date': date,
              'days': _workoutDays[exercise.workout],
              'sets': 3,
              exercise.measuredIn: goalOn(exercise, ago),
            },
          ),
        );
      }
    }

    // In the evening, but in the morning today, so it shows all day.
    var minute = isToday ? 7 * 60.0 : 18 * 60.0;
    for (final exercise in _exercises) {
      if (!_workoutDays[exercise.workout]!.contains(day.weekday)) {
        continue;
      }
      // Not every planned workout happens, nor in full.
      if (!isFull && plan.chance(0.2)) {
        continue;
      }
      final setCount = isFull || plan.chance(0.6) ? 3 : 2;
      final isReps = exercise.measuredIn == 'reps';
      final best =
          bestOn(exercise, ago) + (isFull ? 0 : plan.wobble(2).round());
      for (var number = 1; number <= setCount; number++) {
        // Each set a little weaker than the one before.
        final value = best - (number - 1) * (isReps ? 1 : 3);
        events.add(
          plan.event(
            plan.soFar(day, minute / 60),
            exerciseModuleName,
            'set_recorded',
            {
              'exercise_id': ids[exercise.name],
              'date': date,
              'set_number': number,
              exercise.measuredIn: value < 1 ? 1 : value,
              // Weighted dips once they get easy, the weight going up.
              if (exercise.name == 'Dip' && ago < plan.dayCount / 2)
                'weight_kg': ago < plan.dayCount / 4 ? 7.5 : 5,
            },
          ),
        );
        minute += 3;
      }
    }

    // Steps: typed in at night, or at lunch so far today. Slowly walking
    // more over the months, so the chart and Lately show a rise.
    final progress = 1 - ago / (plan.dayCount - 1);
    final usual = (6500 + 2500 * progress + plan.wobble(2000)).round();
    events.add(
      plan.event(
        plan.soFar(day, isToday ? 13 : 21.5),
        exerciseModuleName,
        'steps_recorded',
        {
          'date': date,
          'steps': isFull ? 8200 + plan.random.nextInt(3000) : usual,
        },
      ),
    );
  }
  return events;
}
