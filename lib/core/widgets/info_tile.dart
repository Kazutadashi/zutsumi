// SPDX-License-Identifier: GPL-3.0-or-later

/// A module's tile on the home screen, and labeled numbers.
library;

import 'package:material_ui/material_ui.dart';

import 'section_card.dart';
import 'value_text.dart';

/// One labeled number, such as "Fat" and "6 g".
class TileDetail {
  /// Creates a detail.
  const TileDetail(this.value, {required this.label, this.badge});

  /// The value, for example `6 g`.
  final String value;

  /// What the value is, for example `Fat`.
  final String label;

  /// A small mark after the value, such as `+2`.
  final String? badge;
}

/// One row under a tile's mark: a label at the left and its number at
/// the right edge, such as "Avg (7 days)" and "1326 kcal".
class TileRow {
  /// Creates a row.
  const TileRow(this.label, this.value, {this.isWarning = false});

  /// What the number is.
  final String label;

  /// The number with its unit.
  final String value;

  /// Whether the number is a warning, such as calories over the limit:
  /// it is then shown in the theme's error color.
  final bool isWarning;
}

/// The value shown when nothing is known yet.
const String unknownTileValue = '–';

/// The gap between two tiles on Home, across and down.
const double tileGap = 8;

/// The room between a tile's edge and its content.
const double tilePadding = 12;

/// The least height of the mark's row, before text scaling: room for
/// the tallest mark, Sleep's night bar (its times, the bar and its
/// scale). Every tile keeps the row at this height, with or without a
/// mark, so a tile is as tall on a day with nothing logged as on a full
/// one, and moving between days moves nothing on Home.
const double _markRowHeight = 58;

/// How many rows under the mark every tile has room for, whether it
/// fills them or not.
const int _rowCount = 2;

/// A module's tile on Home. Plain information: it never does anything
/// when tapped.
///
/// Every tile has the same four parts, always in the same places, so
/// tiles side by side line up across the page:
///
/// 1. the header: the module's icon and title, small and in capitals;
/// 2. the value: today's, large ("1007 kcal"), with an optional word
///    after it that says what it is ("so far");
/// 3. the mark: one small picture, such as a dot per habit, in a row of
///    fixed height, or a short note in its place when there is nothing
///    to draw;
/// 4. the rows: two lines, filled from the bottom (a blank line above
///    when there is one row), each a gray label and a number, with the
///    numbers lined up at the right edge, the usual always last ("Daily avg (7 days)  1326 kcal").
class HomeTileCard extends StatelessWidget {
  /// Creates the tile.
  const HomeTileCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.valueNote,
    this.mark,
    this.note,
    this.rows = const [],
    this.onTap,
  });

  /// Called when the tile is tapped, such as to open the module's tab;
  /// null for a tile that does nothing.
  final VoidCallback? onTap;

  /// The module's icon, such as `module.buildIcon()`.
  final Widget icon;

  /// The module's title, such as `Food`.
  final String title;

  /// Today's value, or [unknownTileValue].
  final String value;

  /// A word or two after the value, such as `so far`.
  final String? valueNote;

  /// One small picture.
  final Widget? mark;

  /// A note in the mark's place, when there is no mark.
  final String? note;

  /// One or two rows of a label and a number.
  final List<TileRow> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant;
    // Without a mark (nothing logged yet), the note takes its place, so
    // an empty tile has no hole.
    final note = this.note;
    final mark =
        this.mark ??
        (note == null
            ? null
            : Text(
                note,
                style: textTheme.bodySmall?.copyWith(color: muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ));
    final shownRows = rows.take(_rowCount).toList();
    // Screen readers read the whole tile as one item: "Food, 1007 kcal
    // so far, …, 7-day avg 1326 kcal".
    return MergeSemantics(
      child: Card(
        margin: EdgeInsets.zero,
        // Not clipped: a clip would cut off the block's edge, and the
        // tile would look flat beside the other cards.
        // Tapping the tile opens its tab, when it can.
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              tilePadding,
              10,
              tilePadding,
              tilePadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TileHeader(icon: icon, title: title),
                const SizedBox(height: 4),
                _valueLine(textTheme, muted),
                const SizedBox(height: Spacing.tight),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.textScalerOf(context)
                        .scale(_markRowHeight),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: mark ?? const SizedBox(),
                  ),
                ),
                const SizedBox(height: Spacing.tight),
                // Always room for two rows, the missing ones blank and
                // first, so the usual stays on the last line: a row that
                // comes and goes (such as "Awake for", once the wake-up
                // is logged) fills a line already there, and nothing
                // else moves.
                for (
                  var index = 0;
                  index < _rowCount - shownRows.length;
                  index++
                )
                  _row(const TileRow('', ''), textTheme, colors, isBlank: true),
                for (final row in shownRows) _row(row, textTheme, colors),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One row: the label in gray at the left, the number at the right
  /// edge, so numbers line up down the tile and across a row of tiles.
  /// A blank row ([isBlank]) is as tall, and empty to screen readers.
  Widget _row(
    TileRow row,
    TextTheme textTheme,
    ColorScheme colors, {
    bool isBlank = false,
  }) {
    final line = Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              row.label,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: Spacing.small),
          Text(
            row.value,
            style: textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: row.isWarning ? colors.error : colors.onSurface,
            ),
          ),
        ],
      ),
    );
    return isBlank ? ExcludeSemantics(child: line) : line;
  }

  /// The value, large, with its note after it on the same baseline.
  Widget _valueLine(TextTheme textTheme, Color muted) {
    final note = valueNote;
    final big = textTheme.headlineSmall?.copyWith(height: 1.1);
    final small = textTheme.labelLarge?.copyWith(color: muted);
    // A new value shows at once: flipping through days must feel
    // instant (a fade read as lag).
    final valueText = value == unknownTileValue
        // A quiet dash: an empty tile steps back. Screen readers skip it
        // and read the lines instead.
        ? ExcludeSemantics(
            child: Text(value, style: big?.copyWith(color: muted)),
          )
        : ValueText(value, style: big, unitStyle: small);
    // Unknown with a note: only the note, quietly, on the line where the
    // number would be ("No steps yet"), not a dash beside a unit. An
    // empty text in the large size keeps the line as tall as the other
    // tiles' numbers, so the tiles stay level.
    if (value == unknownTileValue && note != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('', style: big),
          Flexible(
            child: Text(
              note,
              style: textTheme.titleSmall?.copyWith(color: muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }
    // A value that is too wide shrinks rather than wrapping.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          valueText,
          // The note says what the value is ("steps").
          if (note != null) ...[
            const SizedBox(width: 6),
            Text(note, style: small),
          ],
        ],
      ),
    );
  }
}

/// Labeled numbers in equal columns, every one aligned left, with a
/// small gray label above each value, such as Protein, Carbs and Fat.
class LabeledValues extends StatelessWidget {
  /// Creates the columns for [details], at most four.
  const LabeledValues({super.key, required this.details});

  /// The values and their labels.
  final List<TileDetail> details;

  @override
  Widget build(BuildContext context) {
    final shown = details.take(4).toList();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < shown.length; index++) ...[
          if (index > 0) const SizedBox(width: Spacing.small),
          Expanded(child: _LabeledValue(detail: shown[index])),
        ],
      ],
    );
  }
}

/// One small gray label with its value under it.
class _LabeledValue extends StatelessWidget {
  const _LabeledValue({required this.detail});

  final TileDetail detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final badge = detail.badge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          detail.label,
          style: textTheme.labelSmall?.copyWith(color: muted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        // Shrink a value that is too wide rather than cutting it off.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                detail.value,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
              ),
              if (badge != null) ...[
                const SizedBox(width: Spacing.tight),
                _Badge(text: badge),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A small rounded mark, such as `+2`, in the theme's accent color.
class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final tone = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.18),
        borderRadius: BorderRadius.zero,
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tone),
      ),
    );
  }
}

/// A tile's header: its icon on a small solid accent square, the
/// tile's one spot of strong color, and its title, small and gray. The
/// same on every Home card that has one, so they read as one set.
class TileHeader extends StatelessWidget {
  /// Creates the header.
  const TileHeader({super.key, required this.icon, required this.title});

  /// The icon, such as a module's own.
  final Widget icon;

  /// The title, such as `Food`.
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          color: colors.primary,
          alignment: Alignment.center,
          child: IconTheme(
            data: IconThemeData(size: 14, color: colors.onPrimary),
            child: icon,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: colors.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
