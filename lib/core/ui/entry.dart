// SPDX-License-Identifier: GPL-3.0-or-later

/// Values to fill in: [EntryValue], changed by pressing it (a time
/// that opens a picker), and [EntryField], typed into. Both are set
/// alike, the value over a line, so they read as things to fill in.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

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
///
/// While nothing is saved in it, the field is a lightly filled box, so
/// a missing value always looks like a place to type, never like a
/// value.
class EntryField extends StatefulWidget {
  /// Creates the field.
  const EntryField({
    super.key,
    required this.text,
    required this.onCommit,
    this.hint,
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
        child: Stack(
          children: [
            // Empty, the field is a box to type in, faintly in the
            // accent (what can be acted on), so it never reads as a
            // value or as nothing to do; filled, only its line. The box
            // is lower than the field, which stays a full finger tall.
            if (!isFilled)
              Positioned.fill(
                top: _boxTop,
                child: ColoredBox(
                  color: palette.accent.withValues(alpha: 0.12),
                ),
              ),
            _field(type, palette, isFilled, line),
          ],
        ),
      ),
    );
  }

  /// The field itself, over its box.
  Widget _field(
    TypeScale type,
    Palette palette,
    bool isFilled,
    UnderlineInputBorder Function(Color color, [double width]) line,
  ) {
    return TextField(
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
        hintText: widget.hint,
        hintStyle: type.value.copyWith(color: palette.text3),
        filled: false,
        contentPadding: const EdgeInsets.fromLTRB(4, 17, 4, 7),
        enabledBorder: line(isFilled ? palette.text2 : palette.text3),
        focusedBorder: line(palette.accent, 2),
        border: line(palette.text3),
      ),
    );
  }
}

/// How far below the field's top its box starts: the box is the lower
/// three quarters, around the number, not the whole finger-tall field.
const double _boxTop = 12;
