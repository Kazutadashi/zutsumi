// SPDX-License-Identifier: GPL-3.0-or-later

/// Home's week table: a row per measure, a column per day, one value
/// each.
library;

import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../module.dart';
import '../ui/tokens.dart';

/// One labeled row of the table.
typedef WeekGridRow = ({String title, IconData icon, WeekRow row});

/// The width of the column of row names ("Sleep h"), at the normal text
/// size.
const double _nameWidth = 88;

/// The height of one row, at the normal text size.
const double _rowHeight = 32;

/// Seven days as a small table: the days across the top (weekday letter
/// and date), and under them one row per measure, named with its unit
/// at the left (`Sleep (h)`), its values right-aligned so the digits
/// line up. The day shown is picked out: its heading in the accent, its
/// values in bold. Pressing another day's column shows that day; the
/// seven days stay where they are.
class WeekGrid extends StatelessWidget {
  /// Creates the table for the seven days ending on [end], with [day]
  /// (one of them) picked out.
  const WeekGrid({
    super.key,
    required this.end,
    required this.day,
    required this.rows,
    required this.onDaySelected,
  });

  /// The last of the seven days, in the right-hand column.
  final DateTime end;

  /// The day shown on Home, one of the seven: picked out.
  final DateTime day;

  /// The rows, one per measure.
  final List<WeekGridRow> rows;

  /// Called with a day when its column is pressed, to show that day.
  final ValueChanged<DateTime> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final days = weekEndingOn(end);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.x16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Growing with the text, but never more than a third of the
          // row, so the seven days keep room.
          final scaled = MediaQuery.textScalerOf(context).scale(_nameWidth);
          final third = constraints.maxWidth / 3;
          final nameWidth = scaled < third ? scaled : third;
          final columnWidth = (constraints.maxWidth - nameWidth) / 7;
          return Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The days, over their columns.
                  SizedBox(
                    height: Space.x32,
                    child: Row(
                      children: [
                        SizedBox(width: nameWidth),
                        for (final column in days)
                          Expanded(
                            child: _fit(
                              Text(
                                '${letters[column.weekday - 1]} ${column.day}',
                                style: type.label.copyWith(
                                  color: column == day ? palette.accent : null,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  for (final row in rows) ...[
                    const Divider(),
                    _row(context, row, days, nameWidth),
                  ],
                ],
              ),
              // Each day's column, top to bottom, is a button that shows
              // that day, as the day bar's arrows do.
              for (var index = 0; index < days.length; index++)
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: nameWidth + index * columnWidth,
                  width: columnWidth,
                  child: Semantics(
                    button: true,
                    label: 'Show ${formatShortDate(days[index])}',
                    child: InkWell(onTap: () => onDaySelected(days[index])),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// One measure's row: its name with its unit, then a value per day;
  /// a quiet dash for a day without data.
  Widget _row(
    BuildContext context,
    WeekGridRow row,
    List<DateTime> days,
    double nameWidth,
  ) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final cells = row.row.cells.take(7).toList();
    final cellStyle = type.small.copyWith(fontSize: 13);
    return Semantics(
      label: row.row.description,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.textScalerOf(context).scale(_rowHeight),
        ),
        child: Row(
          children: [
            SizedBox(
              width: nameWidth,
              child: Text(
                row.row.label,
                style: cellStyle.copyWith(color: palette.text1),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            for (var index = 0; index < cells.length; index++)
              Expanded(
                child: _fit(
                  Text(
                    cells[index] ?? '–',
                    style: cells[index] == null
                        ? cellStyle.copyWith(color: palette.text3)
                        : days[index] == day
                        ? cellStyle.copyWith(
                            color: palette.text1,
                            fontWeight: FontWeight.w600,
                          )
                        : cellStyle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// [text] at the right of its column, shrunk to fit it if it must,
  /// with a small gap before it so neighbours never run together.
  static Widget _fit(Widget text) => Padding(
    padding: const EdgeInsets.only(left: Space.x4),
    child: Align(
      alignment: Alignment.centerRight,
      child: FittedBox(fit: BoxFit.scaleDown, child: text),
    ),
  );
}
