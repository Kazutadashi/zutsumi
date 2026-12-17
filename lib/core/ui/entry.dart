// SPDX-License-Identifier: GPL-3.0-or-later

/// A value that is changed by pressing it, such as a time that opens a
/// picker: set like a field (the value over a line), so it reads as
/// something to fill in, the same as a typed field.
library;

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
