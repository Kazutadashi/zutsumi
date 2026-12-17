// SPDX-License-Identifier: GPL-3.0-or-later

/// Settings laid out like the phone's own: groups of rows in a card.
library;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'section_card.dart';

/// A group of settings, as on the phone's own Settings: a small title
/// on the page, then one card holding the group's rows, with hairlines
/// between them. Rows are [SettingsRow]s, or any widget given its own
/// padding (such as a set of choices).
class SettingsGroup extends StatelessWidget {
  /// Creates the group.
  const SettingsGroup({super.key, required this.title, required this.children});

  /// The group's name, such as `Data`.
  final String title;

  /// The rows, top to bottom.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, Spacing.small),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              // Small text on the page: readable (see accentTextOn).
              color: accentTextOn(theme, theme.colorScheme.surface),
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          // Not clipped: a clip would cut off the block's edge.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < children.length; index++) ...[
                if (index > 0) const Divider(height: 1),
                children[index],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One row of a [SettingsGroup]: a title, an optional gray line under it,
/// and a chevron when it opens another screen. A destructive row (such
/// as Clear all data) is red.
class SettingsRow extends StatelessWidget {
  /// Creates the row.
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
    this.opensScreen = false,
    this.isDestructive = false,
    this.isInset = true,
    this.icon,
  });

  /// The row's icon, on an [IconBadge] (red for a destructive row), if
  /// any.
  final IconData? icon;

  /// Whether the row keeps its own room at the sides: true in a
  /// [SettingsGroup]; false inside a card that already has its padding.
  final bool isInset;

  /// What the row is or does, such as `Back up now`.
  final String title;

  /// A short fact under the title, such as the folder in use.
  final String? subtitle;

  /// Called when the row is pressed.
  final VoidCallback? onTap;

  /// Whether pressing it opens another screen: then a chevron shows.
  final bool opensScreen;

  /// Whether it destroys data: then it is red.
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final subtitle = this.subtitle;
    final icon = this.icon;
    return ListTile(
      contentPadding: isInset
          ? const EdgeInsets.symmetric(horizontal: Spacing.medium)
          : EdgeInsets.zero,
      leading: icon == null
          ? null
          : (isDestructive
                ? Icon(icon, color: colors.error)
                : IconBadge(child: Icon(icon))),
      title: Text(
        title,
        style: isDestructive ? TextStyle(color: colors.error) : null,
      ),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: opensScreen
          ? Icon(Icons.chevron_right, color: colors.onSurfaceVariant)
          : null,
      onTap: onTap,
    );
  }
}
