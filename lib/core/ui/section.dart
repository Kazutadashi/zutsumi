// SPDX-License-Identifier: GPL-3.0-or-later

/// A page's sections and rows: the two pieces every screen is built
/// from. A section is a label in small capitals over a hairline, then
/// its rows; no box around it. A row is a name at the left and a value,
/// a field or a chevron at the right.
library;

import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import 'tokens.dart';

/// A section of a page: [label] in capitals with an optional [figure]
/// at the right (such as `4 / 5 goals`), a hairline under them, then
/// [children], usually [ListRow]s, a hairline between each. Sections
/// are [Space.x24] apart.
class Section extends StatelessWidget {
  /// Creates the section.
  const Section({
    super.key,
    required this.label,
    this.figure,
    this.isFirst = false,
    required this.children,
  });

  /// What the section is, such as `Last night`. Shown in capitals.
  final String label;

  /// A figure that sums the section up, at the right of its label.
  final String? figure;

  /// Whether this is the page's first section: less room above it.
  final bool isFirst;

  /// The rows.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final figure = this.figure;
    return Padding(
      padding: EdgeInsets.only(top: isFirst ? Space.x8 : Space.x24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.x16,
              0,
              Space.x16,
              Space.x8,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                // The label at its own width; with no figure, the label
                // can still wrap rather than run off.
                if (figure == null)
                  Expanded(child: _label(type))
                else ...[
                  _label(type),
                  // The figure gives way to the label: smaller, rather
                  // than breaking the label's word, with large text.
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: Space.x8),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(figure.toUpperCase(), style: type.label),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(),
          for (var index = 0; index < children.length; index++) ...[
            if (index > 0) const RowDivider(),
            children[index],
          ],
        ],
      ),
    );
  }

  /// The label in capitals, marked as a heading for screen readers.
  Widget _label(TypeScale type) => Semantics(
    header: true,
    child: Text(label.toUpperCase(), style: type.label),
  );
}

/// The hairline between two rows: from the text's edge to the page's
/// right edge, so the rows' names stand in one column.
class RowDivider extends StatelessWidget {
  /// Creates the hairline, starting [indent] from the left.
  const RowDivider({super.key, this.indent = Space.x16});

  /// Where the line starts.
  final double indent;

  @override
  Widget build(BuildContext context) => Divider(indent: indent);
}

/// One row: an optional [icon], the [name] (with an optional quieter
/// [detail] line under it), and at the right [trailing]: a figure, a
/// field, or nothing. Pressed, it calls [onTap]; a row that opens
/// another screen says so with a chevron ([opens]).
///
/// [ListRow.action] is the third kind: the accent's word with a plus,
/// such as `Add nap`, always the last row of its section and always
/// there, so adding never moves the page.
class ListRow extends StatelessWidget {
  /// Creates a row of information or entry.
  const ListRow({
    super.key,
    this.icon,
    required this.name,
    this.detail,
    this.detailColor,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.opens = false,
    this.isMuted = false,
    this.isDestructive = false,
  }) : isAction = false;

  /// Creates an action row: [icon] and [name] in the accent.
  const ListRow.action({
    super.key,
    this.icon = Icons.add,
    required this.name,
    required this.onTap,
  }) : detail = null,
       detailColor = null,
       trailing = null,
       onLongPress = null,
       opens = false,
       isMuted = false,
       isDestructive = false,
       isAction = true;

  /// A small icon before the name, if any.
  final IconData? icon;

  /// What the row is.
  final String name;

  /// A quieter line under the name, if any.
  final String? detail;

  /// The detail's color, if not the usual quiet one: the warning color
  /// for a day's value not logged yet, so a gap is never mistaken for
  /// a value.
  final Color? detailColor;

  /// What is at the right.
  final Widget? trailing;

  /// Called when the row is pressed.
  final VoidCallback? onTap;

  /// Called when the row is pressed and held: a second, rarer action,
  /// such as changing a time's date.
  final VoidCallback? onLongPress;

  /// Whether pressing it opens another screen: then a chevron shows.
  final bool opens;

  /// Whether the name is quiet: a row that only says there is nothing.
  final bool isMuted;

  /// Whether this is an action row.
  final bool isAction;

  /// Whether pressing it destroys data, such as Clear all data: then
  /// its icon and name are in the error color, so it is never mistaken
  /// for an everyday row.
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final icon = this.icon;
    final detail = this.detail;
    final detailColor = this.detailColor;
    final trailing = this.trailing;
    final nameColor = isDestructive
        ? palette.error
        : isAction
        ? palette.accent
        : isMuted
        ? palette.text3
        : palette.text1;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: detail == null ? Space.row : Space.row2,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.x16,
            vertical: Space.x4,
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 20,
                  color: isDestructive
                      ? palette.error
                      : isAction
                      ? palette.accent
                      : palette.text2,
                ),
                const SizedBox(width: Space.x12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: type.body.copyWith(
                        color: nameColor,
                        fontWeight: isAction ? FontWeight.w500 : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: detailColor == null
                            ? type.small
                            : type.small.copyWith(color: detailColor),
                        // Two lines with large text, rather than cut.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: Space.x12),
                // At most about two thirds of the row; smaller rather
                // than run off, with very large text.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.62,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: trailing,
                  ),
                ),
              ],
              if (opens) ...[
                const SizedBox(width: Space.x4),
                Icon(Icons.chevron_right, size: 20, color: palette.text3),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A number with its unit, as the app sets every figure: the number in
/// the value (or [isHero], the hero) style, the unit small and quiet
/// after it. A missing number ([number] null) is an em dash, quiet:
/// not known, never 0.
class Figure extends StatelessWidget {
  /// Creates the figure.
  const Figure({
    super.key,
    required this.number,
    this.unit,
    this.isHero = false,
    this.isQuiet = false,
  }) : parts = null;

  /// Creates a figure of several numbers each with its unit, such as a
  /// duration: `6` h `32` min. Null if missing.
  const Figure.parts({
    super.key,
    required this.parts,
    this.isHero = false,
    this.isQuiet = false,
  }) : number = null,
       unit = null;

  /// The numbers and units of a figure in parts, if it is one.
  final List<(String, String)>? parts;

  /// The number as written, such as `1,702` or `7.6`; null if missing.
  final String? number;

  /// The unit, such as `kcal` or `h`, if any.
  final String? unit;

  /// Whether this is the screen's one large figure.
  final bool isHero;

  /// Whether the number is quieter, for a figure that is context.
  final bool isQuiet;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final parts = this.parts;
    final number = parts == null ? this.number : parts.firstOrNull?.$1;
    final unit = this.unit;
    final style = (isHero ? type.hero : type.value).copyWith(
      color: number == null
          ? palette.text3
          : isQuiet
          ? palette.text2
          : palette.text1,
    );
    final unitStyle = isHero
        ? type.body.copyWith(color: palette.text2)
        : type.small;
    if (parts != null && parts.isNotEmpty) {
      return Text.rich(
        TextSpan(
          children: [
            for (final (index, (part, partUnit)) in parts.indexed) ...[
              TextSpan(text: index == 0 ? part : ' $part', style: style),
              TextSpan(text: ' $partUnit', style: unitStyle),
            ],
          ],
        ),
        maxLines: 1,
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: number ?? '—', style: style),
          if (unit != null && number != null)
            TextSpan(text: ' $unit', style: unitStyle),
        ],
      ),
      maxLines: 1,
    );
  }
}

/// A problem the user should know about, as a row: a warning mark and
/// the words, in the error color, wrapping rather than cut off.
class ProblemRow extends StatelessWidget {
  /// Creates the row saying [text].
  const ProblemRow(this.text, {super.key});

  /// What is wrong.
  final String text;

  @override
  Widget build(BuildContext context) {
    final error = Palette.of(context).error;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.x16,
        vertical: Space.x12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber, size: 20, color: error),
          const SizedBox(width: Space.x12),
          Expanded(
            child: Text(
              text,
              style: TypeScale.of(context).body.copyWith(color: error),
            ),
          ),
        ],
      ),
    );
  }
}

/// What an entry row says while its day's value is missing: "Not logged
/// yet" today, "Not logged" on a day gone by. Shown in the warning
/// color (see [ListRow.detailColor]), so a gap is never mistaken for a
/// value.
String notLoggedOn(String date) =>
    date == formatDate(today()) ? 'Not logged yet' : 'Not logged';
