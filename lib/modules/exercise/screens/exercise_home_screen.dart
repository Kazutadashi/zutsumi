// SPDX-License-Identifier: GPL-3.0-or-later

/// The exercise module's main screen, the tracker: the day's steps, then
/// the day's exercises, each with a number field per set to type what
/// was done.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/links.dart';
import '../../../core/number_input.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/link_buttons.dart';
import '../../../core/widgets/section_card.dart' show ProblemText;
import '../exercise.dart';
import '../exercise_log.dart';
import 'exercise_form_screen.dart';
import 'exercise_list_screen.dart';
import 'set_fields.dart';
import 'steps_row.dart';

/// The tracker. Exercises are built in their own form (see
/// [ExerciseFormScreen]) and listed on [ExerciseListScreen]; here they
/// are only used.
///
/// Steps come first. Then the exercises planned for the day shown, each
/// with a field per planned set, and "New exercise". The others follow
/// under "Other", hidden until "Show" is pressed (except any with sets
/// on the day), each with one field. Typing a number into a field logs
/// a set of exactly that.
class ExerciseHomeScreen extends StatefulWidget {
  /// Creates the screen.
  const ExerciseHomeScreen({super.key, required this.appState});

  /// The app-wide state, with the event log.
  final AppState appState;

  @override
  State<ExerciseHomeScreen> createState() => _ExerciseHomeScreenState();
}

class _ExerciseHomeScreenState extends State<ExerciseHomeScreen>
    with FollowsToday {
  @override
  AppState get dayState => widget.appState;

  /// Whether the exercises not planned for the day are all shown. They
  /// start hidden, on every day, so the page is the day's plan; any
  /// with sets on the day stays in view.
  bool _showsOthers = false;

  void _open(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: true),
        header: ScreenHeader(
          title: 'Exercise',
          action: HeaderAction(
            icon: Icons.format_list_bulleted,
            tooltip: 'Exercises',
            onPressed: () =>
                _open(ExerciseListScreen(appState: widget.appState)),
          ),
          day: shownDay,
          onDayChanged: showDay,
        ),
        body: RefreshIndicator(
          // Pull down to read the data folder again, for example after a
          // sync.
          onRefresh: widget.appState.reloadEvents,
          child: ListenableBuilder(
            listenable: widget.appState,
            builder: (context, _) => _page(ExerciseLog.of(widget.appState)),
          ),
        ),
      ),
    );
  }

  Widget _page(ExerciseLog log) {
    final date = formatDate(shownDay);
    bool isPlanned(Exercise exercise) =>
        log.goalOn(exercise.id, date)?.isPlannedOn(shownDay) ?? false;
    final planned = log.activeExercises.where(isPlanned).toList();
    final others = log.activeExercises
        .where((exercise) => !isPlanned(exercise))
        .toList();
    // The others in view: all once shown, else those with sets that
    // day, so nothing logged hides.
    final othersShown = [
      for (final exercise in others)
        if (_showsOthers || log.setsOn(date, exercise.id).isNotEmpty) exercise,
    ];
    final stepsGoal = log.stepsGoalOn(date);
    return ListView(
      // Pull to refresh works even when the content is short.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: Space.x32),
      children: [
        if (log.invalidCount > 0)
          ProblemText(
            '${log.invalidCount} items in the data could not be read '
            'and are not shown.',
          ),
        Section(
          label: 'Steps',
          figure: stepsGoal == null
              ? null
              : 'Goal ${formatThousands(stepsGoal)}',
          isFirst: true,
          children: [
            StepsRow(
              appState: widget.appState,
              date: date,
              saved: log.stepsOn(date),
            ),
          ],
        ),
        // The day's plan, always: a day with nothing planned says so,
        // and shows no other day's exercises.
        Section(
          label: 'Planned',
          figure: planned.isEmpty ? null : '${planned.length}',
          children: [
            if (planned.isEmpty)
              ListRow(
                name: log.activeExercises.isEmpty
                    ? 'No exercises yet'
                    : 'Nothing planned for '
                          '${fullWeekdayNames[shownDay.weekday - 1]}',
                isMuted: true,
              ),
            for (final exercise in planned)
              _ExerciseRow(
                // A key per exercise and day, so typed numbers stay with
                // the right exercise and a new day starts clean.
                key: ValueKey('${exercise.id}/$date'),
                appState: widget.appState,
                log: log,
                exercise: exercise,
                date: date,
                isPlanned: true,
                onOpen: () => _open(
                  ExerciseFormScreen(
                    appState: widget.appState,
                    exercise: exercise,
                  ),
                ),
              ),
            ListRow.action(
              name: 'New exercise',
              onTap: () => _open(ExerciseFormScreen(appState: widget.appState)),
            ),
          ],
        ),
        if (others.isNotEmpty)
          Section(
            label: 'Other',
            figure: '${others.length}',
            children: [
              for (final exercise in othersShown)
                _ExerciseRow(
                  key: ValueKey('${exercise.id}/$date'),
                  appState: widget.appState,
                  log: log,
                  exercise: exercise,
                  date: date,
                  isPlanned: false,
                  onOpen: () => _open(
                    ExerciseFormScreen(
                      appState: widget.appState,
                      exercise: exercise,
                    ),
                  ),
                ),
              ListRow.action(
                icon: _showsOthers ? Icons.expand_less : Icons.expand_more,
                name: _showsOthers ? 'Hide' : 'Show ${others.length}',
                onTap: () => setState(() => _showsOthers = !_showsOthers),
              ),
            ],
          ),
      ],
    );
  }
}

/// One exercise: its name and goal (or its unit) at the left, which
/// open the exercise's form, with a button for the links in its notes,
/// if any; and its set fields at the right.
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    super.key,
    required this.appState,
    required this.log,
    required this.exercise,
    required this.date,
    required this.isPlanned,
    required this.onOpen,
  });

  final AppState appState;
  final ExerciseLog log;
  final Exercise exercise;
  final String date;

  /// Whether the exercise is planned for the day: then it has a field
  /// per planned set, else one.
  final bool isPlanned;

  /// Opens the exercise's form.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final goal = log.goalOn(exercise.id, date);
    final sameUnit = goal != null && goal.measuredIn == exercise.measuredIn;
    final links = findLinks(exercise.description ?? '');
    final name = InkWell(
      onTap: onOpen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Space.row),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Two lines if it is long, never cut short.
            Text(
              exercise.name,
              style: type.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              sameUnit ? goal.describe() : exercise.measuredIn.unit,
              style: type.small,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
    // The name, and at its right the links in its notes, ready to open
    // at a press without going into the exercise: one small button, so
    // they take no room of their own.
    final named = links.isEmpty
        ? name
        : Row(
            children: [
              Expanded(child: name),
              LinksButton(links: links),
            ],
          );
    final sets = SetFields(
      appState: appState,
      exercise: exercise,
      date: date,
      sets: log.setsOn(date, exercise.id),
      slots: isPlanned && sameUnit ? goal.sets : 1,
      hint: sameUnit ? goal.value : null,
      lastTime: log.lastSessionBefore(exercise.id, date),
      weightHint: exercise.withWeight
          ? log.lastWeight(exercise.id, date)
          : null,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.x16, Space.x4, Space.x8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The sets beside the name; with weight, their two lines of
          // fields need the row's width, so they go under it.
          if (exercise.withWeight) ...[
            Padding(
              padding: const EdgeInsets.only(top: Space.x8),
              child: named,
            ),
            sets,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: Space.x8),
                    child: named,
                  ),
                ),
                const SizedBox(width: Space.x8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.62,
                  ),
                  child: sets,
                ),
              ],
            ),
          const SizedBox(height: Space.x8),
        ],
      ),
    );
  }
}
