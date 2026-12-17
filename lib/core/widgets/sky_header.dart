// SPDX-License-Identifier: GPL-3.0-or-later

/// The landscape behind the whole home screen: a field of isometric
/// terraces, blocks of land stepping up in broad plateaus toward the
/// right, in the same flat, faceted style as the app's icon, under a sky
/// that follows the time of day.
///
/// It runs the full height of the page, one land from top to bottom:
/// under the sky at the top, and on down under the page's content, there
/// in a shadow that deepens toward the bottom so the content stays easy
/// to read.
///
/// The land is made up fresh for each day (the date is the seed), so
/// Home looks a little different every day, and the same all through
/// one day. It is alive: every few seconds a ripple spreads out from a
/// random spot on the screen, as on water, each block falling and
/// bobbing back to where it was (see [landscapeMoves]). Its colors come
/// from the primary and secondary colors (see `iso_palette.dart`), so it
/// changes with them.
library;

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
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
    this.openFoot = 0,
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

  /// How much of the page's foot shows the land in full again, out of
  /// the shadow it lies in under the content: Home's open ground below
  /// its cards. 0 for none, as on the tabs.
  final double openFoot;

  /// The [SkyHeader] behind a whole page on [context]'s screen. Home
  /// and every tab use this one, so switching tabs never moves the
  /// sky or the land; Home alone gives an [openFoot].
  static SkyHeader forPage(BuildContext context, {double openFoot = 0}) {
    final topInset = MediaQuery.paddingOf(context).top;
    return SkyHeader(
      phase: SkyPhase.of(DateTime.now()),
      skyHeight: topInset + heightBelowStatusBar(MediaQuery.sizeOf(context)),
      // Open sky for the status bar and the greeting or title.
      clearTop: topInset + 64,
      // New land each day, the same all day long.
      seed: seedFor(today()),
      openFoot: openFoot,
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

/// How long the land stays calm between two ripples. Each ripple itself
/// lasts as long as it takes to cross the whole screen (see
/// [_SkyHeaderState._setOff]).
const Duration _rippleGap = Duration(seconds: 15);

/// How soon after the page appears the first ripple sets off.
const Duration _firstRipple = Duration(milliseconds: 1500);

/// How long after one ripple frame the next is asked for: the frame then
/// comes at the screen's next refresh after that, so frames come in step
/// with the screen, at most about 90 a second (60 on a 120 Hz screen),
/// and no frame is made between them.
const Duration _rippleFrameWait = Duration(milliseconds: 9);

class _SkyHeaderState extends State<SkyHeader> {
  /// The ripple now spreading, or null while the land is calm. Between
  /// ripples nothing is drawn, so no frames are made.
  final ValueNotifier<Ripple?> _ripple = ValueNotifier(null);

  /// The frame asked for, to move the ripple on in (see
  /// [_rippleFrameWait]), or null.
  int? _frameRequest;

  /// Waits [_rippleFrameWait] before asking for the next frame.
  Timer? _frameWait;

  /// When the ripple's first frame was shown, by the screen's clock.
  Duration? _startedAt;

  /// How long the ripple spreads, in seconds.
  double _length = 0;

  /// Where the ripple sets off: across the page (0 to 1), and pixels
  /// down it.
  ({double across, double y}) _from = (across: 0.5, y: 0);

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
      // Anywhere on the screen, below the open sky at its top: under the
      // content too, for it is all one land.
      final screen = MediaQuery.sizeOf(context);
      final top = widget.clearTop + isoCell * 2;
      _from = (
        across: 0.1 + 0.8 * _random.nextDouble(),
        y: top + max(0.0, screen.height - top - 40) * _random.nextDouble(),
      );
      // Long enough for the fall to reach the farthest corner of the
      // screen, and the blocks there to settle: it always crosses it all.
      final x = _from.across * screen.width;
      final reach = [
        for (final (cornerX, cornerY) in [
          (0.0, 0.0),
          (screen.width, 0.0),
          (0.0, screen.height),
          (screen.width, screen.height),
        ])
          fieldDistance(cornerX - x, cornerY - _from.y),
      ].reduce(max);
      _length = reach * _spreadDelay + _fallSeconds * _slowMotion;
      _startedAt = null;
      _askForFrame();
    } else {
      _waitForNext(_rippleGap);
    }
  }

  void _askForFrame() {
    _frameRequest = SchedulerBinding.instance.scheduleFrameCallback(_spreadOn);
  }

  /// Moves the ripple on to [now] (the screen's time of this frame),
  /// until it has crossed the screen, or stops it if it can no longer be
  /// seen; then asks for the next frame.
  void _spreadOn(Duration now) {
    _frameRequest = null;
    if (!mounted) {
      return;
    }
    final startedAt = _startedAt ??= now;
    final seconds = (now - startedAt).inMicroseconds / 1e6;
    if (seconds >= _length || !_canMove) {
      _calm();
      return;
    }
    _ripple.value = (across: _from.across, y: _from.y, seconds: seconds);
    _frameWait = Timer(_rippleFrameWait, _askForFrame);
  }

  /// Whether a ripple is spreading.
  bool get _isSpreading => _frameRequest != null || _frameWait != null;

  /// Ends the ripple: the land is still until the next one.
  void _calm() {
    _stopFrames();
    _ripple.value = null;
    _waitForNext(_rippleGap);
  }

  void _stopFrames() {
    final request = _frameRequest;
    if (request != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(request);
    }
    _frameRequest = null;
    _frameWait?.cancel();
    _frameWait = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Hidden mid-ripple (another tab, another page): the land calms at
    // once, and no more frames are made for it.
    if (_isSpreading && !_canMove) {
      _calm();
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _stopFrames();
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
      openFoot: widget.openFoot,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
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

/// Where the islands' pattern (0 to 1) is low enough for the void: about
/// a third of the page is empty space, in wide stretches.
const double _coast = 0.44;

/// The thickness of the lowest slab of land, in cells.
const double _baseHeight = 0.25;

/// How much slower than [_fallKeys] each block falls, for a calm,
/// slow-motion look.
const double _slowMotion = 2.5;

/// How far a block drops at the bottom of its fall, in cells.
const double _rippleHeight = 0.9;

/// How much later a block starts its fall for each cell it is farther
/// from where the ripple starts, in seconds: as dominoes, each seeming
/// to pull its neighbors down after it. Quick enough that a ripple
/// crosses a whole phone screen, top to bottom, in about ten seconds.
const double _spreadDelay = 0.13;

/// How many cells apart on the field two points are that lie [dx] and
/// [dy] apart on the page: what a ripple's spread is measured in, so its
/// rings are flat ellipses lying on the land.
double fieldDistance(double dx, double dy) {
  final across = dx / isoCellAcross;
  final down = dy / (isoCell / 2);
  return sqrt((across * across + down * down) / 2);
}

/// The fall every block makes, as (seconds, how far down): down to the
/// bottom, up past its place, down again a little, and settling as a
/// spring does, each swing smaller. Between two of these it moves
/// smoothly, slow at each.
///
/// The swing down after the bob up must be large enough to see (about
/// 2 pixels): a smaller one falls under [_leastDrop], is not drawn, and
/// the block seems to stop dead at the top of its bob.
const List<(double, double)> _fallKeys = [
  (0, 0),
  (0.205, 1),
  (0.54, -0.24),
  (0.84, 0.14),
  (1.12, -0.05),
  (1.4, 0),
];

/// How long one block's fall takes: the time of the last of [_fallKeys].
const double _fallSeconds = 1.4;

/// A drop smaller than this (in cells: under a pixel, too little to
/// see) is left out, so blocks nearly still, as at the end of their bob,
/// are not drawn again.
const double _leastDrop = 0.05;

/// The height of each picture of the still land, in pixels: well within
/// the largest image a phone's graphics can hold, even at 4 device
/// pixels a pixel.
const double _bandHeight = 1000;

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
    this.openFoot = 0,
    this.pixelRatio,
  });

  /// The screen's device pixels per logical pixel. Given, the still land
  /// is drawn once into pictures at exactly that resolution, and then
  /// only those pictures are shown: one image instead of thousands of
  /// shapes each time the screen is drawn, as on every frame of a
  /// ripple. Null draws the shapes each time (for tests and renders).
  final double? pixelRatio;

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

  /// How much of the page's foot shows the land out of its shadow (see
  /// [SkyHeader.openFoot]).
  final double openFoot;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final pixelRatio = this.pixelRatio;
    if (pixelRatio == null || size.isEmpty) {
      _paintShapes(canvas, size);
      return;
    }
    // The pictures of the land, made once: each a band of the page at
    // most [_bandHeight] tall, so none is larger than a phone's graphics
    // can hold. Shown one device pixel to one image pixel.
    final land = _landFor(size);
    if (land.pictureRatio != pixelRatio) {
      land.disposePictures();
      land.pictureRatio = pixelRatio;
      for (var top = 0.0; top < size.height; top += _bandHeight) {
        land.pictures.add((top: top, image: _picture(size, top, pixelRatio)));
      }
    }
    final paint = Paint()..filterQuality = FilterQuality.none;
    for (final (:top, :image) in land.pictures) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(
          0,
          top,
          image.width / pixelRatio,
          image.height / pixelRatio,
        ),
        paint,
      );
    }
  }

  /// The sky and the land as shapes.
  void _paintShapes(Canvas canvas, Size size) {
    final skyHeight = this.skyHeight;
    if (skyHeight != null) {
      _paintSky(canvas, size, skyHeight);
    }
    _paintLand(canvas, size, skyHeight);
  }

  /// A picture of the band of the page from [top] down, [_bandHeight]
  /// tall (or to the foot), at [pixelRatio] device pixels a pixel.
  ui.Image _picture(Size size, double top, double pixelRatio) {
    final bottom = min(size.height, top + _bandHeight);
    final width = (size.width * pixelRatio).ceil();
    final height = ((bottom - top) * pixelRatio).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(pixelRatio)
      ..translate(0, -top)
      ..clipRect(Rect.fromLTRB(0, top, size.width, bottom));
    _paintShapes(canvas, size);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width, height);
    picture.dispose();
    return image;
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
    final rows = _RowPainter(canvas);
    for (final row in _landFor(size).rows) {
      rows.paint(row);
    }
    rows.flush();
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
      openFoot,
    );
    final kept = _lands[key];
    if (kept != null) {
      return kept;
    }
    // Only a few kept: one for each size of page in use.
    if (_lands.length >= 4) {
      _lands.remove(_lands.keys.first)?.disposePictures();
    }
    return _lands[key] = _makeLand(_Field(size, skyHeight, clearTop));
  }

  /// Works out every block of [field] that stands above the grid, row by
  /// row from the back, each row from the left.
  _Land _makeLand(_Field field) {
    final skyHeight = field.skyHeight;
    final haze = palette.sky[1];
    // The overlay's color: at night the page's, darker; by day the
    // page's own, light, so dark text over the land stays easy to read.
    final dark = page.computeLuminance() > 0.5
        ? page
        : Color.lerp(page, Colors.black, 0.25)!;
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
        final height = _heightAt(x, y, foot.dx / field.size.width);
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
        // Below the sky, a darker overlay, deepening down the page, so
        // the content over the land stays easy to read: the same land,
        // in shadow.
        // At the page's foot, over [openFoot], it comes out of the
        // shadow again, smoothly, into the open ground under Home.
        final fromFoot = field.size.height - foot.dy;
        final open = openFoot <= 0
            ? 0.0
            : Curves.easeInOut.transform(
                (1 - fromFoot / openFoot).clamp(0.0, 1.0),
              );
        final shadow =
            (0.45 * (below / 80).clamp(0.0, 1.0) +
                0.35 * (below / 600).clamp(0.0, 1.0)) *
            (1 - 0.85 * open);
        Color shade(Color color) =>
            Color.lerp(Color.lerp(color, haze, toSky)!, dark, shadow)!;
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

  /// Draws [ripple]: from the block where it starts, a fall passes from
  /// block to block, as dominoes fall, each seeming to pull its
  /// neighbors down after it. Every block makes the same fall
  /// ([_fallKeys]): down as a whole, its top lit as it goes, then up
  /// past its place in a small bob, and still. How far a block is from
  /// the start changes only when its fall begins ([_spreadDelay] for
  /// each cell), so the ripple never loses strength as it spreads.
  ///
  /// Only the squares of the page ([_tile] wide) that the moving blocks
  /// touch are drawn again, over the still land drawn by [paint]: each
  /// inside one rectangle, first what lies behind the land there (the
  /// sky, or the page, and the grid), for a moved block shows what it
  /// hid, then every block there, from the back. Outside them the land
  /// is still, as drawn.
  void paintRipple(Canvas canvas, Size size, Ripple ripple) {
    final skyHeight = this.skyHeight;
    if (skyHeight == null) {
      return;
    }
    final seconds = ripple.seconds;
    // The blocks moving now, between [inner] and [outer] cells out: the
    // fall has reached them and they are not still yet.
    final outer = seconds / _spreadDelay;
    final inner = max(
      0.0,
      (seconds - _fallSeconds * _slowMotion) / _spreadDelay,
    );
    final land = _landFor(size);
    final field = land.field;
    final origin = field.origin;
    final bottom = size.height;
    final start = _struckBlock(land, ripple);
    if (start == null) {
      return;
    }
    final fromX = start.corner.dx;
    final fromY = start.corner.dy - isoCell / 2;

    // The moving blocks, in the rows and columns of the ellipse [outer]
    // makes on the page.
    final reach = outer * sqrt2 + 1;
    final firstRow = ((fromY - reach * isoCell / 2 - origin.dy) / (isoCell / 2))
        .floor();
    final lastRow =
        ((min(fromY + reach * isoCell / 2, bottom) - origin.dy) / (isoCell / 2))
            .ceil();
    final firstColumn = ((fromX - origin.dx) / isoCellAcross - reach).floor();
    final lastColumn = ((fromX - origin.dx) / isoCellAcross + reach).ceil();
    final drops = land.drops;
    final moved = land.moved..clear();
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
        final dx = block.x - start.x;
        final dy = block.y - start.y;
        final distanceSquared = dx * dx + dy * dy;
        // Strictly inside [inner]: the block it starts from is at 0, and
        // [inner] is 0 until it is still again.
        if (distanceSquared < inner * inner ||
            distanceSquared >= outer * outer) {
          continue;
        }
        final drop =
            _rippleHeight *
            // Each block's fall, slowed down (see [_slowMotion]).
            _fall(
              (seconds - sqrt(distanceSquared) * _spreadDelay) / _slowMotion,
            );
        if (drop.abs() < _leastDrop) {
          continue;
        }
        drops[block.index] = drop;
        moved.add(block);
        // The squares it covers, where it is now or where it stood.
        final c = block.corner;
        final shift = drop * isoCell;
        final top = c.dy - isoCell * (1 + block.height) + min(0.0, shift);
        final foot = c.dy + max(0.0, shift);
        final left = max(0, ((c.dx - isoCellAcross) / _tile).floor());
        final right = min(
          columns - 1,
          ((c.dx + isoCellAcross) / _tile).floor(),
        );
        final high = max(0, (top / _tile).floor());
        final low = min(tileRows - 1, (foot / _tile).floor());
        for (var ty = high; ty <= low; ty++) {
          for (var tx = left; tx <= right; tx++) {
            touched[ty * columns + tx] = 1;
          }
        }
      }
    }
    if (moved.isEmpty) {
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
        final first = ty;
        while (ty < tileRows && touched[ty * columns + tx] == 1) {
          ty++;
        }
        runs.add(
          Rect.fromLTRB(
            tx * _tile,
            first * _tile,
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
    final rowPainter = _RowPainter(canvas);
    // Rows (of half a cell) beyond a run whose blocks still reach into
    // it: below it, the tallest block bobbed up; above it, a block's
    // front corner lies two rows below its row, and lower still when it
    // has dropped.
    final reachUp = ((land.tallest + 1 + _rippleHeight) * 2).ceil() + 1;
    final reachDown = 2 + (_rippleHeight * 2).ceil();
    for (final run in runs) {
      final runFirstRow =
          ((run.top - origin.dy) / (isoCell / 2)).floor() - reachDown;
      final runLastRow =
          ((run.bottom - origin.dy) / (isoCell / 2)).ceil() + reachUp;
      final runFirstColumn =
          ((run.left - origin.dx) / isoCellAcross).floor() - 1;
      final runLastColumn =
          ((run.right - origin.dx) / isoCellAcross).ceil() + 1;
      // Inside one rectangle, so what is behind the land and the blocks
      // over it are cut to exactly the same edge, a hard one: a soft one
      // would blend with the still land under it into a faint line.
      canvas
        ..save()
        ..clipRect(run, doAntiAlias: false)
        ..drawRect(Rect.fromLTRB(0, 0, size.width, skyHeight), skyPaint)
        ..drawRect(Rect.fromLTRB(0, skyHeight, size.width, bottom), pagePaint);
      _paintGridIn(canvas, run, gridPaint);
      for (
        var r = max(0, runFirstRow - field.firstRow);
        r <= min(land.rows.length - 1, runLastRow - field.firstRow);
        r++
      ) {
        rowPainter.paint(
          land.rows[r],
          firstColumn: runFirstColumn,
          lastColumn: runLastColumn,
          drops: drops,
        );
      }
      rowPainter.flush();
      canvas.restore();
    }
    // Ready for the next frame.
    for (final block in moved) {
      drops[block.index] = 0;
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
  /// falls. The same for every frame of the ripple.
  _Block? _struckBlock(_Land land, Ripple ripple) {
    // Found once for each ripple, not on every frame.
    final key = (ripple.across, ripple.y);
    if (land.struck?.$1 == key) {
      return land.struck!.$2;
    }
    final x = ripple.across * land.field.size.width;
    final y = ripple.y;
    _Block? nearest;
    var best = double.infinity;
    for (final row in land.rows) {
      for (final block in row) {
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

  /// How far down a block is, [seconds] after its fall begins: 1 at the
  /// bottom, below 0 as it bobs up past its place (see [_fallKeys]).
  static double _fall(double seconds) {
    if (seconds <= 0 || seconds >= _fallSeconds) {
      return 0;
    }
    var i = 1;
    while (_fallKeys[i].$1 < seconds) {
      i++;
    }
    final (fromTime, fromDepth) = _fallKeys[i - 1];
    final (toTime, toDepth) = _fallKeys[i];
    final along =
        (1 - cos(pi * (seconds - fromTime) / (toTime - fromTime))) / 2;
    return fromDepth + (toDepth - fromDepth) * along;
  }

  /// The height of cell (i, j), whose foot is at [across] (0 at the
  /// left edge, 1 at the right): islands of land floating in the void,
  /// some large, some small, with wide stretches of empty space between
  /// them; on each, broad plateaus, a step higher toward the right, their
  /// edges wandering with the day's seed, and the odd hole or higher
  /// block. The same land all the way down the page.
  double _heightAt(int i, int j, double across) {
    // Where the islands are: a smooth pattern of broad shapes (about ten
    // cells across) with finer ones on their edges, so the coasts are
    // irregular. Below [_coast] there is no land; just above it, only
    // the lowest slab, a shore.
    final island =
        0.65 * _smoothNoise(i / 10, j / 10, seed * 7 + 1) +
        0.35 * _smoothNoise(i / 4.5, j / 4.5, seed * 7 + 2);
    if (island < _coast) {
      return 0;
    }
    final wobble = Random(seed * 31 + (i ~/ 3) * 7919 + (j ~/ 3) * 104729)
        .nextDouble();
    // A finer pattern over the plateaus, in single cells: the odd hole
    // down to the void, and the odd block a step higher, so the land is
    // not too even.
    final single = Random(seed * 13 + i * 3571 + j * 49157).nextDouble();
    if (single < 0.03) {
      return 0;
    }
    if (island < _coast + 0.05) {
      return _baseHeight;
    }
    var level = (across * 4 + (wobble - 0.5) * 1.8).floor();
    if (single > 0.94 && level >= 0) {
      level += 1;
    }
    if (level >= 1) {
      return _baseHeight + _stepHeight * level;
    }
    // The lowest slab.
    return _baseHeight;
  }

  /// A smooth random value from 0 to 1 at ([x], [y]), the same for the
  /// same [salt]: random values at whole numbers, blended smoothly
  /// between them (value noise).
  static double _smoothNoise(double x, double y, int salt) {
    final x0 = x.floor();
    final y0 = y.floor();
    double at(int i, int j) =>
        Random(salt * 1000003 + i * 7919 + j * 104729).nextDouble();
    double ease(double t) => t * t * (3 - 2 * t);
    final tx = ease(x - x0);
    final ty = ease(y - y0);
    final top = at(x0, y0) + (at(x0 + 1, y0) - at(x0, y0)) * tx;
    final bottom = at(x0, y0 + 1) + (at(x0 + 1, y0 + 1) - at(x0, y0 + 1)) * tx;
    return top + (bottom - top) * ty;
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
      old.seed != seed ||
      old.openFoot != openFoot ||
      old.pixelRatio != pixelRatio;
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
    : drops = Float64List(count),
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

  /// How far each block has dropped on the frame being drawn, in cells,
  /// by its index: zero but while a frame is drawn.
  final Float64List drops;

  /// The blocks moved on the frame being drawn.
  final List<_Block> moved = [];

  /// The sky's paint (see [IsoLandPainter._skyPaint]), once made.
  Paint? skyPaint;

  /// Pictures of the still land, band by band down the page, at
  /// [pictureRatio] device pixels a pixel (see [IsoLandPainter.paint]).
  final List<({double top, ui.Image image})> pictures = [];

  /// The pixel ratio [pictures] were made at, or null for none yet.
  double? pictureRatio;

  /// Lets go of [pictures], which hold graphics memory.
  void disposePictures() {
    for (final picture in pictures) {
      picture.image.dispose();
    }
    pictures.clear();
    pictureRatio = null;
  }

  /// The block the latest ripple strikes, by where it falls (see
  /// [IsoLandPainter._struckBlock]).
  (Object, _Block?)? struck;

  Uint8List _tiles = Uint8List(0);

  /// Marks for [count] squares of the page, all clear.
  Uint8List tilesFor(int count) =>
      _tiles.length == count ? _tiles : _tiles = Uint8List(count);
}

/// A ripple: where it set off, across the page (0 to 1) and [y] pixels
/// down it, and how many [seconds] it has spread.
typedef Ripple = ({double across, double y, double seconds});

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

/// Draws rows of blocks as triangles, many at once: each block's right
/// side, front and top as two triangles each, gathered with their colors
/// and handed to the graphics in one call ([flush]) rather than as
/// shapes, which the graphics would first have to cut into triangles
/// themselves on every frame. The land is thousands of blocks, drawn
/// again on every frame of a ripple. Blocks are added row by row from
/// the back, so nearer ones are drawn over farther ones.
class _RowPainter {
  _RowPainter(this.canvas);

  final Canvas canvas;

  /// The corners of the gathered faces: x, y, four corners each.
  final List<double> _positions = [];

  /// The color of each corner.
  final List<int> _colors = [];

  /// The most corners one call may hold (its corners are numbered in
  /// 16 bits).
  static const int _mostCorners = 65532;

  /// Adds the blocks of [row] in columns [firstColumn] to [lastColumn]
  /// (all, if not given), each moved down by its drop in [drops] (in
  /// cells, by the block's index), if given.
  void paint(
    List<_Block> row, {
    int? firstColumn,
    int? lastColumn,
    Float64List? drops,
  }) {
    const cell = isoCell;
    final across = isoCellAcross;
    for (final block in row) {
      if (firstColumn != null && block.column < firstColumn) {
        continue;
      }
      if (lastColumn != null && block.column > lastColumn) {
        break;
      }
      if (_colors.length + 12 > _mostCorners) {
        flush();
      }
      final drop = drops == null ? 0.0 : drops[block.index];
      // The ground corners around the front one (c): left (l), back (b),
      // right (r); and the same raised to the block's height.
      final cx = block.corner.dx;
      final cy = block.corner.dy + drop * cell;
      final up = block.height * cell;
      final lx = cx - across, ly = cy - cell / 2;
      final rx = cx + across, ry = cy - cell / 2;
      final by = cy - cell;
      // Lit as it goes down, shaded as it bobs up.
      final top = drop == 0
          ? block.top
          : drop > 0
          ? Color.lerp(block.top, Colors.white, 0.22 * drop)!
          : Color.lerp(block.top, Colors.black, 0.3 * -drop)!;
      _face(rx, ry, cx, cy, cx, cy - up, rx, ry - up, block.side);
      _face(lx, ly, cx, cy, cx, cy - up, lx, ly - up, block.front);
      _face(cx, by - up, rx, ry - up, cx, cy - up, lx, ly - up, top);
    }
  }

  /// Adds a four-cornered face in [color].
  void _face(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
    double x4,
    double y4,
    Color color,
  ) {
    _positions.addAll([x1, y1, x2, y2, x3, y3, x4, y4]);
    final argb = color.toARGB32();
    _colors.addAll([argb, argb, argb, argb]);
  }

  /// Draws the faces gathered so far, and starts afresh.
  void flush() {
    final corners = _colors.length;
    if (corners == 0) {
      return;
    }
    final faces = corners ~/ 4;
    final indices = Uint16List(faces * 6);
    for (var face = 0; face < faces; face++) {
      final first = face * 4;
      indices.setAll(face * 6, [
        first,
        first + 1,
        first + 2,
        first,
        first + 2,
        first + 3,
      ]);
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.fromList(_positions),
      colors: Int32List.fromList(_colors),
      indices: indices,
    );
    // The corners' own colors, as they are.
    canvas.drawVertices(vertices, BlendMode.dst, Paint());
    vertices.dispose();
    _positions.clear();
    _colors.clear();
  }
}
