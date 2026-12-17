// SPDX-License-Identifier: GPL-3.0-or-later

/// Web links from text the user wrote, each a small button that opens
/// it in the browser (see `links.dart`).
library;

import 'package:material_ui/material_ui.dart';

import '../links.dart';

/// [links] side by side, left to right, wrapping onto more lines as
/// needed: each a small button with the link's name ("Back stretches",
/// or the address in short when it has none), opening it in the browser
/// at a press. Nothing when there are none.
class LinkButtons extends StatelessWidget {
  /// Creates the buttons.
  const LinkButtons({super.key, required this.links});

  /// The links, in order.
  final List<WebLink> links;

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await openLink(url)) {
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
      spacing: 4,
      children: [
        for (final link in links)
          // At most most of the row, so a long name is cut short rather
          // than pushing past the edge.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.7,
            ),
            child: Tooltip(
              message: link.url,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () => _open(context, link.url),
                icon: const Icon(Icons.open_in_new, size: 14),
                label: Text(
                  link.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
