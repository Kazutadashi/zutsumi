// SPDX-License-Identifier: GPL-3.0-or-later

/// The building blocks every screen is made of, so all screens look the
/// same.
///
/// The rules they follow:
/// - Anything that can be changed looks like a form field (the theme
///   gives every text field an outline and a label).
/// - Information is plain text: [InfoValue], [InfoText] and [NoteText].
/// - Each section is a [SectionCard] that starts with a [CardHeader]:
///   icon and title on the left, the card's action button on the right.
/// - Buttons are in `buttons.dart`; the rows of Settings in
///   the design system's `ui/section.dart`.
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

/// The padding of every tab's page: the same side margin on every tab,
/// so switching tabs nothing jumps; the first card then sits one card
/// gap (its own top margin) under the date bar; room at the bottom.
const EdgeInsets pagePadding = EdgeInsets.fromLTRB(
  Spacing.screen,
  0,
  Spacing.screen,
  24,
);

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
        borderRadius: BorderRadius.zero,
      ),
      alignment: Alignment.center,
      child: IconTheme(
        data: IconThemeData(size: size * 0.6, color: colors.primary),
        child: child,
      ),
    );
  }
}
