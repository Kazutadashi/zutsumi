// SPDX-License-Identifier: GPL-3.0-or-later

/// The landscape at the top of the home screen: a field of isometric
/// terraces, blocks of land stepping up in broad plateaus toward the
/// right, in the same flat, faceted style as the app's icon, under a sky
/// that follows the time of day.
///
/// The land is made up fresh for each day (the date is the seed), so
/// Home looks a little different every day, and the same all through
/// one day. Its colors come from the accent color (see `iso_palette.dart`),
/// so the header changes with it.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../iso_palette.dart';
import 'iso_void.dart';

export '../iso_palette.dart' show SkyPhase;

/// The landscape: the sky for its time of day, and a field of terraces
/// made up from [seed], standing on the page's own grid and fading into
/// the page below, so header and page are one world. Decoration only, so
/// screen readers skip it.
class SkyHeader extends StatelessWidget {
  /// Creates the landscape.
  const SkyHeader({
    super.key,
    required this.phase,
    required this.height,
    required this.clearTop,
    required this.seed,
  });

  /// Which sky to draw.
  final SkyPhase phase;

  /// How tall it is.
  final double height;

  /// How much of the top is kept as open sky, for the status bar and the
  /// greeting: the terraces rise only below it.
  final double clearTop;

  /// The seed for the made-up land: the same seed always gives the same
  /// landscape. Home uses the date, so it changes once a day.
  final int seed;

  /// A seed for [day]: different for every date.
  static int seedFor(DateTime day) =>
      day.year * 10000 + day.month * 100 + day.day;

  @override
  Widget build(BuildContext context) {
    // A whole number of screen pixels tall: a last row only partly
    // covered would show a thin line of the layers under the fade.
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final wholeHeight = (height * pixelRatio).round() / pixelRatio;
    final iso = IsoPalette.of(context);
    return ExcludeSemantics(
      // Its own layer: the terraces are hundreds of shapes, and are only
      // drawn again when it changes, not whenever the page around it
      // scrolls or redraws.
      child: RepaintBoundary(
        child: SizedBox(
          height: wholeHeight,
          width: double.infinity,
          child: CustomPaint(
            painter: _TerracePainter(
              // The world's colors, from the accent (see iso_palette.dart).
              palette: iso.sky(phase),
              page: iso.voidColor,
              grid: iso.grid,
              clearTop: clearTop,
              seed: seed,
            ),
          ),
        ),
      ),
    );
  }
}

/// The height of one plateau above the one in front of it, in cells.
const double _stepHeight = 0.42;

class _TerracePainter extends CustomPainter {
  _TerracePainter({
    required this.palette,
    required this.page,
    required this.grid,
    required this.clearTop,
    required this.seed,
  });

  final SkyColors palette;

  /// The page's color, which the sky turns toward at the horizon.
  final Color page;

  /// The page's grid lines, drawn on the sky too.
  final Color grid;
  final double clearTop;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    // All of it on one layer, faded out at the foot at the end, so the
    // page (and its grid) shows through there.
    canvas.saveLayer(rect, Paint());
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // The horizon turns toward the page's color, so the sky
          // meets the page.
          colors: [
            palette.sky[0],
            palette.sky[1],
            Color.lerp(palette.sky[2], page, 0.5)!,
          ],
        ).createShader(rect),
    );
    // The page's grid, carried on up into the sky: the plane the
    // terraces stand on.
    paintIsoGrid(canvas, size, grid);

    // The isometric grid: a cell's x runs down to the right, its y down
    // to the left, its height straight up (each at 30 degrees, as in
    // the icon).
    // The grid's own cell, so the terraces' feet are its lines.
    const cell = isoCell;
    final cos30 = cos(pi / 6);
    final land = h - clearTop;
    // The field shows between its far edge, just under the greeting,
    // and the bottom, where it fades into the page.
    final far = clearTop + land * 0.3;
    final near = h - land * 0.2;
    // The field's center on a corner of the grid: across, the corner
    // nearest the middle; down, the nearest one in that column (corners
    // in column n lie 8 n down from the lines' start, every cell).
    final column = (w / 2 / isoCellAcross).round();
    final wanted = far - cell * 3.75;
    final offsetInColumn = (column * cell / 2) % cell;
    final down =
        ((wanted - offsetInColumn) / cell).round() * cell + offsetInColumn;
    final origin = Offset(column * isoCellAcross, down);
    Offset at(double x, double y, double z) => Offset(
      origin.dx + (x - y) * cos30 * cell,
      origin.dy + (x + y) * 0.5 * cell - z * cell,
    );

    // Every cell whose foot is in view, from the back to the front, so
    // nearer blocks are drawn over farther ones.
    final cells = <(int, int, double)>[];
    for (var i = -40; i <= 40; i++) {
      for (var j = -40; j <= 40; j++) {
        final foot = at(i + 0.5, j + 0.5, 0);
        if (foot.dx < -2 * cell || foot.dx > w + 2 * cell) {
          continue;
        }
        if (foot.dy < far - cell || foot.dy > h + 3 * cell) {
          continue;
        }
        cells.add((i, j, _heightAt(i, j, foot.dx / w)));
      }
    }
    cells.sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));

    final haze = palette.sky[1];
    for (final (i, j, height) in cells) {
      final x = i.toDouble();
      final y = j.toDouble();
      // Farther blocks take on the sky's color, as distance does.
      final depth = ((at(x + 0.5, y + 0.5, 0).dy - far) / (near - far)).clamp(
        0.0,
        1.0,
      );
      final fade = max(0.0, 0.8 - 0.9 * depth);
      Paint paint(Color color) => Paint()
        ..color = Color.lerp(color, haze, fade)!
        ..isAntiAlias = true;
      Path face(List<Offset> points) => Path()..addPolygon(points, true);
      // Its right side, its front, then its top.
      canvas.drawPath(
        face([
          at(x + 1, y, 0),
          at(x + 1, y + 1, 0),
          at(x + 1, y + 1, height),
          at(x + 1, y, height),
        ]),
        paint(palette.side),
      );
      canvas.drawPath(
        face([
          at(x, y + 1, 0),
          at(x + 1, y + 1, 0),
          at(x + 1, y + 1, height),
          at(x, y + 1, height),
        ]),
        paint(palette.front),
      );
      canvas.drawPath(
        face([
          at(x, y, height),
          at(x + 1, y, height),
          at(x + 1, y + 1, height),
          at(x, y + 1, height),
        ]),
        paint(palette.top),
      );
    }

    // The foot of the field fades out, showing the page under it, so
    // the goals and the tiles below seem to grow out of the land.
    // Gone by the middle of the goals bar along the foot, so the land
    // melts into the page above the bar rather than behind it.
    final fadeRect = Rect.fromLTRB(0, h - land * 0.7, w, h - 22);
    canvas.drawRect(
      Rect.fromLTRB(0, fadeRect.top, w, h + 1),
      Paint()
        ..blendMode = BlendMode.dstOut
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(fadeRect),
    );
    canvas.restore();
  }

  /// The height of cell (i, j), whose foot is at [across] (0 at the
  /// left edge, 1 at the right): broad plateaus, a step higher toward
  /// the right, their edges wandering a little with the day's seed.
  double _heightAt(int i, int j, double across) {
    final wobble = Random(seed * 31 + (i ~/ 3) * 7919 + (j ~/ 3) * 104729)
        .nextDouble();
    final level = max(0, (across * 4 + (wobble - 0.5) * 1.4).floor());
    return 0.25 + _stepHeight * level;
  }

  @override
  bool shouldRepaint(_TerracePainter old) =>
      old.palette != palette ||
      old.page != page ||
      old.grid != grid ||
      old.clearTop != clearTop ||
      old.seed != seed;
}
