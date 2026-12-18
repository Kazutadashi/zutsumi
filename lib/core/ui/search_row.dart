// SPDX-License-Identifier: GPL-3.0-or-later

/// A search line at the top of a list.
library;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A row to search a list in: a magnifier and the words typed, with no
/// box around it (the row's hairline is under it). It is a whole row
/// tall, so it can be pressed anywhere.
class SearchRow extends StatelessWidget {
  /// Creates the row, calling [onChanged] with each change.
  const SearchRow({super.key, required this.onChanged, this.hint = 'Search'});

  /// Called with what is typed, as it changes.
  final ValueChanged<String> onChanged;

  /// Shown quietly while nothing is typed.
  final String hint;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.row),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.x16),
        child: Row(
          children: [
            Icon(Icons.search, size: 20, color: palette.text2),
            const SizedBox(width: Space.x12),
            Expanded(
              child: TextField(
                style: type.body,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  hintText: hint,
                  hintStyle: type.body.copyWith(color: palette.text3),
                ),
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
