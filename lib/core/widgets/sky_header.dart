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
/// one day. Now and then a wave rolls across it from left to right,
/// lifting the blocks under the sky a little as it passes (see
/// [landscapeMoves]). Its colors come from the primary and secondary colors (see
/// `iso_palette.dart`), so it changes with them.
library;

import 'dart:async';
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
class SkyHeader extends StatefulWidget {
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
  State<SkyHeader> createState() => _SkyHeaderState();
}

/// Whether waves roll across the landscape: the "Moving landscape"
/// setting, set by `main.dart`. Off, the land stays still and costs
/// nothing after it is drawn, for slower phones.
bool landscapeMoves = true;

/// How long one wave takes to cross the screen.
const Duration _waveDuration = Duration(milliseconds: 2600);

/// The still time between two waves.
const Duration _waveGap = Duration(seconds: 10);

class _SkyHeaderState extends State<SkyHeader>
    with SingleTickerProviderStateMixin {
  /// The wave's progress across the screen, 0 to 1. Still (and drawing
  /// nothing) between waves, so no frames are made then.
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: _waveDuration,
  );

  /// Starts the next wave after the gap.
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _wave.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _wave.value = 0;
        _waitForNextWave();
      }
    });
    _waitForNextWave();
  }

  void _waitForNextWave() {
    _next?.cancel();
    _next = Timer(_waveGap, _startWave);
  }

  /// Rolls a wave, but only when it can be seen: the setting is on, the
  /// phone's "remove animations" is off, and this page is the one shown
  /// (not a tab kept hidden, nor a page under another).
  void _startWave() {
    if (!mounted) {
      return;
    }
    final seen = TickerMode.valuesOf(context).enabled && Visibility.of(context);
    if (landscapeMoves && seen && !MediaQuery.disableAnimationsOf(context)) {
      _wave.forward(from: 0);
    } else {
      _waitForNextWave();
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iso = IsoPalette.of(context);
    final land = IsoLandPainter(
      palette: iso.sky(widget.phase),
      page: iso.voidColor,
      grid: iso.grid,
      skyHeight: widget.skyHeight,
      clearTop: widget.clearTop,
      seed: widget.seed,
    );
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Its own layer: the terraces are thousands of shapes, and are
          // only drawn again when they change, not whenever the page
          // scrolls or redraws, nor while a wave passes.
          RepaintBoundary(child: CustomPaint(painter: land)),
          // The wave on a layer of its own over the land: each frame
          // draws only the narrow strip under its crest.
          RepaintBoundary(
            child: CustomPaint(
              painter: IsoWavePainter(land: land, wave: _wave),
            ),
          ),
        ],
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

/// How high a wave lifts the blocks under its crest, in cells.
const double _waveHeight = 0.35;

/// Half a wave's width, as a part of the screen's width.
const double _waveWidth = 0.14;

/// How far below the sky's foot a wave reaches, fading out.
const double _waveDepth = 120;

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
    final field = _Field(size, skyHeight, clearTop);
    _paintBlocks(
      canvas,
      field,
      firstRow: field.firstRow,
      lastRow: field.lastRow,
      firstColumn: field.firstColumn,
      lastColumn: field.lastColumn,
    );
  }

  /// Draws the blocks of [field] in the given rows (s = x + y, from the
  /// back) and columns (d = x - y, from the left), each raised by
  /// [lift] (in cells) at its foot's place across (0 to 1) and how far
  /// it lies below the sky's foot.
  void _paintBlocks(
    Canvas canvas,
    _Field field, {
    required int firstRow,
    required int lastRow,
    required int firstColumn,
    required int lastColumn,
    double Function(double across, double below)? lift,
  }) {
    final skyHeight = field.skyHeight;
    final w = field.size.width;
    final at = field.at;
    final haze = palette.sky[1];
    // One paint for every face, its color set before each.
    final facePaint = Paint();
    // Row by row from the back to the front, so nearer blocks are drawn
    // over farther ones; along a row, every cell asked for.
    for (var s = firstRow; s <= lastRow; s++) {
      for (var d = firstColumn; d <= lastColumn; d++) {
        if ((s + d).isOdd) {
          continue;
        }
        final x = ((s + d) ~/ 2).toDouble();
        final y = ((s - d) ~/ 2).toDouble();
        final foot = at(x + 0.5, y + 0.5, 0);
        if (foot.dy < field.far - isoCell) {
          continue;
        }
        // How far below the sky's foot: with no sky, far below.
        final below = skyHeight == null
            ? _farBelow
            : max(0.0, foot.dy - (skyHeight - 40));
        final across = foot.dx / w;
        var height = _heightAt(x.toInt(), y.toInt(), across, below);
        if (height <= 0.02) {
          continue;
        }
        if (lift != null) {
          height += lift(across, below);
        }
        // Farther blocks take on the sky's color, as distance does;
        // blocks below the sky sink into the page's color, so the
        // content over them stays easy to read.
        final depth = ((foot.dy - field.far) / (field.near - field.far)).clamp(
          0.0,
          1.0,
        );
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

  /// Draws a wave [progress] (0 to 1) of the way across: only the strip
  /// under its crest, with the blocks there raised, over the still land
  /// drawn by [paint]. Raising a block only makes it taller, so the
  /// strip, drawn in full and in order, covers the still land beneath
  /// it exactly; outside the strip the wave is flat, as the land is.
  void paintWave(Canvas canvas, Size size, double progress) {
    final skyHeight = this.skyHeight;
    if (skyHeight == null || progress <= 0 || progress >= 1) {
      return;
    }
    final field = _Field(size, skyHeight, clearTop);
    final crest = -_waveWidth + progress * (1 + 2 * _waveWidth);
    final left = (crest - _waveWidth) * size.width;
    final right = (crest + _waveWidth) * size.width;
    // The wave fades out [_waveDepth] below the sky's foot, so it never
    // moves under the page's content.
    final bottom = skyHeight - 40 + _waveDepth;
    // A hard edge: a soft one would blend the strip with the land under
    // it into a faint line. At the edges the wave is flat, so it does not
    // show.
    canvas.clipRect(Rect.fromLTRB(left, 0, right, bottom), doAntiAlias: false);
    final origin = field.origin;
    _paintBlocks(
      canvas,
      field,
      firstRow: field.firstRow,
      // Blocks standing lower down reach up into the strip too.
      lastRow: ((bottom - origin.dy) / (isoCell / 2)).ceil() + 8,
      firstColumn: ((left - origin.dx) / isoCellAcross).floor() - 1,
      lastColumn: ((right - origin.dx) / isoCellAcross).ceil() + 1,
      lift: (across, below) {
        final distance = (across - crest) / _waveWidth;
        if (distance.abs() >= 1 || below >= _waveDepth) {
          return 0;
        }
        final swell = pow(cos(distance * pi / 2), 2).toDouble();
        return _waveHeight * swell * (1 - below / _waveDepth);
      },
    );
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

/// The isometric field of land on a page of [size]: where its cells
/// stand and which of them are in view. A cell's x runs down to the
/// right, its y down to the left, its height straight up (each at 30
/// degrees, as in the icon), on the page grid's own cells, so the land's
/// feet are its lines.
class _Field {
  _Field(this.size, this.skyHeight, double clearTop) {
    const cell = isoCell;
    final across = isoCellAcross;
    final w = size.width;
    final land = (skyHeight ?? 0) - clearTop;
    // The field begins just under the greeting, dissolving into the sky
    // at its far edge; with no sky, at the top.
    far = skyHeight == null ? 0.0 : clearTop + land * 0.3;
    near = skyHeight == null ? 1.0 : skyHeight! - land * 0.2;
    // The field's center on a corner of the grid: across, the corner
    // nearest the middle; down, the nearest one in that column (corners
    // in column n lie 8 n down from the lines' start, every cell).
    final column = (w / 2 / across).round();
    final wanted = far - cell * 3.75;
    final offsetInColumn = (column * cell / 2) % cell;
    final down =
        ((wanted - offsetInColumn) / cell).round() * cell + offsetInColumn;
    origin = Offset(column * across, down);
    firstRow = ((far - origin.dy) / (cell / 2)).floor() - 2;
    lastRow = ((size.height - origin.dy) / (cell / 2)).ceil() + 8;
    firstColumn = (-origin.dx / across).floor() - 2;
    lastColumn = ((w - origin.dx) / across).ceil() + 2;
  }

  /// The page's size.
  final Size size;

  /// How far down the sky reaches, or null for no sky.
  final double? skyHeight;

  /// Where the field begins at the back, and where it is nearest.
  late final double far, near;

  /// Where cell (0, 0) stands on the page.
  late final Offset origin;

  /// The rows (s = x + y) and columns (d = x - y) in view.
  late final int firstRow, lastRow, firstColumn, lastColumn;

  /// The point on the page of field point ([x], [y]) at height [z].
  Offset at(double x, double y, double z) => Offset(
    origin.dx + (x - y) * isoCellAcross,
    origin.dy + (x + y) * 0.5 * isoCell - z * isoCell,
  );
}

/// Draws the wave of [wave] over [land] (see [IsoLandPainter.paintWave]),
/// again on each frame while it rolls.
class IsoWavePainter extends CustomPainter {
  /// Creates the painter.
  IsoWavePainter({required this.land, required this.wave})
    : super(repaint: wave);

  /// The land the wave rolls over.
  final IsoLandPainter land;

  /// The wave's progress, 0 to 1.
  final Animation<double> wave;

  @override
  void paint(Canvas canvas, Size size) =>
      land.paintWave(canvas, size, wave.value);

  @override
  bool shouldRepaint(IsoWavePainter old) =>
      old.wave != wave || land.shouldRepaint(old.land);
}
