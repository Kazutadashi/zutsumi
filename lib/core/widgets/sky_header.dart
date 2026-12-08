// SPDX-License-Identifier: GPL-3.0-or-later

/// The landscape behind the whole home screen: a field of isometric
/// terraces, blocks of land stepping up in broad plateaus toward the
/// right, in the same flat, faceted style as the app's icon, under a sky
/// that follows the time of day.
///
/// It runs the full height of the page. At the top the land rises under
/// the sky; further down it sinks back into the page's grid, staying
/// only as faint plateaus toward the right, so the page's content sits
/// in the same world rather than under a header that ends.
///
/// The land is made up fresh for each day (the date is the seed), so
/// Home looks a little different every day, and the same all through
/// one day. Its colors come from the primary and secondary colors (see
/// `iso_palette.dart`), so it changes with them.
library;

import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../iso_palette.dart';
import 'iso_void.dart';

export '../iso_palette.dart' show SkyPhase;

/// The landscape, filling the space it is given: the sky for its time
/// of day over the top [skyHeight], and a field of terraces made up from
/// [seed], standing on the page's own grid all the way down. Put it
/// behind the page's content, scrolling with it. Decoration only, so
/// screen readers skip it.
class SkyHeader extends StatelessWidget {
  /// Creates the landscape.
  const SkyHeader({
    super.key,
    required this.phase,
    required this.skyHeight,
    required this.clearTop,
    required this.seed,
  });

  /// Which sky to draw.
  final SkyPhase phase;

  /// How far down the sky reaches before it has turned into the page:
  /// the land is at its highest above this, and sinks below it.
  final double skyHeight;

  /// How much of the top is kept as open sky, for the status bar and the
  /// greeting: the terraces rise only below it.
  final double clearTop;

  /// The seed for the made-up land: the same seed always gives the same
  /// landscape. Home uses the date, so it changes once a day.
  final int seed;

  /// The [SkyHeader] behind a whole page on [context]'s screen. Home
  /// and every tab use this one, so switching tabs never moves the
  /// sky or the land.
  static SkyHeader forPage(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return SkyHeader(
      phase: SkyPhase.of(DateTime.now()),
      skyHeight: topInset + heightBelowStatusBar(MediaQuery.sizeOf(context)),
      // Open sky for the status bar and the greeting or title.
      clearTop: topInset + 64,
      // New land each day, the same all day long.
      seed: seedFor(today()),
    );
  }

  /// How tall the landscape's sky is under the status bar on a screen of
  /// [size]: room for Home's greeting and date and, below them, the
  /// goals bar. Lower on a short screen (a phone on its side), so the
  /// page comes into view, but never so low that the goals bar covers
  /// the date.
  static double heightBelowStatusBar(Size size) =>
      size.height < _shortScreen ? _shortHeight : _height;

  /// A seed for [day]: different for every date.
  static int seedFor(DateTime day) =>
      day.year * 10000 + day.month * 100 + day.day;

  @override
  Widget build(BuildContext context) {
    final iso = IsoPalette.of(context);
    return ExcludeSemantics(
      // Its own layer: the terraces are thousands of shapes, and are only
      // drawn again when it changes, not whenever the page scrolls or
      // redraws.
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: IsoLandPainter(
            palette: iso.sky(phase),
            page: iso.voidColor,
            grid: iso.grid,
            skyHeight: skyHeight,
            clearTop: clearTop,
            seed: seed,
          ),
        ),
      ),
    );
  }
}

/// A screen shorter than this (a phone on its side) gets a lower sky.
const double _shortScreen = 500;

/// The sky's height under the status bar on an ordinary screen.
const double _height = 150;

/// The sky's height on a short screen: the greeting and the date (64),
/// the goals bar (44), and a little room between.
const double _shortHeight = 116;

/// The height of one plateau above the one in front of it, in cells.
const double _stepHeight = 0.42;

/// How far below the sky the land lies with no sky over it: as far as
/// it sinks, as at the foot of Home.
const double _farBelow = 420;

/// The thickness of the lowest slab of land, in cells.
const double _baseHeight = 0.25;

/// Draws the land of [SkyHeader] (with [skyHeight]), or on its own as
/// it lies far below the sky (with [skyHeight] null): sunk into the page,
/// faint plateaus toward the right on the bare grid.
class IsoLandPainter extends CustomPainter {
  /// Creates the painter.
  IsoLandPainter({
    required this.palette,
    required this.page,
    required this.grid,
    required this.skyHeight,
    required this.clearTop,
    required this.seed,
  });

  /// The colors of the land at this time of day.
  final SkyColors palette;

  /// The page's color: the sky turns into it, and the land sinks into it.
  final Color page;

  /// The page's grid lines, drawn on the sky too.
  final Color grid;

  /// How far down the sky reaches, or null for no sky: only the land
  /// far below it.
  final double? skyHeight;

  /// How much of the top is open sky, above the land.
  final double clearTop;

  /// The seed for the made-up land.
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final skyHeight = this.skyHeight;
    if (skyHeight != null) {
      _paintSky(canvas, size, skyHeight);
    }
    _paintLand(canvas, size, skyHeight);
  }

  void _paintSky(Canvas canvas, Size size, double skyHeight) {
    final w = size.width;
    // The sky, turning into the page's color at its foot; below it the
    // page itself (the void behind) shows through.
    final skyRect = Rect.fromLTRB(0, 0, w, skyHeight);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.sky[0],
            palette.sky[1],
            Color.lerp(palette.sky[2], page, 0.5)!,
            page,
          ],
          // The top half keeps the first two colors, where the white
          // text sits (see sky_contrast_test.dart); then the horizon.
          stops: const [0, 0.55, 0.85, 1],
        ).createShader(skyRect),
    );
    // The page's grid, carried on up into the sky: the plane the land
    // stands on. (Below the sky, the page's own grid shows.)
    canvas.save();
    canvas.clipRect(skyRect);
    paintIsoGrid(canvas, Size(w, skyHeight), grid);
    canvas.restore();
  }

  /// The land, under a sky [skyHeight] tall, or with none (null): then
  /// all of it as it lies far below the sky.
  void _paintLand(Canvas canvas, Size size, double? skyHeight) {
    final w = size.width;
    final h = size.height;

    // The isometric grid: a cell's x runs down to the right, its y down
    // to the left, its height straight up (each at 30 degrees, as in
    // the icon). The grid's own cell, so the land's feet are its lines.
    const cell = isoCell;
    final across = isoCellAcross;
    final land = (skyHeight ?? 0) - clearTop;
    // The field begins just under the greeting, dissolving into the sky
    // at its far edge; with no sky, at the top.
    final far = skyHeight == null ? 0.0 : clearTop + land * 0.3;
    final near = skyHeight == null ? 1.0 : skyHeight - land * 0.2;
    // The field's center on a corner of the grid: across, the corner
    // nearest the middle; down, the nearest one in that column (corners
    // in column n lie 8 n down from the lines' start, every cell).
    final column = (w / 2 / across).round();
    final wanted = far - cell * 3.75;
    final offsetInColumn = (column * cell / 2) % cell;
    final down =
        ((wanted - offsetInColumn) / cell).round() * cell + offsetInColumn;
    final origin = Offset(column * across, down);
    Offset at(double x, double y, double z) => Offset(
      origin.dx + (x - y) * across,
      origin.dy + (x + y) * 0.5 * cell - z * cell,
    );

    final haze = palette.sky[1];
    // One paint for every face, its color set before each.
    final facePaint = Paint();
    // Row by row from the back (s = x + y) to the front, so nearer blocks
    // are drawn over farther ones; along a row, every cell in view.
    final firstRow = ((far - origin.dy) / (cell / 2)).floor() - 2;
    final lastRow = ((h - origin.dy) / (cell / 2)).ceil() + 8;
    final firstColumn = (-origin.dx / across).floor() - 2;
    final lastColumn = ((w - origin.dx) / across).ceil() + 2;
    for (var s = firstRow; s <= lastRow; s++) {
      for (var d = firstColumn; d <= lastColumn; d++) {
        if ((s + d).isOdd) {
          continue;
        }
        final x = ((s + d) ~/ 2).toDouble();
        final y = ((s - d) ~/ 2).toDouble();
        final foot = at(x + 0.5, y + 0.5, 0);
        if (foot.dy < far - cell) {
          continue;
        }
        // How far below the sky's foot: with no sky, far below.
        final below = skyHeight == null
            ? _farBelow
            : max(0.0, foot.dy - (skyHeight - 40));
        final height = _heightAt(x.toInt(), y.toInt(), foot.dx / w, below);
        if (height <= 0.02) {
          continue;
        }
        // Farther blocks take on the sky's color, as distance does;
        // blocks below the sky sink into the page's color, so the
        // content over them stays easy to read.
        final depth = ((foot.dy - far) / (near - far)).clamp(0.0, 1.0);
        final toSky = skyHeight == null ? 0.0 : max(0.0, 0.8 - 0.9 * depth);
        final toPage = ((below - 10) / 90).clamp(0.0, 1.0) * 0.82;
        Paint paint(Color color) => facePaint
          ..color = Color.lerp(Color.lerp(color, haze, toSky)!, page, toPage)!;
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
    }
  }

  /// The height of cell (i, j), whose foot is at [across] (0 at the
  /// left edge, 1 at the right), [below] the sky's foot: broad
  /// plateaus, a step higher toward the right, their edges wandering
  /// with the day's seed, with holes and the odd higher block here and
  /// there. Below the sky the land sinks: the lowest slab thins away into
  /// the bare grid, and the plateaus draw back to the right.
  double _heightAt(int i, int j, double across, double below) {
    final wobble = Random(seed * 31 + (i ~/ 3) * 7919 + (j ~/ 3) * 104729)
        .nextDouble();
    // A finer pattern over the plateaus, in patches of two by two cells
    // and single cells: holes down to the bare grid, and the odd block
    // a step higher, so the land is not too even.
    final patch = Random(seed * 17 + (i ~/ 2) * 6151 + (j ~/ 2) * 92821)
        .nextDouble();
    final single = Random(seed * 13 + i * 3571 + j * 49157).nextDouble();
    if (patch < 0.1 || single < 0.04) {
      return 0;
    }
    final recede = min(2.6, below / 160);
    var level = (across * 4 + (wobble - 0.5) * 1.8 - recede).floor();
    if (single > 0.94 && level >= 0) {
      level += 1;
    }
    if (level >= 1) {
      return _baseHeight + _stepHeight * level;
    }
    // The lowest slab, thinning to nothing below the sky.
    return _baseHeight * (1 - (below / 120).clamp(0.0, 1.0));
  }

  // The palette's sky is a new list each time, so it is compared color
  // by color: otherwise the land, thousands of shapes, would be drawn
  // again on every rebuild.
  @override
  bool shouldRepaint(IsoLandPainter old) =>
      !listEquals(old.palette.sky, palette.sky) ||
      old.palette.top != palette.top ||
      old.palette.front != palette.front ||
      old.palette.side != palette.side ||
      old.page != page ||
      old.grid != grid ||
      old.skyHeight != skyHeight ||
      old.clearTop != clearTop ||
      old.seed != seed;
}
