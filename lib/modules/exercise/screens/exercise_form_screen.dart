// SPDX-License-Identifier: GPL-3.0-or-later

/// The exercise builder: an exercise's attributes, each on its own row.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/links.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/widgets/link_buttons.dart';
import '../../../core/ui/choice_tabs.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../exercise.dart';
import '../exercise_actions.dart';
import '../exercise_goal.dart';
import '../exercise_log.dart';
import 'delete_exercise.dart';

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
  late bool _withWeight = widget.exercise?.withWeight ?? false;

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
          withWeight: _withWeight,
        );
        exerciseId = created.id;
      } else {
        await actions.changeExercise(
          exercise,
          name: _nameField.text,
          measuredIn: _unit,
          description: _descriptionField.text,
          withWeight: _withWeight,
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
    '$_withWeight',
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
    final hasName = _nameField.text.trim().isNotEmpty;
    final perSet = _unit == MeasuredIn.reps ? 'Reps per set' : 'Seconds per set';
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        body: LandscapePage(
          headerHeight: ScreenHeader.heightFor(hasDay: false),
          header: ScreenHeader(
            title: exercise?.name ?? 'New exercise',
            hasBack: true,
            action: HeaderSaveButton(onPressed: hasName ? _save : null),
          ),
          body: ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              // What the exercise is, and how it is counted.
              Section(
                label: 'Exercise',
                isFirst: true,
                children: [
                  TextEntryRow(
                    name: 'Name',
                    controller: _nameField,
                    autofocus: exercise == null,
                    // Redraw: Save needs a name.
                    onChanged: (_) => setState(() {}),
                  ),
                  TextEntryRow(
                    name: 'Description',
                    controller: _descriptionField,
                    // How to name a link, shown as an example.
                    hint: '[Back stretches](https://…)',
                    maxLines: 5,
                  ),
                  // Every link in the description, each opening it in
                  // the browser: a video or a guide on how it is done.
                  ListenableBuilder(
                    listenable: _descriptionField,
                    builder: (context, _) {
                      final links = findLinks(_descriptionField.text);
                      return links.isEmpty
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.x16,
                              ),
                              child: LinkButtons(links: links),
                            );
                    },
                  ),
                  ChoiceRow<MeasuredIn>(
                    name: 'Unit',
                    choices: const [
                      (MeasuredIn.reps, 'Reps'),
                      (MeasuredIn.seconds, 'Seconds'),
                    ],
                    selected: _unit,
                    onChanged: (unit) => setState(() => _unit = unit),
                  ),
                  // A weight field beside each set's reps on the Exercise
                  // tab. A square check box: the app has no round shapes.
                  ListRow(
                    name: 'With weight',
                    onTap: () => setState(() => _withWeight = !_withWeight),
                    trailing: Checkbox(
                      value: _withWeight,
                      semanticLabel: 'With weight',
                      onChanged: (value) =>
                          setState(() => _withWeight = value ?? false),
                    ),
                  ),
                ],
              ),
              // The goal, as it reads: 3 sets of 10, on these days.
              Section(
                label: 'Goal',
                children: [
                  _StepperRow(
                    field: _setsField,
                    label: 'Sets',
                    onNudge: (by) => _nudge(_setsField, by),
                  ),
                  _StepperRow(
                    field: _perSetField,
                    label: perSet,
                    onNudge: (by) => _nudge(
                      _perSetField,
                      _unit == MeasuredIn.reps ? by : by * 5,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      children: [
                        for (var day = 1; day <= 7; day++) ...[
                          if (day > 1) const SizedBox(width: Space.x4),
                          Expanded(child: _dayButton(day)),
                        ],
                      ],
                    ),
                  ),
                  if (_problem != null) ProblemRow(_problem!),
                ],
              ),
              if (exercise != null)
                Section(
                  label: 'This exercise',
                  children: [
                    ListRow(
                      icon: Icons.delete_outline,
                      name: 'Delete exercise',
                      isDestructive: true,
                      onTap: _delete,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// A day of the week, picked or not: a square filled in the accent
  /// when picked, outlined when not, with its short name.
  Widget _dayButton(int day) {
    final palette = Palette.of(context);
    final isPicked = _days.contains(day);
    return Semantics(
      selected: isPicked,
      button: true,
      label: fullWeekdayNames[day - 1],
      excludeSemantics: true,
      child: Material(
        color: isPicked ? palette.accent : Colors.transparent,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: isPicked ? palette.accent : palette.text3),
        ),
        child: InkWell(
          onTap: () => setState(() {
            if (!_days.remove(day)) {
              _days.add(day);
            }
          }),
          child: SizedBox(
            height: Space.row,
            child: Center(
              child: FittedBox(
                child: Text(
                  shortWeekdayNames[day - 1],
                  style: TypeScale.of(context).body.copyWith(
                    color: isPicked ? palette.onAccent : palette.text1,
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

/// A whole number to type, as a row: its [label], then − and + on
/// either side of the number, to step it without the keyboard.
class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.field,
    required this.label,
    required this.onNudge,
  });

  final TextEditingController field;
  final String label;
  final ValueChanged<int> onNudge;

  @override
  Widget build(BuildContext context) {
    final color = Palette.of(context).text2;
    return ListRow(
      name: label,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '$label: fewer',
            color: color,
            onPressed: () => onNudge(-1),
            icon: const Icon(Icons.remove),
          ),
          NumberEntry(
            controller: field,
            width: 56,
            allowsDecimals: false,
            semanticLabel: label,
          ),
          IconButton(
            tooltip: '$label: more',
            color: color,
            onPressed: () => onNudge(1),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
