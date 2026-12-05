// SPDX-License-Identifier: GPL-3.0-or-later

/// The exercise builder: an exercise's attributes, each on its own row.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/links.dart';
import '../../../core/theme.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/widgets/section_card.dart';
import '../exercise.dart';
import '../exercise_actions.dart';
import '../exercise_goal.dart';
import '../exercise_log.dart';
import 'delete_exercise.dart';
import '../../../core/widgets/buttons.dart';

/// The exercise as a list of attributes: a label column on the left
/// (Name, Description, Unit, then the goal's Sets, Per set and Days) and
/// the control for each on the right. The same screen creates and
/// changes an exercise, and everything is on it from the start.
///
/// The goal is saved as its own dated record (`goal_recorded`, from
/// today), so changing it never changes the goal of past days.
class ExerciseFormScreen extends StatefulWidget {
  /// Creates the form for a new exercise, or for changing [exercise].
  const ExerciseFormScreen({super.key, required this.appState, this.exercise});

  /// The app-wide state.
  final AppState appState;

  /// The exercise being changed, or null for a new one.
  final Exercise? exercise;

  @override
  State<ExerciseFormScreen> createState() => _ExerciseFormScreenState();
}

class _ExerciseFormScreenState extends State<ExerciseFormScreen> {
  late final ExerciseLog _log = ExerciseLog.of(widget.appState);
  final String _today = formatDate(today());

  /// The goal in force today, which the form starts with.
  late final ExerciseGoal? _savedGoal = widget.exercise == null
      ? null
      : _log.goalOn(widget.exercise!.id, _today);

  late final TextEditingController _nameField = TextEditingController(
    text: widget.exercise?.name ?? '',
  );
  late final TextEditingController _descriptionField = TextEditingController(
    text: widget.exercise?.description ?? '',
  );
  late MeasuredIn _unit = widget.exercise?.measuredIn ?? MeasuredIn.reps;

  /// A new exercise starts at 3 × 10; an existing one at its goal, or
  /// empty if it has none.
  late final TextEditingController _setsField = TextEditingController(
    text: widget.exercise == null ? '3' : (_savedGoal?.sets.toString() ?? ''),
  );
  late final TextEditingController _perSetField = TextEditingController(
    text: widget.exercise == null ? '10' : (_savedGoal?.value.toString() ?? ''),
  );
  late final Set<int> _days = {...?_savedGoal?.days};

  String? _problem;

  @override
  void initState() {
    super.initState();
    // Save is only offered once there is a name.
    _nameField.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameField.dispose();
    _descriptionField.dispose();
    _setsField.dispose();
    _perSetField.dispose();
    super.dispose();
  }

  /// The goal as filled in, or null for none (Sets empty). Sets a
  /// problem and returns false as the first value if it is not valid.
  (bool, ExerciseGoal?) _readGoal() {
    final setsText = _setsField.text.trim();
    if (setsText.isEmpty) {
      return (true, null);
    }
    final sets = int.tryParse(setsText);
    final perSet = int.tryParse(_perSetField.text.trim());
    if (sets == null || sets < 1 || sets > maximumGoalSets) {
      _problem = 'Sets: a number from 1 to $maximumGoalSets, or empty.';
      return (false, null);
    }
    if (perSet == null || perSet < 1) {
      _problem = 'Per set: a number from 1.';
      return (false, null);
    }
    final goal = ExerciseGoal(
      days: _days,
      sets: sets,
      value: perSet,
      measuredIn: _unit,
    );
    return (true, goal);
  }

  Future<void> _save() async {
    final nameProblem = checkExerciseName(_nameField.text);
    _problem = nameProblem;
    final (isValid, goal) = nameProblem == null ? _readGoal() : (false, null);
    setState(() {});
    if (!isValid) {
      return;
    }
    final actions = ExerciseActions(widget.appState);
    final exercise = widget.exercise;
    final saved = await saveOrShowError(context, () async {
      String exerciseId;
      if (exercise == null) {
        final created = await actions.createExercise(
          name: _nameField.text,
          measuredIn: _unit,
          description: _descriptionField.text,
        );
        exerciseId = created.id;
      } else {
        await actions.changeExercise(
          exercise,
          name: _nameField.text,
          measuredIn: _unit,
          description: _descriptionField.text,
        );
        exerciseId = exercise.id;
      }
      // Only a goal that changed is written, so the goals' history
      // holds real changes only.
      if (goal != _savedGoal) {
        await actions.setGoal(exerciseId: exerciseId, date: _today, goal: goal);
      }
    });
    if (saved && mounted) {
      Navigator.of(context).pop();
    }
  }

  /// Deletes the exercise (its sets stay in the data) and closes the
  /// form.
  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    final deleted = await deleteExerciseWithUndo(
      context,
      widget.appState,
      widget.exercise!,
    );
    if (deleted && mounted) {
      navigator.pop();
    }
  }

  /// Everything the user can change here, for the discard guard.
  String _snapshot() => [
    _nameField.text,
    _descriptionField.text,
    _unit.name,
    _setsField.text,
    _perSetField.text,
    (_days.toList()..sort()).join(','),
  ].join('\n');

  /// Adds [by] to the number in [field], never below 1.
  void _nudge(TextEditingController field, int by) {
    final current = int.tryParse(field.text.trim()) ?? 0;
    final next = current + by < 1 ? 1 : current + by;
    setState(() => field.text = '$next');
  }

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final textTheme = Theme.of(context).textTheme;
    final hasName = _nameField.text.trim().isNotEmpty;
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close without saving',
            icon: const Icon(Icons.close),
            // Through the discard guard, like the back button.
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(exercise?.name ?? 'New exercise'),
          actions: [AppBarSaveButton(onPressed: hasName ? _save : null)],
        ),
        body: ListView(
          padding: belowNavigationBar(context, const EdgeInsets.all(16)),
          // The same layout as every form: fields on the page with their
          // labels on the border, a small label over each choice.
          children: [
            TextField(
              controller: _nameField,
              autofocus: exercise == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            const SizedBox(height: Spacing.medium),
            TextField(
              controller: _descriptionField,
              textCapitalization: TextCapitalization.sentences,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            // Every link in the description, as a row that opens it in
            // the browser: a video or a guide on how it is done.
            ListenableBuilder(
              listenable: _descriptionField,
              builder: (context, _) =>
                  _LinkList(links: findLinks(_descriptionField.text)),
            ),
            const SizedBox(height: Spacing.screen),
            const FieldLabel('Unit'),
            SegmentedButton<MeasuredIn>(
              expandedInsets: EdgeInsets.zero,
              segments: const [
                ButtonSegment(value: MeasuredIn.reps, label: Text('Reps')),
                ButtonSegment(
                  value: MeasuredIn.seconds,
                  label: Text('Seconds'),
                ),
              ],
              selected: {_unit},
              onSelectionChanged: (choice) =>
                  setState(() => _unit = choice.single),
            ),
            const SizedBox(height: 24),
            Text('Goal', style: textTheme.titleMedium),
            const SizedBox(height: Spacing.medium),
            // Sets and the reps (or seconds) of each, side by side, as
            // the goal reads: 3 sets of 10.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Stepper(
                    field: _setsField,
                    label: 'Sets',
                    onNudge: (by) => _nudge(_setsField, by),
                  ),
                ),
                const SizedBox(width: Spacing.medium),
                Expanded(
                  child: _Stepper(
                    field: _perSetField,
                    label: _unit == MeasuredIn.reps
                        ? 'Reps per set'
                        : 'Seconds per set',
                    onNudge: (by) => _nudge(
                      _perSetField,
                      _unit == MeasuredIn.reps ? by : by * 5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.screen),
            const FieldLabel('Days'),
            Row(
              children: [
                for (var day = 1; day <= 7; day++) ...[
                  if (day > 1) const SizedBox(width: 6),
                  Expanded(child: _dayButton(day)),
                ],
              ],
            ),
            if (_problem != null) ...[
              const SizedBox(height: Spacing.small),
              ProblemText(_problem!),
            ],
            if (exercise != null) ...[
              const SizedBox(height: 24),
              DeleteButton(label: 'Delete exercise', onPressed: _delete),
            ],
          ],
        ),
      ),
    );
  }

  /// A day of the week, picked or not: filled when picked, outlined when
  /// not, with its short name.
  Widget _dayButton(int day) {
    final colors = Theme.of(context).colorScheme;
    final isPicked = _days.contains(day);
    return Semantics(
      selected: isPicked,
      button: true,
      label: fullWeekdayNames[day - 1],
      excludeSemantics: true,
      child: Material(
        color: isPicked ? colors.primary : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          side: BorderSide(color: isPicked ? colors.primary : colors.outline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(controlRadius),
          onTap: () => setState(() {
            if (!_days.remove(day)) {
              _days.add(day);
            }
          }),
          child: SizedBox(
            height: 44,
            child: Center(
              child: FittedBox(
                child: Text(
                  shortWeekdayNames[day - 1],
                  style: TextStyle(
                    color: isPicked ? colors.onPrimary : colors.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The weekdays in full, Monday first, for screen readers.
const List<String> fullWeekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// A number with − and + on either side, all in one outlined box, its
/// label above: a compact stepper. The number can also be typed.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.field,
    required this.label,
    required this.onNudge,
  });

  final TextEditingController field;
  final String label;
  final ValueChanged<int> onNudge;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(controlRadius),
            border: Border.all(color: colors.outline.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: '$label: fewer',
                onPressed: () => onNudge(-1),
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: Semantics(
                  label: label,
                  child: TextField(
                    controller: field,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                    // The box around all three is the field's outline.
                    decoration: const InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: '$label: more',
                onPressed: () => onNudge(1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The links found in the description, one row each: an icon, the link
/// in short, and a press opens it in the browser.
class _LinkList extends StatelessWidget {
  const _LinkList({required this.links});

  final List<String> links;

  Future<void> _open(BuildContext context, String link) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await openLink(link)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) {
      return const SizedBox();
    }
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: Spacing.small),
      child: Column(
        children: [
          for (final link in links)
            ListTile(
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              leading: Icon(Icons.open_in_new, color: colors.primary),
              title: Text(
                describeLink(link),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.primary),
              ),
              onTap: () => _open(context, link),
            ),
        ],
      ),
    );
  }
}
