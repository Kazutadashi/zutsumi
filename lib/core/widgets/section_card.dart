// SPDX-License-Identifier: GPL-3.0-or-later

/// The building blocks every screen is made of, so all screens look the
/// same.
///
/// The rules they follow:
/// - Anything that can be changed looks like a form field (the theme
///   gives every text field an outline and a label).
/// - Information is plain text: [InfoValue] and [NoteText].
/// - Each section is a [SectionCard] that starts with a [CardHeader]:
///   icon and title on the left, the card's action button on the right.
/// - A screen's main action is a full-width filled button; "Delete" is a
///   red text button below it.
///
/// Spacing comes from one small scale, so gaps inside a card are always
/// smaller than gaps between cards: see [Spacing].
library;

import 'package:material_ui/material_ui.dart';

/// The spacing scale. Every gap and padding in the app is one of these.
abstract final class Spacing {
  /// Between closely related things: a label and its value.
  static const double tight = 4;

  /// Between things in one group: fields side by side, rows in a card,
  /// and between cards.
  static const double small = 8;

  /// Inside a card's edge, and between groups within a card.
  static const double medium = 12;

  /// At the screen's left and right edges.
  static const double screen = 16;
}

/// A card holding one section of a screen, with the same margins and
/// padding everywhere. Its children fill the card's width.
class SectionCard extends StatelessWidget {
  /// Creates a card with [children], usually starting with a
  /// [CardHeader].
  const SectionCard({super.key, required this.children});

  /// What the card holds, top to bottom.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      // More room between cards than inside them, so groups show.
      margin: const EdgeInsets.only(top: Spacing.medium),
      child: Padding(
        padding: const EdgeInsets.all(Spacing.medium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// A card's heading: the section's icon on a small tinted square (an
/// [IconBadge]) and a semibold title on the left, and an optional action
/// (an [ActionButton], such as Add or Edit) on the right.
///
/// The icon is what makes a page scannable: each section has a shape and
/// a symbol to spot before any word is read.
class CardHeader extends StatelessWidget {
  /// Creates the heading.
  const CardHeader({
    super.key,
    this.icon,
    this.iconWidget,
    required this.title,
    this.action,
  });

  /// The icon before the title, if any.
  final IconData? icon;

  /// A drawn icon instead of [icon], such as a module's own.
  final Widget? iconWidget;

  /// The title.
  final String title;

  /// A button shown on the right, if any.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return ConstrainedBox(
      // At least as tall as a button would make it, so cards line up;
      // taller with large text, rather than cut off.
      constraints: const BoxConstraints(minHeight: 36),
      child: Row(
        children: [
          if (icon != null || iconWidget != null) ...[
            IconBadge(child: iconWidget ?? Icon(icon)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // With very large text, a wide button gets at most half the
          // row, its label wrapping, rather than running off the card. It
          // always sits at the card's right edge, so the header buttons
          // of all cards line up.
          if (action != null)
            Flexible(
              child: Align(alignment: Alignment.centerRight, child: action),
            ),
        ],
      ),
    );
  }
}

/// The standard "Add" button for a card header.
class HeaderAddButton extends StatelessWidget {
  /// Creates the button, calling [onPressed] when tapped.
  const HeaderAddButton({super.key, required this.onPressed});

  /// What to do when tapped.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ActionButton(icon: Icons.add, label: 'Add', onPressed: onPressed);
  }
}

/// The standard "Edit" button for a card header.
class HeaderEditButton extends StatelessWidget {
  /// Creates the button, calling [onPressed] when tapped.
  const HeaderEditButton({super.key, required this.onPressed});

  /// What to do when tapped.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ActionButton(
      icon: Icons.edit_outlined,
      label: 'Edit',
      onPressed: onPressed,
    );
  }
}

/// A piece of information: a small label above a larger value, such as
/// "Woke up" above "07:00". Plain text, so it never looks tappable.
class InfoValue extends StatelessWidget {
  /// Creates the information block.
  const InfoValue({super.key, required this.label, required this.value});

  /// What the value is.
  final String label;

  /// The value itself.
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        // Shrink a long value (such as "10 h 45 min") instead of wrapping.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: textTheme.titleMedium),
        ),
      ],
    );
  }
}

/// Information that may be long, such as a folder path: a small gray
/// label above the text, which wraps instead of shrinking.
///
/// With [isSelectable], the text can be selected and copied, which helps
/// for ids and paths. With [isSmallPrint], it is small and gray, for
/// details such as a long id that few people need to read.
class InfoText extends StatelessWidget {
  /// Creates the information block.
  const InfoText({
    super.key,
    required this.label,
    required this.text,
    this.isSelectable = false,
    this.isSmallPrint = false,
  });

  /// What the text is.
  final String label;

  /// The text itself.
  final String text;

  /// Whether the text can be selected and copied.
  final bool isSelectable;

  /// Whether the text is small print.
  final bool isSmallPrint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = isSmallPrint
        ? textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          )
        : textTheme.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        if (isSelectable)
          SelectableText(text, style: style)
        else
          Text(text, style: style),
      ],
    );
  }
}

/// A small gray label above a control, such as "Theme" above a choice
/// of light or dark.
class FieldLabel extends StatelessWidget {
  /// Creates the label.
  const FieldLabel(this.text, {super.key});

  /// The label.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// A row of [InfoValue]s with a small gap between them.
///
/// They share the width equally, unless [flexes] gives each one a share:
/// `[2, 1, 1]` makes the first twice as wide as the others.
///
/// With [columns], the row always has that many equal columns, leaving
/// the extra ones empty, so rows on different cards line up.
class InfoRow extends StatelessWidget {
  /// Creates the row.
  const InfoRow({super.key, required this.values, this.flexes, this.columns});

  /// The values, left to right.
  final List<InfoValue> values;

  /// Each value's share of the width, or null for equal shares.
  final List<int>? flexes;

  /// The number of columns to always use, or null for one per value.
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final flexes = this.flexes;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < values.length; index++)
          Expanded(
            flex: flexes == null ? 1 : flexes[index],
            child: Padding(
              // A gap after every value but the last.
              padding: EdgeInsets.only(
                right: index == values.length - 1 ? 0 : 12,
              ),
              child: values[index],
            ),
          ),
        for (var empty = values.length; empty < (columns ?? 0); empty++)
          const Expanded(child: SizedBox()),
      ],
    );
  }
}

/// Plain, muted text for short notes, such as "No naps on this day."
class NoteText extends StatelessWidget {
  /// Creates the note.
  const NoteText(this.text, {super.key});

  /// The note.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// Red text for a problem the user should know about or fix.
class ProblemText extends StatelessWidget {
  /// Creates the problem text.
  const ProblemText(this.text, {super.key});

  /// What is wrong.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}

/// The red "Delete …" button under a form's main button.
class DeleteButton extends StatelessWidget {
  /// Creates the button with [label], calling [onPressed] when tapped.
  const DeleteButton({super.key, required this.label, required this.onPressed});

  /// For example `Delete this entry`.
  final String label;

  /// What to do when tapped.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton(
        onPressed: onPressed,
        child: Text(
          label,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}

/// The Save button for the top bar of a form screen. Kept at the top, it
/// is always in reach, however long the form (as in Material's
/// full-screen dialogs).
class AppBarSaveButton extends StatelessWidget {
  /// Creates the button, calling [onPressed] when tapped. With
  /// [onPressed] null, it is shown disabled.
  const AppBarSaveButton({super.key, required this.onPressed});

  /// What to do when tapped.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      // A form's one main action: the filled button.
      child: FilledButton(onPressed: onPressed, child: const Text('Save')),
    );
  }
}

/// [padding] for a scrolling screen, with room added at the bottom for
/// the phone's own navigation bar. The app draws behind that bar (edge
/// to edge), so without this the last card would sit under its buttons.
/// Where a screen has no such bar (or a bottom bar of its own), it adds
/// nothing.
EdgeInsets belowNavigationBar(BuildContext context, EdgeInsets padding) {
  return padding.copyWith(
    bottom: padding.bottom + MediaQuery.paddingOf(context).bottom,
  );
}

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
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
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

/// A section's icon on a small square tinted with the accent: the mark
/// that tells sections apart at a glance (in card headers, metric rows,
/// day goals). It takes any icon widget, sizing and coloring it.
class IconBadge extends StatelessWidget {
  /// Creates the badge around [child], an icon.
  const IconBadge({super.key, required this.child, this.size = 30});

  /// The icon.
  final Widget child;

  /// The square's side.
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(6),
      ),
      alignment: Alignment.center,
      child: IconTheme(
        data: IconThemeData(size: size * 0.6, color: colors.primary),
        child: child,
      ),
    );
  }
}

/// The app's one style of button for actions that move the work along:
/// creating something (New habit, New exercise, Add), or going to a
/// list or settings that belong to the page (Your foods, Exercises,
/// Goals). An icon and a semibold label on a tinted ground, so it is
/// plainly a button, the same everywhere: in a tab's top bar and in
/// card headers.
class ActionButton extends StatelessWidget {
  /// Creates the button.
  const ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The icon before the label, such as `Icons.add`.
  final IconData icon;

  /// What it does, in a word or two.
  final String label;

  /// What to do when pressed.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: colors.primary.withValues(alpha: 0.13),
        foregroundColor: colors.primary,
        // Drawn 36 high, with the full 48 to press around it.
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

/// A short value shown as a small labeled block rather than loose text,
/// such as an exercise's goal "3 × 50 reps": an optional icon and the
/// value on a neutral ground, so it reads as a deliberate piece of the
/// row.
class ValueBadge extends StatelessWidget {
  /// Creates the badge.
  const ValueBadge({super.key, required this.text, this.icon});

  /// The value.
  final String text;

  /// An icon before it, if any.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w600, color: colors.onSurfaceVariant);
    final icon = this.icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: colors.onSurfaceVariant),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(text, style: style, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }
}
