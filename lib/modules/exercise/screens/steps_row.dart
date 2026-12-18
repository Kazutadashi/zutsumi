// SPDX-License-Identifier: GPL-3.0-or-later

/// The Exercise page's row for the day's steps.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../exercise_actions.dart';
import '../step_count.dart';

/// The most steps one day can have; more is surely a typo.
const int maximumStepsPerDay = 200000;

/// The steps walked on the day shown, typed in from a watch or phone:
/// one row with one field, which saves itself (see [EntryField]).
class StepsRow extends StatelessWidget {
  /// Creates the row for [date] (`YYYY-MM-DD`), whose saved count is
  /// [saved] (null if none yet).
  const StepsRow({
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

  Future<void> _save(BuildContext context, String text) async {
    final steps = int.tryParse(text);
    if (steps == null || steps < 0 || steps > maximumStepsPerDay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the steps as a whole number.')),
      );
      return;
    }
    await saveOrShowError(
      context,
      () =>
          ExerciseActions(appState)
              .saveSteps(date: date, steps: steps, existing: saved),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = this.saved;
    return ListRow(
      icon: Icons.directions_walk,
      name: 'Steps',
      // The number, then its unit, as the weight on Food.
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          EntryField(
            // A new field for each day, so typing never carries over.
            key: ValueKey(date),
            width: 88,
            text: saved == null ? '' : '${saved.steps}',
            // Empty, the number's shape, as Sleep's --:--.
            placeholder: '-----',
            semanticLabel: 'Steps',
            onCommit: (text) => _save(context, text),
          ),
          const SizedBox(width: Space.x4),
          Text('steps', style: TypeScale.of(context).small),
        ],
      ),
    );
  }
}
