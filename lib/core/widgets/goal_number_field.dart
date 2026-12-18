// SPDX-License-Identifier: GPL-3.0-or-later

/// A whole-number goal as a row, such as "Steps a day", that saves
/// itself when left.
library;

import 'package:material_ui/material_ui.dart';

import '../ui/entry.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';

/// A row for a whole number, such as a goal of 8,000 steps: its
/// [label], the number typed in at the right (an [EntryField]), and its
/// unit.
///
/// It saves itself: when the field loses focus (or Done is pressed)
/// with a different number typed in, it calls [onCommit] with the
/// number, or with null when it was emptied (or 0 was typed), meaning
/// "no goal". While it has focus, a change to [value] (from a sync,
/// say) does not overwrite what is being typed.
class GoalNumberField extends StatelessWidget {
  /// Creates the row.
  const GoalNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onCommit,
    this.suffix,
    this.hint,
    this.most = 1000000,
  });

  /// What the number is, such as `Steps a day`.
  final String label;

  /// The saved number, or null for none (an empty field).
  final int? value;

  /// Called with the new number, or null for none.
  final ValueChanged<int?> onCommit;

  /// The unit after the number, such as `kcal`.
  final String? suffix;

  /// Shown quietly in the empty field: `--` if not given.
  final String? hint;

  /// The largest number allowed; more is saved as this.
  final int most;

  void _commit(String text) {
    final typed = int.tryParse(text.trim());
    // 0 means no goal, like an empty field.
    final number = typed == null || typed <= 0 ? null : typed.clamp(1, most);
    if (number != value) {
      onCommit(number);
    }
  }

  @override
  Widget build(BuildContext context) {
    final suffix = this.suffix;
    return ListRow(
      name: label,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          EntryField(
            text: value == null ? '' : '$value',
            width: 80,
            placeholder: hint ?? '--',
            semanticLabel: label,
            onCommit: _commit,
          ),
          if (suffix != null) ...[
            const SizedBox(width: Space.x4),
            Text(suffix, style: TypeScale.of(context).small),
          ],
        ],
      ),
    );
  }
}
