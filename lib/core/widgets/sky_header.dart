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
import 'dart:typed_data';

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

/// How long a ripple lasts: long enough for the fall to cross a phone's
/// screen from side to side and the last blocks to settle (30 cells at
/// 4 a second, then 3.6 seconds).
const Duration _rippleDuration = Duration(milliseconds: 12000);

/// How often a ripple sets off: one every 15 seconds, the land calm
/// between the end of one and the start of the next.
const Duration _rippleEvery = Duration(seconds: 15);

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
        // In the nearer half of the land, where it shows clearly.
        down: 0.5 + 0.5 * _random.nextDouble(),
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

/// How far each block falls, in cells.
const double _rippleHeight = 0.55;

/// How fast the fall passes from block to block, in cells a second: a
/// block starts falling this long after the one a cell nearer the
/// struck block, as dominoes do.
const double _rippleSpeed = 4;

/// How long a block takes to fall and come back up to where it was.
const double _fallSeconds = 1.2;

/// How far a block bobs up past where it was, as a part of its fall.
const double _bob = 0.25;

/// How long after it starts falling a block is still enough to be left
/// alone: its bob has died down to nothing to see.
const double _settleSeconds = 3.6;

/// How far below the sky's foot a ripple reaches, fading out, so it
/// never moves under the page's content.
const double _rippleDepth = 120;

/// A lift smaller than this (in cells, a fraction of a pixel) is left
/// out, so the ring's faint edges cost nothing.
const double _leastLift = 0.01;

/// The side of the squares the page is split into for a ripple's
/// frame: only the squares its ring touches are drawn again.
const double _tile = 48;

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
    canvas.drawRect(skyRect, _skyPaint(size));
    // The page's grid, carried on up into the sky: the plane the land
    // stands on. (Below the sky, the page's own grid shows.)
    canvas.save();
    canvas.clipRect(skyRect);
    paintIsoGrid(canvas, Size(w, skyHeight), grid);
    canvas.restore();
  }

  /// The paint of the sky on a page of [size]: its colors from top to
  /// foot, turning into the page's. Made once for each landscape.
  Paint _skyPaint(Size size) {
    final land = _landFor(size);
    return land.skyPaint ??= Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          palette.sky[0],
          palette.sky[1],
          Color.lerp(palette.sky[2], page, 0.5)!,
          page,
        ],
        // The top half keeps the first two colors, where the white text
        // sits (see sky_contrast_test.dart); then the horizon.
        stops: const [0, 0.55, 0.85, 1],
      ).createShader(Rect.fromLTRB(0, 0, size.width, skyHeight!));
  }

  /// The land, under a sky [skyHeight] tall, or with none (null): then
  /// all of it as it lies far below the sky.
  void _paintLand(Canvas canvas, Size size, double? skyHeight) {
    final land = _landFor(size);
    final path = Path();
    final paint = Paint();
    for (final row in land.rows) {
      for (final block in row) {
        _drawBlock(canvas, path, paint, block, block.height);
      }
    }
  }

  /// The land's blocks on a page of [size], worked out once and kept:
  /// a ripple draws some of them again on every frame, and Home and the
  /// tabs share one landscape.
  _Land _landFor(Size size) {
    final key = (
      size,
      palette.sky[1],
      palette.top,
      palette.front,
      palette.side,
      page,
      skyHeight,
      clearTop,
      seed,
    );
    final kept = _lands[key];
    if (kept != null) {
      return kept;
    }
    // Only a few kept: one for each size of page in use.
    if (_lands.length >= 4) {
      _lands.remove(_lands.keys.first);
    }
    return _lands[key] = _makeLand(_Field(size, skyHeight, clearTop));
  }

  /// Works out every block of [field] that stands above the grid, row by
  /// row from the back, each row from the left.
  _Land _makeLand(_Field field) {
    final skyHeight = field.skyHeight;
    final haze = palette.sky[1];
    final rows = <List<_Block>>[];
    var count = 0;
    // Row by row from the back (s = x + y) to the front, so nearer blocks
    // are drawn over farther ones; along a row (d = x - y), every cell
    // in view.
    for (var s = field.firstRow; s <= field.lastRow; s++) {
      final row = <_Block>[];
      for (var d = field.firstColumn; d <= field.lastColumn; d++) {
        if ((s + d).isOdd) {
          continue;
        }
        final x = (s + d) ~/ 2;
        final y = (s - d) ~/ 2;
        final foot = field.at(x + 0.5, y + 0.5, 0);
        if (foot.dy < field.far - isoCell) {
          continue;
        }
        // How far below the sky's foot: with no sky, far below.
        final below = skyHeight == null
            ? _farBelow
            : max(0.0, foot.dy - (skyHeight - 40));
        final height = _heightAt(x, y, foot.dx / field.size.width, below);
        if (height <= 0.02) {
          continue;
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
        Color shade(Color color) =>
            Color.lerp(Color.lerp(color, haze, toSky)!, page, toPage)!;
        row.add(
          _Block(
            index: count++,
            column: d,
            x: x + 0.5,
            y: y + 0.5,
            // The block's front corner on the ground.
            corner: field.at(x + 1.0, y + 1.0, 0),
            height: height,
            below: below,
            side: shade(palette.side),
            front: shade(palette.front),
            top: shade(palette.top),
          ),
        );
      }
      rows.add(row);
    }
    return _Land(field, rows, count);
  }

  /// Draws [block] [height] cells tall: its right side, its front, then
  /// its top, with [path] and [paint] used again for every face, so a
  /// frame makes nothing new.
  static void _drawBlock(
    Canvas canvas,
    Path path,
    Paint paint,
    _Block block,
    double height,
  ) {
    const cell = isoCell;
    final across = isoCellAcross;
    // The ground corners around the front one (c): left (l), back (b),
    // right (r); and the same raised to the block's height.
    final cx = block.corner.dx;
    final cy = block.corner.dy;
    final up = height * cell;
    final lx = cx - across, ly = cy - cell / 2;
    final rx = cx + across, ry = cy - cell / 2;
    final by = cy - cell;
    canvas
      ..drawPath(
        path
          ..reset()
          ..moveTo(rx, ry)
          ..lineTo(cx, cy)
          ..lineTo(cx, cy - up)
          ..lineTo(rx, ry - up)
          ..close(),
        paint..color = block.side,
      )
      ..drawPath(
        path
          ..reset()
          ..moveTo(lx, ly)
          ..lineTo(cx, cy)
          ..lineTo(cx, cy - up)
          ..lineTo(lx, ly - up)
          ..close(),
        paint..color = block.front,
      )
      ..drawPath(
        path
          ..reset()
          ..moveTo(cx, by - up)
          ..lineTo(rx, ry - up)
          ..lineTo(cx, cy - up)
          ..lineTo(lx, ly - up)
          ..close(),
        paint..color = block.top,
      );
  }

  /// Draws [ripple], as dominoes fall: the struck block falls, and each
  /// block a little later the farther it is from it, so the fall seems
  /// to pull each block's neighbors down after it, out across the whole
  /// screen without losing strength. Every block makes the same fall, at
  /// the same speed, and bobs a little on the way back up before it
  /// settles where it was.
  ///
  /// Only the squares of the page ([_tile] wide) that the moved blocks
  /// touch are drawn again, over the still land drawn by [paint]: first
  /// what lies behind the land there (the sky, or the page, and the
  /// grid), for a sunk block shows what it hid; then every block there,
  /// from the back. Outside them the land is still, as drawn.
  void paintRipple(Canvas canvas, Size size, Ripple ripple) {
    final skyHeight = this.skyHeight;
    if (skyHeight == null) {
      return;
    }
    final seconds = ripple.seconds;
    // The blocks moving now: those the fall has reached but which have
    // not settled yet, between [inner] and [outer] cells out.
    final outer = _rippleSpeed * seconds;
    final inner = max(0.0, _rippleSpeed * (seconds - _settleSeconds));
    if (inner >= outer) {
      return;
    }
    // At full strength all the way: only on a screen too wide for it to
    // cross in time does it fade, in its last second.
    final ending =
        1 - _smooth(seconds - (_rippleDuration.inMicroseconds / 1e6 - 1));
    final land = _landFor(size);
    final field = land.field;
    final origin = field.origin;
    final skyFoot = skyHeight - 40;
    final bottom = skyFoot + _rippleDepth;
    final struck = _struckBlock(land, ripple, skyFoot);
    if (struck == null) {
      return;
    }
    // Where it fell, on the field and on the page.
    final centerX = struck.x;
    final centerY = struck.y;
    final fromX = struck.corner.dx;
    final fromY = struck.corner.dy - isoCell / 2;

    // The moved blocks: those under the dip, in the
    // rows and columns of the ellipse it makes on the page.
    final reach = outer * sqrt2 + 1;
    final firstRow = ((fromY - reach * isoCell / 2 - origin.dy) / (isoCell / 2))
        .floor();
    final lastRow =
        ((min(fromY + reach * isoCell / 2, bottom) - origin.dy) / (isoCell / 2))
            .ceil();
    final firstColumn = ((fromX - origin.dx) / isoCellAcross - reach).floor();
    final lastColumn = ((fromX - origin.dx) / isoCellAcross + reach).ceil();
    final lifts = land.lifts;
    final lifted = land.lifted..clear();
    final columns = (size.width / _tile).ceil();
    final tileRows = (bottom / _tile).ceil();
    final touched = land.tilesFor(columns * tileRows);
    for (
      var r = max(0, firstRow - field.firstRow);
      r <= min(land.rows.length - 1, lastRow - field.firstRow);
      r++
    ) {
      for (final block in land.rows[r]) {
        if (block.column < firstColumn || block.column > lastColumn) {
          continue;
        }
        if (block.below >= _rippleDepth) {
          continue;
        }
        final dx = block.x - centerX;
        final dy = block.y - centerY;
        final distanceSquared = dx * dx + dy * dy;
        if (distanceSquared < inner * inner ||
            distanceSquared >= outer * outer) {
          continue;
        }
        // Each block makes the same fall, starting as late as it is far
        // from the struck block; fainter near the end of the reach.
        final distance = sqrt(distanceSquared);
        final lift =
            -_rippleHeight *
            ending *
            _fall(seconds - distance / _rippleSpeed) *
            (1 - block.below / _rippleDepth);
        if (lift.abs() < _leastLift) {
          continue;
        }
        lifts[block.index] = lift;
        lifted.add(block);
        // The squares its shape covers, raised or as it was.
        final c = block.corner;
        final top = c.dy - isoCell * (1 + block.height + max(0.0, lift));
        final left = max(0, ((c.dx - isoCellAcross) / _tile).floor());
        final right = min(
          columns - 1,
          ((c.dx + isoCellAcross) / _tile).floor(),
        );
        final high = max(0, (top / _tile).floor());
        final low = min(tileRows - 1, (c.dy / _tile).floor());
        for (var ty = high; ty <= low; ty++) {
          for (var tx = left; tx <= right; tx++) {
            touched[ty * columns + tx] = 1;
          }
        }
      }
    }
    if (lifted.isEmpty) {
      return;
    }

    // Each column of squares, in runs of touched ones one above another.
    final runs = <Rect>[];
    for (var tx = 0; tx < columns; tx++) {
      var ty = 0;
      while (ty < tileRows) {
        if (touched[ty * columns + tx] == 0) {
          ty++;
          continue;
        }
        final start = ty;
        while (ty < tileRows && touched[ty * columns + tx] == 1) {
          ty++;
        }
        runs.add(
          Rect.fromLTRB(
            tx * _tile,
            start * _tile,
            min(size.width, (tx + 1) * _tile),
            min(bottom, ty * _tile),
          ),
        );
      }
    }

    final skyPaint = _skyPaint(size);
    final pagePaint = Paint()..color = page;
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    // Each run, inside one rectangle, so what is behind the land and the
    // blocks over it are cut to exactly the same edge: first the sky, the
    // page below it and the grid over both (the page below the sky is
    // the void's, whose grid lines up with this one), then every block
    // in it, moved or not, from the back.
    final path = Path();
    final paint = Paint();
    // Blocks standing this many rows (of half a cell) below a run still
    // reach up into it: the tallest block, raised, and its foot.
    final reachUp = ((land.tallest + _rippleHeight + 1) * 2).ceil() + 1;
    for (final run in runs) {
      // A block's front corner lies two rows (of half a cell) below its
      // row, so blocks of the two rows above reach down into the run.
      final runFirstRow = ((run.top - origin.dy) / (isoCell / 2)).floor() - 2;
      final runLastRow =
          ((run.bottom - origin.dy) / (isoCell / 2)).ceil() + reachUp;
      final runFirstColumn =
          ((run.left - origin.dx) / isoCellAcross).floor() - 1;
      final runLastColumn =
          ((run.right - origin.dx) / isoCellAcross).ceil() + 1;
      canvas
        ..save()
        // A hard edge: a soft one would blend with the still land under
        // it into a faint line.
        ..clipRect(run, doAntiAlias: false)
        ..drawRect(Rect.fromLTRB(0, 0, size.width, skyHeight), skyPaint)
        ..drawRect(Rect.fromLTRB(0, skyHeight, size.width, bottom), pagePaint);
      _paintGridIn(canvas, run, gridPaint);
      for (
        var r = max(0, runFirstRow - field.firstRow);
        r <= min(land.rows.length - 1, runLastRow - field.firstRow);
        r++
      ) {
        for (final block in land.rows[r]) {
          if (block.column < runFirstColumn) {
            continue;
          }
          if (block.column > runLastColumn) {
            break;
          }
          _drawBlock(
            canvas,
            path,
            paint,
            block,
            // Sunk at most to the grid: then only its top shows, flat.
            max(0.0, block.height + lifts[block.index]),
          );
        }
      }
      canvas.restore();
    }
    // Ready for the next frame.
    for (final block in lifted) {
      lifts[block.index] = 0;
    }
    touched.fillRange(0, touched.length, 0);
  }

  /// Draws the lines of the grid (see [paintIsoGrid]) that cross [area]:
  /// the same lines, each only across [area] (and a little beyond, for
  /// the clip to cut).
  static void _paintGridIn(Canvas canvas, Rect area, Paint paint) {
    final slope = tan(pi / 6);
    final left = area.left - 2;
    final right = area.right + 2;
    // Lines falling to the right, y = c + x slope, and rising, y = c - x
    // slope, a cell apart: those whose c puts them inside [area].
    for (
      var c = ((area.top - right * slope) / isoCell).floor() * isoCell;
      c <= area.bottom - left * slope;
      c += isoCell
    ) {
      canvas.drawLine(
        Offset(left, c + left * slope),
        Offset(right, c + right * slope),
        paint,
      );
    }
    for (
      var c = ((area.top + left * slope) / isoCell).floor() * isoCell;
      c <= area.bottom + right * slope;
      c += isoCell
    ) {
      canvas.drawLine(
        Offset(left, c - left * slope),
        Offset(right, c - right * slope),
        paint,
      );
    }
  }

  /// The block [ripple] strikes: the one standing nearest where it
  /// falls, among those under the sky ([skyFoot]) tall enough for its
  /// pressing down to show. The same for every frame of the ripple.
  _Block? _struckBlock(_Land land, Ripple ripple, double skyFoot) {
    // Found once for each ripple, not on every frame.
    final key = (ripple.across, ripple.down);
    if (land.struck?.$1 == key) {
      return land.struck!.$2;
    }
    final field = land.field;
    final x = ripple.across * field.size.width;
    final y =
        field.far + isoCell + (skyFoot - field.far - isoCell) * ripple.down;
    _Block? nearest;
    var best = double.infinity;
    for (final row in land.rows) {
      for (final block in row) {
        if (block.height < 0.5 || block.below > 0) {
          continue;
        }
        final dx = block.corner.dx - x;
        final dy = block.corner.dy - isoCell / 2 - y;
        final distance = dx * dx + dy * dy;
        if (distance < best) {
          best = distance;
          nearest = block;
        }
      }
    }
    land.struck = (key, nearest);
    return nearest;
  }

  /// How far down a block is (1 at the bottom, below 0 as it bobs up
  /// past where it was) [seconds] after it starts to fall: a damped
  /// swing, down, up past its place by [_bob], and settling, the same
  /// for every block.
  static double _fall(double seconds) {
    if (seconds <= 0 || seconds >= _settleSeconds) {
      return 0;
    }
    return sin(_swing * seconds) * exp(-_damping * seconds) / _deepest;
  }

  /// How fast the swing of [_fall] turns: half a turn down and back.
  static final double _swing = pi / _fallSeconds;

  /// How fast the swing of [_fall] dies down: by [_bob] each half turn.
  static final double _damping = -log(_bob) / _fallSeconds;

  /// The deepest the swing of [_fall] goes, so it is scaled to 1.
  static final double _deepest = () {
    final at = atan(_swing / _damping) / _swing;
    return sin(_swing * at) * exp(-_damping * at);
  }();

  /// [x] (0 to 1, clamped) eased in and out: slow at both ends.
  static double _smooth(double x) {
    final c = x.clamp(0.0, 1.0);
    return c * c * (3 - 2 * c);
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

/// The landscapes worked out so far, by what they were made from (see
/// [IsoLandPainter._landFor]).
final Map<Object, _Land> _lands = {};

/// One block of land, worked out once: where it stands, how tall, and
/// its colors there.
class _Block {
  const _Block({
    required this.index,
    required this.column,
    required this.x,
    required this.y,
    required this.corner,
    required this.height,
    required this.below,
    required this.side,
    required this.front,
    required this.top,
  });

  /// Its place among all the land's blocks.
  final int index;

  /// Its column on the field (d = x - y).
  final int column;

  /// Its middle on the field.
  final double x, y;

  /// Its front corner on the ground, on the page.
  final Offset corner;

  /// How tall it stands, in cells.
  final double height;

  /// How far below the sky's foot it stands.
  final double below;

  /// The colors of its faces.
  final Color side, front, top;
}

/// The land's blocks, row by row from the back, each row from the left,
/// with room for a ripple's work on each frame.
class _Land {
  _Land(this.field, this.rows, int count)
    : lifts = Float64List(count),
      tallest = rows.fold(
        0.0,
        (most, row) => row.fold(most, (most, block) => max(most, block.height)),
      );

  /// The tallest block's height, in cells.
  final double tallest;

  /// Where the blocks stand.
  final _Field field;

  /// The blocks, by row.
  final List<List<_Block>> rows;

  /// Each block's lift on the frame being drawn, by its index: zero but
  /// while a frame is drawn.
  final Float64List lifts;

  /// The blocks lifted on the frame being drawn.
  final List<_Block> lifted = [];

  /// The sky's paint (see [IsoLandPainter._skyPaint]), once made.
  Paint? skyPaint;

  /// The block the latest ripple strikes, by where it falls (see
  /// [IsoLandPainter._struckBlock]).
  (Object, _Block?)? struck;

  Uint8List _tiles = Uint8List(0);

  /// Marks for [count] squares of the page, all clear.
  Uint8List tilesFor(int count) =>
      _tiles.length == count ? _tiles : _tiles = Uint8List(count);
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
