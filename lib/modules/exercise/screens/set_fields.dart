// SPDX-License-Identifier: GPL-3.0-or-later

/// Logging sets by typing them: one small number field per set.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/number_input.dart';
import '../../../core/units.dart';
import '../../../core/widgets/section_card.dart' show Spacing;
import '../../../core/theme.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../exercise.dart';
import '../exercise_actions.dart';
import '../exercise_set.dart';

/// A number field that saves itself: it shows [text], and when it loses
/// focus with something else typed in, calls [onCommit] with what was
/// typed. Pressing Next or Done on the keyboard moves the focus on, so
/// that saves too.
///
/// While it has focus, a change to [text] (from a sync, say) does not
/// overwrite what is being typed.
class CommitField extends StatefulWidget {
  /// Creates the field.
  const CommitField({
    super.key,
    required this.text,
    required this.onCommit,
    this.hint,
    this.isFilled = false,
    this.allowsDecimals = false,
    this.isLast = true,
    this.semanticLabel,
    this.isEnabled = true,
    this.autofocus = false,
    this.onLeftEmpty,
    this.onFocusChanged,
  });

  /// The saved value, as shown when the field is not being edited.
  final String text;

  /// Called with the typed text when it differs from [text].
  final ValueChanged<String> onCommit;

  /// Faint text shown while the field is empty, such as the goal.
  final String? hint;

  /// Whether the field shows a saved value (tinted) rather than an empty
  /// one (outlined).
  final bool isFilled;

  /// Whether a decimal point can be typed (for weights).
  final bool allowsDecimals;

  /// Whether this is the last field of its row: the keyboard then shows
  /// Done instead of Next.
  final bool isLast;

  /// What the field is, for screen readers, such as "Set 2, reps".
  final String? semanticLabel;

  /// Whether the field can be typed in.
  final bool isEnabled;

  /// Whether the field takes the focus as soon as it appears.
  final bool autofocus;

  /// Called when the field loses focus still empty and nothing was
  /// saved in it: for a field that should then go away.
  final VoidCallback? onLeftEmpty;

  /// Called with whether the field has the focus, each time that
  /// changes (after any [onCommit]).
  final ValueChanged<bool>? onFocusChanged;

  @override
  State<CommitField> createState() => _CommitFieldState();
}

class _CommitFieldState extends State<CommitField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(CommitField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _controller.text != widget.text) {
      _controller.text = widget.text;
    }
  }

  void _onFocusChange() {
    if (!mounted) {
      return;
    }
    if (_focus.hasFocus) {
      widget.onFocusChanged?.call(true);
      return;
    }
    final typed = _controller.text.trim();
    if (typed != widget.text) {
      widget.onCommit(typed);
    } else if (typed.isEmpty) {
      widget.onLeftEmpty?.call();
    }
    widget.onFocusChanged?.call(false);
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final filled = widget.isFilled;
    return Semantics(
      label: widget.semanticLabel,
      textField: true,
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        autofocus: widget.autofocus,
        enabled: widget.isEnabled,
        keyboardType: TextInputType.numberWithOptions(
          decimal: widget.allowsDecimals,
        ),
        inputFormatters: [
          widget.allowsDecimals
              ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
              : FilteringTextInputFormatter.digitsOnly,
        ],
        textAlign: TextAlign.center,
        textInputAction: widget.isLast
            ? TextInputAction.done
            : TextInputAction.next,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: filled ? FontWeight.w600 : null,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        decoration: InputDecoration(
          hintText: widget.hint,
          // Faint, so a goal shown in an empty field never looks like a
          // logged set.
          hintStyle: TextStyle(
            color: colors.onSurfaceVariant.withValues(alpha: 0.45),
            fontWeight: FontWeight.w400,
          ),
          // Every set is a field (an outline means "can be typed in"):
          // a saved one has a firm outline and bold digits, an empty one
          // a faint outline and at most a faint goal.
          filled: true,
          fillColor: colors.surfaceContainer,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
            borderSide: BorderSide(
              color: filled ? colors.outline : colors.outlineVariant,
            ),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
        ),
      ),
    );
  }
}

/// The sets of one exercise on one day, as a row of number fields: one
/// per saved set, then empty ones for the sets still to do, then a +
/// that adds another empty one.
///
/// Typing a number into an empty field logs a set of exactly that. A
/// saved set can be retyped to change it, or emptied to delete it (with
/// Undo), or deleted with the bin that takes the place of + while it is
/// being edited. A field added with + takes the focus at once and goes
/// away if it is left empty. Nothing is logged that was not typed: [hint] (the goal's reps
/// or seconds) is only shown faintly in the empty fields.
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

  /// The goal's reps (or seconds), shown faintly in empty fields.
  final int? hint;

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

  /// The set at [index]: its [reps] field, and for an exercise done with
  /// weight, its weight field under it.
  Widget _set(int index, Widget reps) {
    if (!widget.exercise.withWeight) {
      return SizedBox(width: _boxWidth, child: reps);
    }
    final sets = widget.sets;
    final isSaved = index < sets.length;
    final saved = isSaved ? sets[index].weightKg : null;
    final pending = _pendingWeights[index];
    final weightHint = widget.weightHint;
    return SizedBox(
      width: _weightedBoxWidth,
      child: Column(
        children: [
          reps,
          const SizedBox(height: 4),
          CommitField(
            key: ValueKey('weight-$index'),
            text: isSaved
                ? (saved == null ? '' : _showWeight(saved))
                : (pending == null ? '' : _showWeight(pending)),
            // The weight last used, faintly (the unit is at the left).
            hint: weightHint == null ? null : _showWeight(weightHint),
            isFilled: isSaved ? saved != null : pending != null,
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sets = widget.sets;
    final total = sets.length + _emptyCount;
    final weighted = widget.exercise.withWeight;
    final setRow = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var index = 0; index < total; index++)
          _set(
            index,
            CommitField(
              // By position, so the focus stays put when a set is saved
              // and its field turns from empty to filled.
              key: ValueKey('slot-$index'),
              text: index < sets.length ? '${sets[index].value}' : '',
              hint: index < sets.length ? null : widget.hint?.toString(),
              isFilled: index < sets.length,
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
        SizedBox(
          width: _boxHeight,
          height: _boxHeight,
          child: _isDeletable(total)
              // While a set is being edited, a bin to delete it. Part of
              // the field's tap region, so pressing it does not first
              // take the focus away from the field.
              ? TextFieldTapRegion(
                  child: IconButton.outlined(
                    style: _squareButton,
                    tooltip: 'Delete set ${_focused! + 1}',
                    color: Theme.of(context).colorScheme.error,
                    onPressed: _deleteFocused,
                    icon: const Icon(Icons.delete_outline),
                  ),
                )
              : IconButton.outlined(
                  style: _squareButton,
                  tooltip: 'Another set of ${widget.exercise.name}',
                  onPressed: () => setState(() {
                    _extra++;
                    _focusNewField = true;
                  }),
                  icon: const Icon(Icons.add),
                ),
        ),
      ],
    );
    if (!weighted) {
      return setRow;
    }
    // With weight, what each row of fields is, at the left: the reps (or
    // seconds) above, the weight under them, so a set reads at a glance.
    final label = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    Widget rowLabel(String text) => SizedBox(
      height: _boxHeight,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(text, style: label),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            rowLabel(_unit),
            const SizedBox(height: 4),
            rowLabel(weightUnit),
          ],
        ),
        const SizedBox(width: Spacing.small),
        Expanded(child: setRow),
      ],
    );
  }
}

/// The + and bin beside the sets: square like the set fields beside
/// them, not round.
final ButtonStyle _squareButton = IconButton.styleFrom(
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(controlRadius),
  ),
);

/// The width of a set's field: room for three digits, compact.
const double _boxWidth = 56;

/// The width of a set done with weight: room for a weight such as
/// `102.5`.
const double _weightedBoxWidth = 68;

/// The height of a set's field, and the size of the + beside it: the
/// smallest a tap target may be.
const double _boxHeight = 48;
