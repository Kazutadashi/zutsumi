// SPDX-License-Identifier: GPL-3.0-or-later

/// The Exercise page's field for the day's steps.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/widgets/save_on_leave_field.dart';
import '../../../core/number_input.dart';
import '../exercise_actions.dart';
import '../exercise_log.dart';
import '../step_count.dart';

/// The most steps one day can have; more is surely a typo.
const int maximumStepsPerDay = 200000;

/// The steps walked on the day shown, typed in from a watch or phone:
/// one field on the page, which saves itself (see [SaveOnLeaveField]).
class StepsCard extends StatelessWidget {
  /// Creates the field for [date] (`YYYY-MM-DD`), whose saved count is
  /// [saved] (null if none yet).
  const StepsCard({
    super.key,
    required this.appState,
    required this.date,
    required this.saved,
  });

  /// The app-wide state, which writes the events.
  final AppState appState;

  /// The day shown.
  final String date;

  /// The day's saved count, if any.
  final StepCount? saved;

  @override
  Widget build(BuildContext context) {
    final saved = this.saved;
    final goal = ExerciseLog.of(appState).stepsGoalOn(date);
    return MetricCard(
      icon: Icons.directions_walk,
      title: 'Steps',
      subtitle: goal == null ? 'Today' : 'Goal ${formatThousands(goal)}',
      field: SaveOnLeaveField(
        // A new field for each day, so typing never carries over.
        key: ValueKey(date),
        label: 'Steps',
        isCompact: true,
        savedText: saved == null ? '' : '${saved.steps}',

        onSave: (text) async {
          final steps = int.tryParse(text);
          if (steps == null || steps < 0 || steps > maximumStepsPerDay) {
            return 'Enter the steps as a whole number.';
          }
          final isSaved = await saveOrShowError(
            context,
            () =>
                ExerciseActions(appState)
                    .saveSteps(date: date, steps: steps, existing: saved),
          );
          return isSaved ? null : 'Not saved.';
        },
      ),
    );
  }
}
