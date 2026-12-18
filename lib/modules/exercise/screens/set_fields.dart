// SPDX-License-Identifier: GPL-3.0-or-later

/// Logging sets by typing them: one small number field per set.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/units.dart';
import '../../../core/undo_message.dart';
import '../exercise.dart';
import '../exercise_actions.dart';
import '../exercise_set.dart';

/// The sets of one exercise on one day, as a row of number fields: one
/// per saved set, then empty ones for the sets still to do, then a +
/// that adds another empty one.
///
/// Typing a number into an empty field logs a set of exactly that. A
/// saved set can be retyped to change it, or emptied to delete it (with
/// Undo), or deleted with the bin that takes the place of + while it is
/// being edited. A field added with + takes the focus at once and goes
/// away if it is left empty.
///
/// Each empty field shows a ghost: the same set last time ([lastTime]),
/// else the goal's reps or seconds ([hint]). Pressing the field and
/// then Done on the keyboard accepts it; nothing is logged that was not
/// typed or accepted (see [EntryField]).
///
/// For an exercise done with weight, each set is its reps (or seconds)
/// over its weight, typed in kilograms or pounds as the units setting
/// says. A weight typed into an empty set is kept until its reps are
/// typed, and saved with them; the weight last used is shown faintly.
class SetFields extends StatefulWidget {
  /// Creates the row.
  const SetFields({
    super.key,
    required this.appState,
    required this.exercise,
    required this.date,
    required this.sets,
    required this.slots,
    required this.hint,
    this.lastTime = const [],
    this.weightHint,
  });

  /// The app-wide state, to save through.
  final AppState appState;

  /// The exercise.
  final Exercise exercise;

  /// The day the sets count for, `YYYY-MM-DD`.
  final String date;

  /// The day's saved sets, in the order logged.
  final List<ExerciseSet> sets;

  /// How many fields to show before any + is pressed: the goal's sets on
  /// a planned day, else 1. Saved sets fill them first.
  final int slots;

  /// The goal's reps (or seconds), the ghost of an empty field that
  /// has none from [lastTime].
  final int? hint;

  /// The sets last time, in order: each one the ghost of the field in
  /// its place.
  final List<ExerciseSet> lastTime;

  /// The weight last used, in kilograms, shown faintly in empty weight
  /// fields.
  final double? weightHint;

  @override
  State<SetFields> createState() => _SetFieldsState();
}

class _SetFieldsState extends State<SetFields> {
  /// Empty fields added with +. Each goes away again if it is left
  /// empty, so a + pressed by mistake leaves nothing behind.
  int _extra = 0;

  /// Whether the field just added with + should take the focus.
  bool _focusNewField = false;

  /// The position of the field being typed in, or null.
  int? _focused;

  /// The position of a field being deleted with the bin: what it holds
  /// is thrown away rather than saved when it loses the focus.
  int? _discarding;

  /// Weights typed into empty sets, by position, in kilograms: saved
  /// with the set once its reps are typed.
  final Map<int, double> _pendingWeights = {};

  int get _emptyCount {
    final planned = widget.slots - widget.sets.length;
    return (planned > 0 ? planned : 0) + _extra;
  }

  ExerciseActions get _actions => ExerciseActions(widget.appState);

  String get _unit =>
      widget.exercise.measuredIn == MeasuredIn.reps ? 'reps' : 'seconds';

  /// Deletes the set (or the empty field added with +) whose field has
  /// the focus: the bin shown in place of + while a field is edited.
  Future<void> _deleteFocused() async {
    final index = _focused;
    if (index == null) {
      return;
    }
    setState(() {
      _discarding = index;
      _focused = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    if (index >= widget.sets.length) {
      _removeExtra();
      return;
    }
    final set = widget.sets[index];
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await saveOrShowError(
      context,
      () => _actions.deleteSet(set.id),
    );
    if (deleted) {
      showUndoMessage(
        messenger,
        message: 'Set deleted.',
        onUndo: () => _actions.restoreSet(set.id),
      );
    }
  }

  /// Whether the field being typed in can be deleted with the bin: a
  /// saved set, or an empty field added with + (not a planned one).
  bool _isDeletable(int total) {
    final focused = _focused;
    return focused != null &&
        (focused < widget.sets.length || focused >= total - _extra);
  }

  /// Takes away a field added with + that was left empty.
  void _removeExtra() {
    if (mounted && _extra > 0) {
      setState(() {
        _extra--;
        _focusNewField = false;
      });
    }
  }

  /// Saves what was typed into the saved set [set].
  Future<void> _commitSaved(ExerciseSet set, String text) async {
    if (!mounted) {
      return;
    }
    if (text.isEmpty) {
      final messenger = ScaffoldMessenger.of(context);
      final deleted = await saveOrShowError(
        context,
        () => _actions.deleteSet(set.id),
      );
      if (deleted) {
        showUndoMessage(
          messenger,
          message: 'Set deleted.',
          onUndo: () => _actions.restoreSet(set.id),
        );
      }
      return;
    }
    final value = int.tryParse(text);
    if (value != null && value != set.value) {
      await saveOrShowError(context, () => _actions.setValue(set, value));
    }
  }

  /// [kilograms] as typed and shown: in the unit of the units setting.
  static String _showWeight(double kilograms) =>
      formatAmount(weightInShownUnit(kilograms));

  /// Reads a weight typed in the unit shown, in kilograms; null for an
  /// empty or unreadable field.
  static double? _readWeight(String text) {
    final shown = parseAmount(text);
    return shown == null ? null : kilogramsFromShown(shown);
  }

  /// Saves the weight typed for the set at [index]: changes a saved
  /// set's, or keeps it for an empty one until its reps are typed.
  Future<void> _commitWeight(int index, String text) async {
    if (!mounted) {
      return;
    }
    final weight = _readWeight(text);
    if (index >= widget.sets.length) {
      setState(() {
        if (weight == null) {
          _pendingWeights.remove(index);
        } else {
          _pendingWeights[index] = weight;
        }
      });
      return;
    }
    final set = widget.sets[index];
    if (text.isNotEmpty && weight == null) {
      return;
    }
    if (weight != set.weightKg) {
      await saveOrShowError(context, () => _actions.setWeight(set, weight));
    }
  }

  /// Logs what was typed into the empty field at [index] as a new set,
  /// with the weight typed for it, if any.
  Future<void> _commitNew(int index, String text) async {
    final value = int.tryParse(text);
    if (value == null || !mounted) {
      return;
    }
    final weight = _pendingWeights.remove(index);
    // A field added with + is used up by this set.
    if (widget.sets.length >= widget.slots && _extra > 0) {
      setState(() {
        _extra--;
        _focusNewField = false;
      });
    }
    final nextNumber = widget.sets.fold(
      1,
      (next, set) => set.setNumber >= next ? set.setNumber + 1 : next,
    );
    await saveOrShowError(
      context,
      () => _actions.recordSet(
        date: widget.date,
        exercise: widget.exercise,
        setNumber: nextNumber,
        value: value,
        weightKg: weight,
      ),
    );
  }

  /// A field of the set at [index], added with +, was left empty: the
  /// set goes away, unless the focus went on to its other field (its
  /// weight, or its reps) or it has a weight kept for it. Looked at
  /// once the focus has settled.
  void _leftEmpty(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _discarding == index ||
          _focused == index ||
          _pendingWeights.containsKey(index)) {
        return;
      }
      _removeExtra();
    });
  }

  /// Keeps track of which set's field has the focus, for the bin.
  void _focusChanged(int index, bool hasFocus) {
    if (!mounted) {
      return;
    }
    setState(() {
      if (hasFocus) {
        _focused = index;
      } else {
        if (_focused == index) {
          _focused = null;
        }
        if (_discarding == index) {
          _discarding = null;
        }
      }
    });
  }

  /// The ghost of the empty field at [index]: the same set last time,
  /// else the goal's value.
  String? _ghost(int index) {
    final lastTime = widget.lastTime;
    if (index < lastTime.length) {
      return '${lastTime[index].value}';
    }
    return widget.hint?.toString();
  }

  /// The set at [index]: its [reps] field, and for an exercise done with
  /// weight, its weight field under it.
  Widget _set(int index, Widget reps) {
    if (!widget.exercise.withWeight) {
      return reps;
    }
    final sets = widget.sets;
    final isSaved = index < sets.length;
    final saved = isSaved ? sets[index].weightKg : null;
    final pending = _pendingWeights[index];
    final weightHint = widget.weightHint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        reps,
        EntryField(
          key: ValueKey('weight-$index'),
          width: _weightWidth,
          text: isSaved
              ? (saved == null ? '' : _showWeight(saved))
              : (pending == null ? '' : _showWeight(pending)),
          // The weight last used, as a ghost (the unit is at the left).
          hint: weightHint == null ? null : _showWeight(weightHint),
          allowsDecimals: true,
          isLast: index == sets.length + _emptyCount - 1,
          semanticLabel: 'Set ${index + 1}, weight in $weightUnit',
          onLeftEmpty: !isSaved && index >= sets.length + _emptyCount - _extra
              ? () => _leftEmpty(index)
              : null,
          onCommit: (text) {
            if (_discarding != index) {
              _commitWeight(index, text);
            }
          },
          onFocusChanged: (hasFocus) => _focusChanged(index, hasFocus),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sets = widget.sets;
    final total = sets.length + _emptyCount;
    final weighted = widget.exercise.withWeight;
    final palette = Palette.of(context);
    // Its icon level with the digits, which sit low in their fields.
    final button = Container(
      width: Space.row,
      height: Space.row,
      margin: const EdgeInsets.only(top: 10),
      child: _isDeletable(total)
          // While a set is being edited, a bin to delete it. Part of the
          // field's tap region, so pressing it does not first take the
          // focus away from the field.
          ? TextFieldTapRegion(
              child: IconButton(
                tooltip: 'Delete set ${_focused! + 1}',
                color: palette.error,
                onPressed: _deleteFocused,
                icon: const Icon(Icons.delete_outline),
              ),
            )
          : IconButton(
              tooltip: 'Another set of ${widget.exercise.name}',
              color: palette.text2,
              onPressed: () => setState(() {
                _extra++;
                _focusNewField = true;
              }),
              icon: const Icon(Icons.add),
            ),
    );
    final fields = Wrap(
      alignment: WrapAlignment.end,
      spacing: Space.x8,
      runSpacing: Space.x4,
      children: [
        for (var index = 0; index < total; index++)
          _set(
            index,
            EntryField(
              // By position, so the focus stays put when a set is saved
              // and its field turns from empty to filled.
              key: ValueKey('slot-$index'),
              width: weighted ? _weightWidth : _setWidth,
              text: index < sets.length ? '${sets[index].value}' : '',
              hint: index < sets.length ? null : _ghost(index),
              isLast: index == total - 1 && !weighted,
              autofocus: _focusNewField && index == total - 1,
              onLeftEmpty: index >= total - _extra
                  ? () => _leftEmpty(index)
                  : null,
              semanticLabel: 'Set ${index + 1}, $_unit',
              onCommit: (text) {
                if (_discarding == index) {
                  return;
                }
                if (index < sets.length) {
                  _commitSaved(sets[index], text);
                } else {
                  _commitNew(index, text);
                }
              },
              onFocusChanged: (hasFocus) => _focusChanged(index, hasFocus),
            ),
          ),
        button,
      ],
    );
    if (!weighted) {
      return fields;
    }
    // With weight, what each line of fields is, at the left: the reps
    // (or seconds) above, the weight under them.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _UnitColumn(unit: _unit),
        const SizedBox(width: Space.x8),
        Expanded(child: fields),
      ],
    );
  }
}

/// The units of a weighted exercise's two lines of fields, at their
/// left: its reps (or seconds) and the weight unit.
class _UnitColumn extends StatelessWidget {
  const _UnitColumn({required this.unit});

  /// What the sets are counted in: reps or seconds.
  final String unit;

  @override
  Widget build(BuildContext context) {
    final style = TypeScale.of(context).small;
    Widget line(String text) => SizedBox(
      height: _lineHeight(context),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: style),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [line(unit), line(weightUnit)],
    );
  }
}

/// The height of one line of fields at the current text size: the
/// value's line, which grows with the text, and the field's fixed
/// padding and line (48 in all at the normal size; see [EntryField]).
double _lineHeight(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(24) + 24;

/// The width of a set's field: room for three digits, and the least a
/// tap target may be.
const double _setWidth = 48;

/// The width of a set done with weight: room for a weight such as
/// `102.5`.
const double _weightWidth = 60;
