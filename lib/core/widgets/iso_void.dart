// SPDX-License-Identifier: GPL-3.0-or-later

/// The void behind a tab's content: the page color with a faint
/// isometric grid on it, the ground of the Home header's world. The
/// header draws the same grid ([paintIsoGrid]), and its terraces stand
/// on it, so the header and the page are one plane.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../iso_palette.dart';
import 'sky_header.dart';

/// The size of one grid cell: the edge of one of the header's terrace
/// cells, measured along the screen's height.
const double isoCell = 16;

/// The horizontal distance between two corners of the grid: a cell's
/// edge, seen at 30 degrees.
final double isoCellAcross = isoCell * math.cos(math.pi / 6);

/// Draws the grid over [size] on [canvas] in [line]: lines at +30 and
/// -30 degrees, a cell apart, all passing through the top-left corner's
/// lattice. [shift] moves it up, so it follows content scrolled by that
/// much. Anything drawing the grid this way lines up with the rest.
void paintIsoGrid(Canvas canvas, Size size, Color line, {double shift = 0}) {
  final paint = Paint()
    ..color = line
    ..strokeWidth = 1;
  final w = size.width;
  final rise = math.tan(math.pi / 6) * w;
  // Where the lines cross the left edge: every cell down, from the first
  // one whose line can still reach the top.
  final start = -(shift % isoCell) - isoCell * (rise / isoCell).ceil();
  for (var y = start; y < size.height + rise; y += isoCell) {
    canvas
      ..drawLine(Offset(0, y), Offset(w, y + rise), paint)
      ..drawLine(Offset(0, y), Offset(w, y - rise), paint);
  }
}

/// Puts [child] on the void: the page color, crossed by the faint grid.
/// With [scroll], the grid moves with the scrolled content, so it stays
/// lined up with the Home landscape's.
class IsoVoid extends StatelessWidget {
  /// Creates the void behind [child].
  const IsoVoid({super.key, required this.child, this.scroll});

  /// The content on top.
  final Widget child;

  /// The scrolling of the content, to move the grid along with it.
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    final iso = IsoPalette.of(context);
    return CustomPaint(
      painter: _GridPainter(iso.voidColor, iso.grid, scroll),
      child: child,
    );
  }
}

/// Puts a whole tab ([child], its [Scaffold] with a see-through
/// background and top bar) in Home's world: the void and its grid, and
/// Home's landscape, its sky behind the tab's title and its land rising
/// behind the date and sinking down the page. The same sky and land as
/// Home, so every tab is plainly the same place. The title on the sky is
/// white, as Home's greeting (see `tabAppBar`).
class IsoBackdrop extends StatelessWidget {
  /// Creates the backdrop behind [child].
  const IsoBackdrop({super.key, required this.child});

  /// The tab, drawn over the backdrop.
  final Widget child;

  /// How far below the status bar the sky reaches: past the title and
  /// the date row, into the first card.
  static const double _skyBelowStatusBar = 170;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return IsoVoid(
      child: Stack(
        fit: StackFit.expand,
        children: [
          SkyHeader(
            phase: SkyPhase.of(DateTime.now()),
            skyHeight: topInset + _skyBelowStatusBar,
            // The land rises only under the title.
            clearTop: topInset + 30,
            seed: SkyHeader.seedFor(today()),
          ),
          child,
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.background, this.line, this.scroll)
    : super(repaint: scroll);

  final Color background;
  final Color line;
  final ScrollController? scroll;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final scroll = this.scroll;
    final shift = scroll != null && scroll.hasClients ? scroll.offset : 0.0;
    paintIsoGrid(canvas, size, line, shift: shift);
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.background != background || old.line != line || old.scroll != scroll;
}
