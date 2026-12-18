// SPDX-License-Identifier: GPL-3.0-or-later

/// Web links from text the user wrote, each a small button that opens
/// it in the browser (see `links.dart`).
library;

import 'package:material_ui/material_ui.dart';

import '../links.dart';
import '../ui/tokens.dart';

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
      spacing: Space.x16,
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
                // Small text, but a full tap target.
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: EdgeInsets.zero,
                  textStyle: TypeScale.of(context).small,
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

/// [links] as one small button, for a row with no room to spare: with
/// one link it opens it; with several, a short menu of their names.
class LinksButton extends StatelessWidget {
  /// Creates the button; [links] must not be empty.
  const LinksButton({super.key, required this.links});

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
    final palette = Palette.of(context);
    final icon = Icon(Icons.open_in_new, size: 18, color: palette.accent);
    if (links.length == 1) {
      return IconButton(
        tooltip: links.single.name,
        icon: icon,
        onPressed: () => _open(context, links.single.url),
      );
    }
    return PopupMenuButton<String>(
      tooltip: '${links.length} links',
      icon: icon,
      onSelected: (url) => _open(context, url),
      itemBuilder: (context) => [
        for (final link in links)
          PopupMenuItem(
            value: link.url,
            child: Text(
              link.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
    );
  }
}
