// SPDX-License-Identifier: GPL-3.0-or-later

/// A field for one value of the day, such as the steps or the weight,
/// that saves itself when the typing is done: the one way a logged
/// value is saved on a module's tab.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'section_card.dart';

/// A labeled field showing a saved value, which saves itself.
///
/// When the field loses focus, or Done is pressed, with something new
/// typed in, [onSave] is called with the text. It returns null once
/// saved, or a short problem to show under the field. A field emptied
/// goes back to the saved value: emptying does not delete anything.
///
/// A check at the end of the field shows the value is saved; there is
/// no Save button to press. Saving on a deliberate end of typing (not
/// on every key) keeps half-typed numbers out of the data.
class SaveOnLeaveField extends StatefulWidget {
  /// Creates the field.
  const SaveOnLeaveField({
    super.key,
    required this.label,
    required this.savedText,
    required this.onSave,
    this.suffixText,
    this.helperText,
    this.allowsDecimals = false,
    this.isCompact = false,
  });

  /// Whether the field is the value of a [MetricCard]: no label of its
  /// own (the card's title says what it is), the number right-aligned
  /// and semibold.
  final bool isCompact;

  /// What the value is, such as `Steps`.
  final String label;

  /// The saved value as text, or empty for none yet.
  final String savedText;

  /// Saves the typed text; returns null when saved, else a problem.
  final Future<String?> Function(String text) onSave;

  /// The unit after the value, such as `kg`.
  final String? suffixText;

  /// A short fact under the field, such as the last weighing.
  final String? helperText;

  /// Whether a decimal point can be typed.
  final bool allowsDecimals;

  @override
  State<SaveOnLeaveField> createState() => _SaveOnLeaveFieldState();
}

class _SaveOnLeaveFieldState extends State<SaveOnLeaveField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.savedText,
  );
  final FocusNode _focus = FocusNode();
  String? _problem;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(SaveOnLeaveField old) {
    super.didUpdateWidget(old);
    // Another day, or the value changed elsewhere: show the saved one,
    // unless it is being typed in.
    if (!_focus.hasFocus && old.savedText != widget.savedText) {
      _controller.text = widget.savedText;
      _problem = null;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focus.hasFocus) {
      _save();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _save() async {
    final typed = _controller.text.trim();
    if (typed.isEmpty) {
      _controller.text = widget.savedText;
      setState(() => _problem = null);
      return;
    }
    if (typed == widget.savedText) {
      return;
    }
    final problem = await widget.onSave(typed);
    if (!mounted) {
      return;
    }
    if (problem == null) {
      HapticFeedback.selectionClick();
    }
    setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isSaved =
        !_focus.hasFocus &&
        widget.savedText.isNotEmpty &&
        _controller.text.trim() == widget.savedText;
    // A compact field with nothing in it, not being typed in: it says
    // "Add" and a plus in the accent, inside an accent border, so it is
    // plain where the day's value goes in; and no unit, which alone
    // after a placeholder ("– kg") reads as a broken value.
    final isEmptyAtRest =
        widget.isCompact && !_focus.hasFocus && _controller.text.isEmpty;
    final accentBorder = OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: colors.primary, width: 1.5),
    );
    return TextField(
      controller: _controller,
      focusNode: _focus,
      keyboardType: TextInputType.numberWithOptions(
        decimal: widget.allowsDecimals,
      ),
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _focus.unfocus(),
      onTapOutside: (_) => _focus.unfocus(),
      textAlign: widget.isCompact ? TextAlign.end : TextAlign.start,
      style: widget.isCompact ? Theme.of(context).textTheme.titleMedium : null,
      decoration: InputDecoration(
        labelText: widget.isCompact ? null : widget.label,
        hintText: isEmptyAtRest ? 'Add' : null,
        hintStyle: isEmptyAtRest
            ? Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: colors.primary)
            : null,
        enabledBorder: isEmptyAtRest ? accentBorder : null,
        suffixText: isEmptyAtRest ? null : widget.suffixText,
        helperText: _problem == null ? widget.helperText : null,
        errorText: _problem,
        // A card's white, so the field stands on the gray page.
        filled: true,
        fillColor: colors.surfaceContainer,
        suffixIcon: isSaved
            ? Semantics(
                label: 'Saved',
                child: Icon(Icons.check, color: colors.primary, size: 20),
              )
            : isEmptyAtRest
            ? Icon(Icons.add, color: colors.primary, size: 20)
            : null,
      ),
    );
  }
}

/// One measure of the day as a single, easy-to-spot row on a card washed
/// with the accent: its icon on a solid accent square, its name and a line of context (such as the goal, or
/// the last value), and at the right the value itself in a compact
/// [SaveOnLeaveField]. Used for the steps and the weight.
class MetricCard extends StatelessWidget {
  /// Creates the card.
  const MetricCard({
    super.key,
    required this.icon,
    required this.title,
    required this.field,
    this.subtitle,
  });

  /// The measure's icon.
  final IconData icon;

  /// Its name, such as `Steps`.
  final String title;

  /// A line of context under the name, such as `Goal 8,000`.
  final String? subtitle;

  /// The value: a [SaveOnLeaveField] with `isCompact`.
  final Widget field;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final subtitle = this.subtitle;
    final card = Theme.of(context).cardTheme.color ?? colors.surfaceContainer;
    return Card(
      margin: const EdgeInsets.only(top: Spacing.medium),
      // Washed with the accent, so the day's one number to type in
      // stands apart from the plain cards around it.
      color: Color.alphaBlend(colors.primary.withValues(alpha: 0.14), card),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Spacing.medium,
          Spacing.small,
          Spacing.small,
          Spacing.small,
        ),
        child: Row(
          children: [
            // The icon on a solid accent square, as on Home's tiles.
            Container(
              width: 36,
              height: 36,
              color: colors.primary,
              alignment: Alignment.center,
              child: Icon(icon, size: 22, color: colors.onPrimary),
            ),
            const SizedBox(width: Spacing.medium),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleMedium),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: Spacing.small),
            SizedBox(width: 150, child: field),
          ],
        ),
      ),
    );
  }
}
