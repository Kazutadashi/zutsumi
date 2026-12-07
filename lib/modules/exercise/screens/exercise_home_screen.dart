// SPDX-License-Identifier: GPL-3.0-or-later

/// The exercise module's main screen, the tracker: the day's exercises,
/// each with a number field per set to type what was done.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/links.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../exercise.dart';
import '../exercise_log.dart';
import 'exercise_form_screen.dart';
import 'exercise_list_screen.dart';
import 'set_fields.dart';
import 'steps_card.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/iso_void.dart';
import '../../../core/widgets/iso_block_border.dart';

/// The tracker. Exercises are built in their own form (see
/// [ExerciseFormScreen]) and listed on [ExerciseListScreen]; here they
/// are only used.
///
/// The exercises planned for the day shown come first, in a "Planned"
/// card, each with a field per planned set. The others follow in "Other
/// exercises", hidden until "Show" is pressed (except any with sets on
/// the day), each with one field. Typing a number into a field logs a
/// set of exactly that.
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
    return IsoBackdrop(
      // The tab in Home's world: its sky behind the title, its land
      // under the page (see iso_void.dart).
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: tabAppBar(
          context,
          title: const Text('Exercise'),
          day: shownDay,
          onDayChanged: showDay,
          actions: [
            ActionButton(
              icon: Icons.format_list_bulleted,
              label: 'Exercises',
              onPressed: () =>
                  _open(ExerciseListScreen(appState: widget.appState)),
            ),
          ],
        ),
        body: RefreshIndicator(
          // Pull down to read the data folder again, for example after a
          // sync.
          onRefresh: widget.appState.reloadEvents,
          child: ListenableBuilder(
            listenable: widget.appState,
            builder: (context, _) {
              final log = ExerciseLog.of(widget.appState);
              final date = formatDate(shownDay);
              bool isPlanned(Exercise exercise) =>
                  log.goalOn(exercise.id, date)?.isPlannedOn(shownDay) ?? false;
              final planned = log.activeExercises.where(isPlanned).toList();
              final others = log.activeExercises
                  .where((exercise) => !isPlanned(exercise))
                  .toList();
              final newExercise = ActionButton(
                icon: Icons.add,
                label: 'New',
                onPressed: () =>
                    _open(ExerciseFormScreen(appState: widget.appState)),
              );
              return ListView(
                // Pull to refresh works even when the content is short.
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pagePadding,
                children: [
                  if (log.invalidCount > 0)
                    ProblemText(
                      '${log.invalidCount} items in the data could not be read '
                      'and are not shown.',
                    ),
                  // The day's steps first: one number, typed in once a day.
                  StepsCard(
                    appState: widget.appState,
                    date: date,
                    saved: log.stepsOn(date),
                  ),
                  // The day's plan first, always: a day with nothing
                  // planned says so, and shows no other day's exercises.
                  SectionCard(
                    children: [
                      CardHeader(
                        icon: Icons.event_available,
                        title: 'Planned',
                        action: newExercise,
                      ),
                      if (planned.isEmpty)
                        NoteText(
                          log.activeExercises.isEmpty
                              ? 'No exercises yet.'
                              : 'Nothing planned for '
                                    '${fullWeekdayNames[shownDay.weekday - 1]}.',
                        ),
                      for (final (index, exercise) in planned.indexed)
                        _row(
                          log,
                          exercise,
                          date,
                          isPlanned: true,
                          isFirst: index == 0,
                        ),
                    ],
                  ),
                  // The rest, hidden unless asked for: only those with
                  // sets on the day stay in view, so nothing logged hides.
                  if (others.isNotEmpty)
                    SectionCard(
                      children: [
                        CardHeader(
                          icon: Icons.format_list_bulleted,
                          title: 'Other exercises',
                          action: TextButton.icon(
                            onPressed: () =>
                                setState(() => _showsOthers = !_showsOthers),
                            icon: Icon(
                              _showsOthers
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                            ),
                            label: Text(
                              _showsOthers ? 'Hide' : 'Show ${others.length}',
                            ),
                          ),
                        ),
                        for (final (index, exercise) in [
                          for (final exercise in others)
                            if (_showsOthers ||
                                log.setsOn(date, exercise.id).isNotEmpty)
                              exercise,
                        ].indexed)
                          _row(
                            log,
                            exercise,
                            date,
                            isPlanned: false,
                            isFirst: index == 0,
                          ),
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// One exercise: its name, its goal (or its unit) and a chevron, which
  /// together open the exercise's form; then the set fields. A hairline
  /// above it unless it is [isFirst] in its card.
  Widget _row(
    ExerciseLog log,
    Exercise exercise,
    String date, {
    required bool isPlanned,
    bool isFirst = false,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final goal = log.goalOn(exercise.id, date);
    final sameUnit = goal != null && goal.measuredIn == exercise.measuredIn;
    final colors = Theme.of(context).colorScheme;
    final linkCount = findLinks(exercise.description ?? '').length;
    // Each exercise is a block of its own, on the page's tint inside the
    // white card, so the card reads as a list of separate exercises,
    // each with its sets, not one run of fields.
    return Container(
      // A key per exercise and day, so typed numbers stay with the right
      // exercise and a new day starts clean.
      key: ValueKey('${exercise.id}/$date'),
      margin: EdgeInsets.only(top: isFirst ? Spacing.tight : Spacing.small),
      padding: const EdgeInsets.fromLTRB(
        Spacing.medium,
        Spacing.tight,
        Spacing.tight,
        Spacing.medium,
      ),
      // A small block in the card, on the void's color.
      decoration: isoBlock(context, color: colors.surface, depth: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The name and its goal open the exercise itself, as the
          // chevron says: one press, one level.
          InkWell(
            borderRadius: BorderRadius.zero,
            onTap: () => _open(
              ExerciseFormScreen(appState: widget.appState, exercise: exercise),
            ),
            child: Row(
              children: [
                // The name, two lines if it is long (never cut
                // short); under it, only when its notes have links,
                // how many, small and gray. The goal (or the unit)
                // is at the right.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.name,
                          style: textTheme.titleMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (linkCount > 0)
                          Row(
                            children: [
                              Icon(Icons.link, size: 16, color: muted),
                              const SizedBox(width: Spacing.tight),
                              Flexible(
                                child: Text(
                                  linkCount == 1
                                      ? '1 link'
                                      : '$linkCount links',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: Spacing.small),
                // The goal, set like a value: a small gray "Goal" over
                // "3 × 13 reps" in semibold, at the right, as a figure
                // of the exercise. At most about half the row, so with
                // very large text it gives way rather than run off.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        sameUnit ? 'Goal' : 'No goal',
                        style: textTheme.labelSmall?.copyWith(color: muted),
                      ),
                      Text(
                        sameUnit
                            ? goal.describe()
                            : (exercise.measuredIn == MeasuredIn.reps
                                  ? 'reps'
                                  : 'seconds'),
                        style: sameUnit
                            ? textTheme.titleSmall
                            : textTheme.bodyMedium?.copyWith(color: muted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Tooltip(
                  message: 'Edit ${exercise.name}',
                  child: SizedBox(
                    width: 32,
                    height: 48,
                    child: Icon(Icons.chevron_right, color: muted),
                  ),
                ),
              ],
            ),
          ),
          SetFields(
            appState: widget.appState,
            exercise: exercise,
            date: date,
            sets: log.setsOn(date, exercise.id),
            slots: isPlanned && sameUnit ? goal.sets : 1,
            hint: sameUnit ? goal.value : null,
          ),
        ],
      ),
    );
  }
}
