// SPDX-License-Identifier: GPL-3.0-or-later

/// Every exercise, with its goal and days, to open.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../exercise.dart';
import '../exercise_log.dart';
import 'exercise_form_screen.dart';

/// The list of exercises: name, goal and days, one row each, like the
/// rows on every tab. Pressing one opens it in [ExerciseFormScreen],
/// which can also delete it (its sets stay in the data); "New
/// exercise", the last row, makes another.
class ExerciseListScreen extends StatelessWidget {
  /// Creates the screen.
  const ExerciseListScreen({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  void _open(BuildContext context, Exercise? exercise) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            ExerciseFormScreen(appState: appState, exercise: exercise),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(title: 'Exercises', hasBack: true),
        body: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final exercises = ExerciseLog.of(appState).activeExercises;
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                Section(
                  label: 'All exercises',
                  figure: exercises.isEmpty ? null : '${exercises.length}',
                  isFirst: true,
                  children: [
                    if (exercises.isEmpty)
                      const ListRow(name: 'No exercises yet', isMuted: true),
                    for (final exercise in exercises)
                      _ExerciseRow(
                        appState: appState,
                        exercise: exercise,
                        onTap: () => _open(context, exercise),
                      ),
                    ListRow.action(
                      name: 'New exercise',
                      onTap: () => _open(context, null),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One exercise: its name, today's goal (or its unit) under it, and the
/// goal's days at the right.
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.appState,
    required this.exercise,
    required this.onTap,
  });

  final AppState appState;
  final Exercise exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final goal = ExerciseLog.of(
      appState,
    ).goalOn(exercise.id, formatDate(today()));
    final unit = exercise.measuredIn == MeasuredIn.reps ? 'Reps' : 'Seconds';
    final days = goal?.describeDays();
    return ListRow(
      name: exercise.name,
      detail: goal == null ? unit : goal.describe(),
      trailing: days == null || days.isEmpty
          ? null
          : Text(days, style: TypeScale.of(context).small),
      opens: true,
      onTap: onTap,
    );
  }
}
