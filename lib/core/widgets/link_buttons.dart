// SPDX-License-Identifier: GPL-3.0-or-later

/// Web links from text the user wrote, each a small button that opens
/// it in the browser (see `links.dart`).
library;

import 'package:material_ui/material_ui.dart';

import '../links.dart';

/// [links] side by side, wrapping onto more lines as needed: each a
/// small button with the link in short (`youtube.com/watch?v=abc`),
/// opening it in the browser at a press. Nothing when there are none.
class LinkButtons extends StatelessWidget {
  /// Creates the buttons.
  const LinkButtons({super.key, required this.links});

  /// The links, in order.
  final List<String> links;

  Future<void> _open(BuildContext context, String link) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await openLink(link)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not open the link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final link in links)
          // At most most of the row, so a long link is cut short rather
          // than pushing past the edge.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.7,
            ),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => _open(context, link),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(
                describeLink(link),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    );
  }
}
