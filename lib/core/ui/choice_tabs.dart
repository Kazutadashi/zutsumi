// SPDX-License-Identifier: GPL-3.0-or-later

/// One choice among a few, as words in a line: the chosen word bright
/// and underlined in the accent, the others quiet. Used for settings
/// such as Day or Night, and for a chart's range.
library;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The words to choose from, in a line. Pressing one calls [onChanged]
/// with its value. Each word is at least [Space.row] square to press;
/// words that do not fit in a line wrap to the next.
class ChoiceTabs<T> extends StatelessWidget {
  /// Creates the tabs.
  const ChoiceTabs({
    super.key,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  /// Each choice's value and the word shown for it.
  final List<(T, String)> choices;

  /// The value chosen now.
  final T selected;

  /// Called with a newly chosen value.
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    // Words that do not fit on one line go on to the next, rather than
    // shrinking below a finger's size.
    return Wrap(
      children: [
        for (final (value, word) in choices)
          Semantics(
            button: true,
            selected: value == selected,
            child: InkWell(
              onTap: () => onChanged(value),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: Space.row,
                  minHeight: Space.row,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.x8),
                  child: Center(
                    widthFactor: 1,
                    child: DecoratedBox(
                      // The same 2 px accent line that marks the open
                      // tab at the bottom of the screen.
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(
                            color: value == selected
                                ? palette.accent
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: Space.x4),
                        child: Text(
                          word,
                          style: type.body.copyWith(
                            color: value == selected
                                ? palette.text1
                                : palette.text2,
                            fontWeight: value == selected
                                ? FontWeight.w500
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A row with a [name] at the left and its [ChoiceTabs] at the right;
/// when they do not fit side by side (narrow screen, large text), the
/// tabs move under the name instead of shrinking.
class ChoiceRow<T> extends StatelessWidget {
  /// Creates the row.
  const ChoiceRow({
    super.key,
    required this.name,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  /// What is chosen, such as `Background`.
  final String name;

  /// Each choice's value and word.
  final List<(T, String)> choices;

  /// The value chosen now.
  final T selected;

  /// Called with a newly chosen value.
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.row),
      child: Padding(
        // The tabs' own padding lines their words up with the edge.
        padding: const EdgeInsets.only(left: Space.x16, right: Space.x8),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: Space.x8),
              child: Text(name, style: type.body),
            ),
            ChoiceTabs<T>(
              choices: choices,
              selected: selected,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
