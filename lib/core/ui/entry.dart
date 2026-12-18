// SPDX-License-Identifier: GPL-3.0-or-later

/// Values to fill in: [EntryValue], changed by pressing it (a time
/// that opens a picker), and [EntryField], typed into. Both are set
/// alike, the value over a line, so they read as things to fill in.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'section.dart';
import 'tokens.dart';

/// [text] in the value style over a line, at least [width] wide;
/// [isEmpty] shows it quiet (a placeholder such as `--:--`, or last
/// time's value as a suggestion). Pressed, it calls [onTap] over a full
/// tap target.
class EntryValue extends StatelessWidget {
  /// Creates the entry.
  const EntryValue({
    super.key,
    required this.text,
    this.isEmpty = false,
    this.width = 72,
    required this.onTap,
    this.semanticLabel,
  });

  /// What it shows.
  final String text;

  /// Whether nothing is set yet.
  final bool isEmpty;

  /// Its least width, so entries in a column line up.
  final double width;

  /// Called when pressed.
  final VoidCallback? onTap;

  /// What a screen reader says, if more than [text].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: width, minHeight: Space.row),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: isEmpty ? palette.text3 : palette.text2,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  text,
                  textAlign: TextAlign.right,
                  style: type.value.copyWith(
                    color: isEmpty ? palette.text3 : palette.text1,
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

/// A number typed straight into the row, set like [EntryValue] (the
/// value over a line), that saves itself: when it loses the focus with
/// something else typed in, it calls [onCommit] with what was typed.
/// Next or Done on the keyboard moves the focus on, so that saves too.
///
/// While it has the focus, a change to [text] (from a sync, say) does
/// not overwrite what is being typed.
///
/// [hint] is shown quietly while the field is empty: the value last time
/// (a "ghost"). Pressing the field puts the ghost in, selected, so
/// Next or Done on the keyboard accepts it and typing replaces it.
/// Leaving the field any other way puts nothing in: nothing is saved
/// that was not typed or accepted.
class EntryField extends StatefulWidget {
  /// Creates the field.
  const EntryField({
    super.key,
    required this.text,
    required this.onCommit,
    this.hint,
    this.placeholder,
    this.width = 48,
    this.allowsDecimals = false,
    this.isLast = true,
    this.semanticLabel,
    this.autofocus = false,
    this.onLeftEmpty,
    this.onFocusChanged,
  });

  /// The saved value, as shown when the field is not being typed in.
  final String text;

  /// Called with the typed text when it differs from [text].
  final ValueChanged<String> onCommit;

  /// The ghost, shown quietly while the field is empty, if any.
  final String? hint;

  /// Shown quietly while the field is empty, in place of the ghost: the
  /// value's shape in dashes, such as `--.-`, as Sleep shows `--:--`.
  /// It says "a number goes here" without looking like one; pressing
  /// the field still puts the ghost in.
  final String? placeholder;

  /// The field's width at the normal text size; it grows with the text.
  final double width;

  /// Whether a decimal point can be typed (for weights).
  final bool allowsDecimals;

  /// Whether this is the last field of its row: the keyboard then shows
  /// Done instead of Next.
  final bool isLast;

  /// What the field is, for screen readers, such as "Set 2, reps".
  final String? semanticLabel;

  /// Whether the field takes the focus as soon as it appears.
  final bool autofocus;

  /// Called when the field loses the focus still empty and nothing was
  /// saved in it: for a field that should then go away.
  final VoidCallback? onLeftEmpty;

  /// Called with whether the field has the focus, each time that
  /// changes (after any [onCommit]).
  final ValueChanged<bool>? onFocusChanged;

  @override
  State<EntryField> createState() => _EntryFieldState();
}

class _EntryFieldState extends State<EntryField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );
  final FocusNode _focus = FocusNode();

  /// The ghost as put in when the field was pressed, selected, while it
  /// is still untouched; null once it is accepted or typed over (even
  /// with the same digits), or when there is none.
  TextEditingValue? _ghost;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
    _controller.addListener(_onEdit);
  }

  /// Any change to what the field holds after the ghost went in, typed
  /// or by moving the cursor, makes it the user's own.
  void _onEdit() {
    if (_ghost != null && _controller.value != _ghost) {
      _ghost = null;
    }
  }

  @override
  void didUpdateWidget(EntryField old) {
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
      final hint = widget.hint;
      if (_controller.text.isEmpty && hint != null && hint.isNotEmpty) {
        // The ghost, selected: Done accepts it, a digit replaces it.
        final ghost = TextEditingValue(
          text: hint,
          selection: TextSelection(baseOffset: 0, extentOffset: hint.length),
        );
        _ghost = ghost;
        _controller.value = ghost;
      }
      widget.onFocusChanged?.call(true);
      return;
    }
    if (_ghost != null) {
      // Left without accepting: the ghost was only a suggestion.
      _ghost = null;
      _controller.text = widget.text;
    }
    final typed = _controller.text.trim();
    if (typed != widget.text) {
      widget.onCommit(typed);
    } else if (typed.isEmpty) {
      widget.onLeftEmpty?.call();
    }
    widget.onFocusChanged?.call(false);
  }

  /// Next or Done: accepts what is in the field, the ghost included,
  /// and moves the focus on.
  void _onEditingComplete() {
    _ghost = null;
    if (widget.isLast) {
      _focus.unfocus();
    } else {
      FocusScope.of(context).nextFocus();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.removeListener(_onEdit);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final isFilled = widget.text.isNotEmpty;
    UnderlineInputBorder line(Color color, [double width = 1]) =>
        UnderlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: color, width: width),
        );
    return Semantics(
      label: widget.semanticLabel,
      textField: true,
      child: SizedBox(
        // Wider with larger text, but at most half again as wide, so
        // the row's name keeps its room.
        width: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: 1.5)
            .scale(widget.width),
        child: TextField(
          controller: _controller,
          focusNode: _focus,
          autofocus: widget.autofocus,
          keyboardType: TextInputType.numberWithOptions(
            decimal: widget.allowsDecimals,
          ),
          inputFormatters: [
            widget.allowsDecimals
                ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                : FilteringTextInputFormatter.digitsOnly,
          ],
          textAlign: TextAlign.right,
          textInputAction: widget.isLast
              ? TextInputAction.done
              : TextInputAction.next,
          onEditingComplete: _onEditingComplete,
          style: type.value,
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.placeholder ?? widget.hint,
            hintStyle: type.value.copyWith(color: palette.text3),
            filled: false,
            contentPadding: const EdgeInsets.only(top: 17, bottom: 7),
            enabledBorder: line(isFilled ? palette.text2 : palette.text3),
            focusedBorder: line(palette.accent, 2),
            border: line(palette.text3),
          ),
        ),
      ),
    );
  }
}

/// A number typed into a form, set like [EntryField] (the value over a
/// line, right-aligned) but kept by the form until Save: the form holds
/// the [controller] and hears every change through [onChanged], so what
/// depends on the number can follow it as it is typed.
class NumberEntry extends StatelessWidget {
  /// Creates the field.
  const NumberEntry({
    super.key,
    required this.controller,
    this.onChanged,
    this.onSubmitted,
    this.width = 72,
    this.allowsDecimals = true,
    this.autofocus = false,
    this.placeholder,
    this.semanticLabel,
    this.hasProblem = false,
    this.textInputAction = TextInputAction.next,
  });

  /// What is typed.
  final TextEditingController controller;

  /// Called with each change.
  final ValueChanged<String>? onChanged;

  /// Called when Done is pressed on the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// The field's width at the normal text size; it grows with the text.
  final double width;

  /// Whether a decimal point can be typed.
  final bool allowsDecimals;

  /// Whether the field takes the focus as soon as it appears.
  final bool autofocus;

  /// Shown quietly while the field is empty, such as `--`.
  final String? placeholder;

  /// What the field is, for screen readers, such as "Protein, g".
  final String? semanticLabel;

  /// Whether what is typed has a problem: the line is then in the
  /// error color (the problem itself is said in a row under it).
  final bool hasProblem;

  /// The keyboard's action key: Next by default, to go down the form.
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    UnderlineInputBorder line(Color color, [double width = 1]) =>
        UnderlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: color, width: width),
        );
    return Semantics(
      label: semanticLabel,
      textField: true,
      child: SizedBox(
        width: MediaQuery.textScalerOf(
          context,
        ).clamp(maxScaleFactor: 1.5).scale(width),
        child: TextField(
          controller: controller,
          autofocus: autofocus,
          keyboardType: TextInputType.numberWithOptions(
            decimal: allowsDecimals,
          ),
          inputFormatters: [
            allowsDecimals
                ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
                : FilteringTextInputFormatter.digitsOnly,
          ],
          textAlign: TextAlign.right,
          textInputAction: textInputAction,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: type.value,
          decoration: InputDecoration(
            isDense: true,
            hintText: placeholder,
            hintStyle: type.value.copyWith(color: palette.text3),
            filled: false,
            contentPadding: const EdgeInsets.only(top: 17, bottom: 7),
            enabledBorder: line(hasProblem ? palette.error : palette.text2),
            focusedBorder: line(hasProblem ? palette.error : palette.accent, 2),
            border: line(palette.text3),
          ),
        ),
      ),
    );
  }
}

/// Words typed into a form, such as a food's name: the row's [name] at
/// the left and the field filling the rest, over a line. With
/// [maxLines] above 1 the field goes under the name, for longer text
/// such as ingredients.
class TextEntryRow extends StatelessWidget {
  /// Creates the row.
  const TextEntryRow({
    super.key,
    required this.name,
    required this.controller,
    this.hint,
    this.onChanged,
    this.maxLines = 1,
    this.autofocus = false,
    this.problem,
  });

  /// What is typed here, such as `Name`.
  final String name;

  /// What is typed.
  final TextEditingController controller;

  /// Shown quietly while the field is empty, such as `2 slices`.
  final String? hint;

  /// Called with each change.
  final ValueChanged<String>? onChanged;

  /// The most lines shown before it scrolls; above 1, it wraps.
  final int maxLines;

  /// Whether the field takes the focus as soon as it appears.
  final bool autofocus;

  /// What is wrong with what is typed, said under the field, if
  /// anything.
  final String? problem;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final problem = this.problem;
    UnderlineInputBorder line(Color color, [double width = 1]) =>
        UnderlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: color, width: width),
        );
    final field = TextField(
      controller: controller,
      autofocus: autofocus,
      maxLines: maxLines,
      minLines: 1,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: maxLines > 1
          ? TextInputAction.newline
          : TextInputAction.next,
      onChanged: onChanged,
      style: type.body,
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintMaxLines: maxLines,
        // text2, not text3: an example in words must stay readable.
        hintStyle: type.body.copyWith(color: palette.text2),
        filled: false,
        // At least a finger tall: 14 + a line + 14.
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: line(problem != null ? palette.error : palette.text3),
        focusedBorder: line(problem != null ? palette.error : palette.accent, 2),
        border: line(palette.text3),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.x16,
        0,
        Space.x16,
        Space.x4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (maxLines > 1) ...[
            Padding(
              padding: const EdgeInsets.only(top: Space.x8),
              child: Text(name, style: type.body),
            ),
            field,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(name, style: type.body),
                ),
                const SizedBox(width: Space.x16),
                Expanded(child: field),
              ],
            ),
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.x4),
              child: Text(
                problem,
                style: type.small.copyWith(color: palette.error),
              ),
            ),
        ],
      ),
    );
  }
}

/// A number to type in a form, as a row: its [name] (and a quieter
/// [detail] under it), the value at the right, and its [unit] in a
/// column of its own, so the values line up down the form. A [problem]
/// with what is typed is said in a row under it.
class NumberEntryRow extends StatelessWidget {
  /// Creates the row.
  const NumberEntryRow({
    super.key,
    required this.name,
    this.detail,
    required this.controller,
    required this.unit,
    this.placeholder = '--',
    this.problem,
    this.onChanged,
    this.allowsDecimals = true,
    this.textInputAction = TextInputAction.next,
  });

  /// What the number is, such as `Protein`.
  final String name;

  /// A quieter line under the name, if any, such as `at least`.
  final String? detail;

  /// What is typed.
  final TextEditingController controller;

  /// The number's unit, such as `g`.
  final String unit;

  /// Shown quietly while the field is empty: `--`, or a suggestion.
  final String placeholder;

  /// What is wrong with what is typed, if anything.
  final String? problem;

  /// Called with each change.
  final ValueChanged<String>? onChanged;

  /// Whether a decimal point can be typed.
  final bool allowsDecimals;

  /// The keyboard's action key.
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final problem = this.problem;
    final row = ListRow(
      name: name,
      detail: detail,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          NumberEntry(
            controller: controller,
            width: 80,
            placeholder: placeholder,
            hasProblem: problem != null,
            allowsDecimals: allowsDecimals,
            textInputAction: textInputAction,
            onChanged: onChanged,
            semanticLabel: '$name, $unit',
          ),
          const SizedBox(width: Space.x4),
          SizedBox(
            width: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.5).scale(32),
            child: Text(unit, style: type.small),
          ),
        ],
      ),
    );
    if (problem == null) {
      return row;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [row, ProblemRow(problem)],
    );
  }
}
