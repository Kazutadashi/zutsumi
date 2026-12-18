// SPDX-License-Identifier: GPL-3.0-or-later

/// The marks of a habit's day in the grid: done, and covered.
library;

import 'package:material_ui/material_ui.dart';

import 'habit_frequency.dart';

/// The mark for a day done: a filled square in the habit's own color,
/// the same as a met goal on Home. Square and solid, so a done day reads
/// at a glance down a column.
class DoneMark extends StatelessWidget {
  /// Creates the mark.
  const DoneMark({super.key, required this.size, required this.color});

  /// The width and height.
  final double size;

  /// The color, such as the habit's own.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: ColoredBox(color: color),
    );
  }
}

/// The mark for a day marked not done that the habit's frequency still
/// covers, because the chain held around it (see
/// [HabitFrequency.coversDay]): a small dot in the habit's color. Quiet,
/// not a ✓, so it never looks like something to tick, and not the gray
/// ✗ of a day that broke the chain.
class CoveredMark extends StatelessWidget {
  /// Creates the mark for a grid whose marks are [size] wide, in the
  /// habit's [color].
  const CoveredMark({super.key, required this.size, required this.color});

  /// The size of the other marks, such as a ✓; the dot is half of it.
  final double size;

  /// The habit's color.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size / 2,
      height: size / 2,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.8),
        shape: BoxShape.rectangle,
      ),
    );
  }
}
