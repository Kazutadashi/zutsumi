// SPDX-License-Identifier: GPL-3.0-or-later

/// The void behind a tab's content: the page color with a faint
/// isometric grid on it, the ground of the Home header's world.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../iso_palette.dart';

/// The size of one grid cell, as the Home header's terraces on a phone.
const double _cell = 16;

/// Puts [child] on the void: the page color, crossed by a faint grid of
/// lines at 30 degrees both ways, as the edges of isometric tiles run.
class IsoVoid extends StatelessWidget {
  /// Creates the void behind [child].
  const IsoVoid({super.key, required this.child});

  /// The content on top.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final iso = IsoPalette.of(context);
    return CustomPaint(
      painter: _GridPainter(iso.voidColor, iso.grid),
      child: child,
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.background, this.line);

  final Color background;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1;
    // Lines at +30 and -30 degrees, a cell apart along the vertical.
    final rise = math.tan(math.pi / 6) * size.width;
    final step = _cell;
    for (var y = -rise; y < size.height + rise; y += step) {
      canvas
        ..drawLine(Offset(0, y), Offset(size.width, y + rise), paint)
        ..drawLine(Offset(0, y + rise), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.background != background || old.line != line;
}
