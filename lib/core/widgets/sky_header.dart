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
/// one day. It is alive: every few seconds a ripple spreads out from a
/// random spot in the land under the sky, as on water, lifting the
/// blocks it passes a little and setting them down where they were (see
/// [landscapeMoves]). Its colors come from the
/// primary and secondary colors (see `iso_palette.dart`), so it changes
/// with them.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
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

/// Whether ripples spread through the landscape: the "Moving landscape"
/// setting, set by `main.dart`. Off, the land stays still and costs
/// nothing after it is drawn, for slower phones.
bool landscapeMoves = true;

/// Keeps the landscape still whatever the setting: for tests, which
/// should not wait for ripples.
@visibleForTesting
bool landscapeAlwaysStill = false;

/// How long a ripple spreads before it has died away.
const Duration _rippleDuration = Duration(milliseconds: 4500);

/// How often a ripple sets off: one every 8 seconds, the land calm
/// between the end of one and the start of the next.
const Duration _rippleEvery = Duration(seconds: 8);

/// How soon after the page appears the first ripple sets off.
const Duration _firstRipple = Duration(milliseconds: 1500);

class _SkyHeaderState extends State<SkyHeader>
    with SingleTickerProviderStateMixin {
  /// The ripple now spreading, or null while the land is calm. Between
  /// ripples nothing is drawn, so no frames are made.
  final ValueNotifier<Ripple?> _ripple = ValueNotifier(null);

  /// Spreads the ripple, smoothly, at the screen's own frame rate.
  late final AnimationController _spread =
      AnimationController(vsync: this, duration: _rippleDuration)
        ..addListener(_spreadOn)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _ripple.value = null;
            _waitForNext(_rippleEvery - _rippleDuration);
          }
        });

  /// Where the ripple sets off: across the screen (0 to 1), and down
  /// the land under the sky (0 at its back, 1 at the sky's foot).
  ({double across, double down}) _from = (across: 0.5, down: 0.5);

  /// Picks where each ripple sets off.
  final Random _random = Random();

  /// Sets the next ripple off.
  Timer? _next;

  @override
  void initState() {
    super.initState();
    _waitForNext(_firstRipple);
  }

  void _waitForNext(Duration wait) {
    _next?.cancel();
    _next = Timer(wait, _setOff);
  }

  /// Whether ripples can be seen: the setting is on, the phone's
  /// "remove animations" is off, the app is in front, and this page is
  /// the one shown (not a tab kept hidden, nor a page under another).
  bool get _canMove {
    final app = WidgetsBinding.instance.lifecycleState;
    return landscapeMoves &&
        !landscapeAlwaysStill &&
        (app == null || app == AppLifecycleState.resumed) &&
        TickerMode.valuesOf(context).enabled &&
        Visibility.of(context) &&
        !MediaQuery.disableAnimationsOf(context);
  }

  /// Sets a ripple off from a random spot, if it can be seen; if not,
  /// the land stays calm until the next one.
  void _setOff() {
    if (!mounted) {
      return;
    }
    if (_canMove) {
      _from = (
        across: 0.1 + 0.8 * _random.nextDouble(),
        down: _random.nextDouble(),
      );
      _spread.forward(from: 0);
    } else {
      _waitForNext(_rippleEvery);
    }
  }

  void _spreadOn() => _ripple.value = (
    across: _from.across,
    down: _from.down,
    seconds: _spread.value * _rippleDuration.inMicroseconds / 1e6,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden mid-ripple (another tab, another page): the land calms at
    // once, and no more frames are made for it.
    if (_spread.isAnimating && !_canMove) {
      _spread.stop();
      _ripple.value = null;
      _waitForNext(_rippleEvery);
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _spread.dispose();
    _ripple.dispose();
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
          // scrolls or redraws, nor as a ripple spreads.
          RepaintBoundary(child: CustomPaint(painter: land)),
          // The ripple on a layer of its own over the land: each frame
          // draws only the land around its rings.
          RepaintBoundary(
            child: CustomPaint(
              painter: IsoRipplePainter(land: land, ripple: _ripple),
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

/// How high a ripple's first ring lifts the blocks, in cells.
const double _rippleHeight = 0.45;

/// How fast a ripple spreads, in cells a second.
const double _rippleSpeed = 7;

/// A ripple's rings, as (how far behind the first, in cells; how high,
/// as a part of [_rippleHeight]): each smaller than the one before, as
/// on water.
const List<(double, double)> _rippleRings = [(0, 1), (2.6, 0.55), (5.2, 0.25)];

/// Half a ring's width, in cells.
const double _ringWidth = 1.3;

/// How far below the sky's foot a ripple reaches, fading out, so it
/// never moves under the page's content.
const double _rippleDepth = 120;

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
  /// [lift] (in cells) at its middle (x, y on the field) and how far it
  /// lies below the sky's foot.
  void _paintBlocks(
    Canvas canvas,
    _Field field, {
    required int firstRow,
    required int lastRow,
    required int firstColumn,
    required int lastColumn,
    double Function(double x, double y, double below)? lift,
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
          height += lift(x + 0.5, y + 0.5, below);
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

  /// Draws [ripple]: rings spreading out from where it set off, lifting
  /// the blocks they pass and setting them down where they were, ever
  /// fainter as they grow. Only the land around the rings is drawn, over
  /// the still land drawn by [paint]. Lifting a block only makes it
  /// taller, so that land, drawn in full and in order, covers the still
  /// land beneath it exactly.
  void paintRipple(Canvas canvas, Size size, Ripple ripple) {
    final skyHeight = this.skyHeight;
    if (skyHeight == null) {
      return;
    }
    final t = ripple.seconds / (_rippleDuration.inMicroseconds / 1e6);
    // Rising gently at first, so it never starts with a jump, then
    // dying away as it spreads.
    final rise = min(1.0, t * 8);
    final strength =
        rise * rise * (3 - 2 * rise) * pow(1 - min(1.0, t), 1.5).toDouble();
    if (strength <= 0) {
      return;
    }
    final field = _Field(size, skyHeight, clearTop);
    final origin = field.origin;
    final skyFoot = skyHeight - 40;
    final bottom = skyFoot + _rippleDepth;
    // Where it set off, on the page and then on the field.
    final from = Offset(
      ripple.across * size.width,
      field.far + isoCell + (skyFoot - field.far - isoCell) * ripple.down,
    );
    final across = (from.dx - origin.dx) / isoCellAcross;
    final down = (from.dy - origin.dy) / (isoCell / 2);
    final centerX = (across + down) / 2;
    final centerY = (down - across) / 2;
    final radius = _rippleSpeed * ripple.seconds;
    // The rings lie within this many cells of where it set off: on the
    // page an ellipse, as wide as sqrt(2) of that across and half as
    // tall, with blocks standing up to a few cells above it.
    final reach = radius + _ringWidth;
    final area = Rect.fromLTRB(
      from.dx - reach * sqrt2 * isoCellAcross - isoCellAcross,
      from.dy - reach * sqrt2 * isoCell / 2 - 4 * isoCell,
      from.dx + reach * sqrt2 * isoCellAcross + isoCellAcross,
      from.dy + reach * sqrt2 * isoCell / 2 + isoCell,
    ).intersect(Rect.fromLTRB(0, 0, size.width, bottom));
    if (area.isEmpty) {
      return;
    }
    // A hard edge: a soft one would blend this land with the still land
    // under it into a faint line. Around the rings the land is still, so
    // the edge does not show.
    canvas.clipRect(area, doAntiAlias: false);
    _paintBlocks(
      canvas,
      field,
      firstRow: max(
        field.firstRow,
        ((area.top - origin.dy) / (isoCell / 2)).floor() - 2,
      ),
      // Blocks standing lower down reach up into the area too.
      lastRow: ((area.bottom - origin.dy) / (isoCell / 2)).ceil() + 8,
      firstColumn: ((area.left - origin.dx) / isoCellAcross).floor() - 1,
      lastColumn: ((area.right - origin.dx) / isoCellAcross).ceil() + 1,
      lift: (x, y, below) {
        if (below >= _rippleDepth) {
          return 0;
        }
        final distance = sqrt(
          (x - centerX) * (x - centerX) + (y - centerY) * (y - centerY),
        );
        var swell = 0.0;
        for (final (behind, height) in _rippleRings) {
          final off = (radius - behind - distance) / _ringWidth;
          if (off.abs() < 1) {
            swell += height * pow(cos(off * pi / 2), 2);
          }
        }
        return _rippleHeight * strength * swell * (1 - below / _rippleDepth);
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

/// A ripple: where it set off, across the screen (0 to 1) and down the
/// land under the sky (0 to 1), and how many [seconds] it has spread.
typedef Ripple = ({double across, double down, double seconds});

/// Draws [land]'s ripple (see [IsoLandPainter.paintRipple]) each time
/// [ripple] spreads on; nothing while it is null.
class IsoRipplePainter extends CustomPainter {
  /// Creates the painter.
  IsoRipplePainter({required this.land, required this.ripple})
    : super(repaint: ripple);

  /// The land the ripple spreads through.
  final IsoLandPainter land;

  /// The ripple now spreading, or null while the land is calm.
  final ValueListenable<Ripple?> ripple;

  @override
  void paint(Canvas canvas, Size size) {
    final now = ripple.value;
    if (now != null) {
      land.paintRipple(canvas, size, now);
    }
  }

  @override
  bool shouldRepaint(IsoRipplePainter old) =>
      old.ripple != ripple || land.shouldRepaint(old.land);
}
