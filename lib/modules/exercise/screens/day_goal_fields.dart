// SPDX-License-Identifier: GPL-3.0-or-later

/// The exercise module's fields on the Day goals screen: how much
/// exercise a full day needs, and the steps goal.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/widgets/goal_number_field.dart';
import '../../../core/ui/choice_tabs.dart';
import '../../../core/ui/section.dart';
import '../day_goals.dart';
import '../exercise_actions.dart';
import '../exercise_log.dart';

/// The choices for exercise on a full day: every planned set, at least
/// some sets of anything (1 for "no zero days"), or not part of it.
enum _Choice { allPlanned, atLeast, off }

/// How much exercise a full day needs: a choice of All planned, At
/// least (with the number of sets) and Off, saved from today on.
class ExerciseDayGoalFields extends StatelessWidget {
  /// Creates the fields.
  const ExerciseDayGoalFields({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  Future<void> _save(
    BuildContext context,
    ExerciseDayRule? rule, {
    int? sets,
  }) async {
    await saveOrShowError(
      context,
      () =>
          ExerciseActions(appState)
              .setDayGoal(date: formatDate(today()), rule: rule, sets: sets),
    );
  }

  @override
  Widget build(BuildContext context) {
    final goal = ExerciseLog.of(appState).dayGoalOn(formatDate(today()));
    final choice = switch (goal.rule) {
      ExerciseDayRule.allPlanned => _Choice.allPlanned,
      ExerciseDayRule.atLeast => _Choice.atLeast,
      null => _Choice.off,
    };
    void choose(_Choice picked) {
      switch (picked) {
        case _Choice.allPlanned:
          _save(context, ExerciseDayRule.allPlanned);
        case _Choice.atLeast:
          _save(context, ExerciseDayRule.atLeast, sets: 1);
        case _Choice.off:
          _save(context, null);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChoiceRow<_Choice>(
          name: 'Needs',
          choices: const [
            (_Choice.allPlanned, 'Planned'),
            (_Choice.atLeast, 'At least'),
            (_Choice.off, 'Off'),
          ],
          selected: choice,
          onChanged: choose,
        ),
        if (choice == _Choice.atLeast) ...[
          const RowDivider(),
          GoalNumberField(
            label: 'Sets, any exercise',
            suffix: 'sets',
            value: goal.sets,
            most: maximumDaySets,
            // Emptied, it goes back to 1 set: "at least" needs a number.
            onCommit: (sets) =>
                _save(context, ExerciseDayRule.atLeast, sets: sets ?? 1),
          ),
        ],
      ],
    );
  }
}

/// The daily steps goal, saved from today on; empty for none.
class StepsGoalField extends StatelessWidget {
  /// Creates the field.
  const StepsGoalField({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final todayDate = formatDate(today());
    return GoalNumberField(
      label: 'Steps a day',
      suffix: 'steps',
      hint: '-----',
      value: ExerciseLog.of(appState).stepsGoalOn(todayDate),
      most: maximumStepsGoal,
      onCommit: (steps) => saveOrShowError(
        context,
        () =>
            ExerciseActions(appState)
                .setStepsGoal(date: todayDate, steps: steps),
      ),
    );
  }
}
