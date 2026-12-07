// SPDX-License-Identifier: GPL-3.0-or-later

/// The landscape at the top of the home screen: a field of isometric
/// terraces, blocks of land stepping up in broad plateaus toward the
/// right, in the same flat, faceted style as the app's icon, under a sky
/// that follows the time of day.
///
/// The land is made up fresh for each day (the date is the seed), so
/// Home looks a little different every day, and the same all through
/// one day.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// The four skies, by time of day.
enum SkyPhase {
  /// Early morning: a warm horizon and a low sun.
  dawn,

  /// The day: a blue sky and a high sun.
  day,

  /// The evening: a darkening sky, the moon rising, the first stars.
  dusk,

  /// The night: a deep sky, the moon and many stars.
  night;

  /// The sky for the hour of [moment].
  static SkyPhase of(DateTime moment) {
    final hour = moment.hour;
    if (hour >= 5 && hour < 8) {
      return dawn;
    }
    if (hour >= 8 && hour < 17) {
      return day;
    }
    if (hour >= 17 && hour < 21) {
      return dusk;
    }
    return night;
  }
}

/// The colors of one sky and its terraces.
class _Palette {
  const _Palette({
    required this.sky,
    required this.top,
    required this.front,
    required this.side,
  });

  /// The sky from top to horizon.
  final List<Color> sky;

  /// The terraces' tops, in the light.
  final Color top;

  /// Their faces toward the viewer.
  final Color front;

  /// Their faces to the right, in shadow.
  final Color side;
}

const Map<SkyPhase, _Palette> _palettes = {
  SkyPhase.dawn: _Palette(
    sky: [Color(0xFF4A6A96), Color(0xFF9AB2D0), Color(0xFFF2C6A0)],
    top: Color(0xFFAC93A6),
    front: Color(0xFF7A6784),
    side: Color(0xFF4B405E),
  ),
  SkyPhase.day: _Palette(
    sky: [Color(0xFF2F6BB0), Color(0xFF6FA3DA), Color(0xFFBFD8EE)],
    top: Color(0xFF8FA4C4),
    front: Color(0xFF5F769C),
    side: Color(0xFF3A4A6A),
  ),
  SkyPhase.dusk: _Palette(
    sky: [Color(0xFF16213A), Color(0xFF34406A), Color(0xFF9A7488)],
    top: Color(0xFFDCD3DE),
    front: Color(0xFF8E89A8),
    side: Color(0xFF4C4E66),
  ),
  SkyPhase.night: _Palette(
    sky: [Color(0xFF0B1424), Color(0xFF17243B), Color(0xFF2A3A57)],
    top: Color(0xFFC9D1E4),
    front: Color(0xFF7E8AA8),
    side: Color(0xFF465170),
  ),
};

/// The landscape: the sky for its time of day, and a field of terraces
/// made up from [seed], fading into the page below. Decoration only, so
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
              palette: _palettes[phase]!,
              background: Theme.of(context).scaffoldBackgroundColor,
              clearTop: clearTop,
              seed: seed,
            ),
          ),
        ),
      ),
    );
  }
}

/// The side of one terrace cell on a screen 411 wide; wider screens get
/// bigger cells, so the field looks the same.
const double _cellOn411 = 16;

/// The height of one plateau above the one in front of it, in cells.
const double _stepHeight = 0.42;

class _TerracePainter extends CustomPainter {
  _TerracePainter({
    required this.palette,
    required this.background,
    required this.clearTop,
    required this.seed,
  });

  final _Palette palette;
  final Color background;
  final double clearTop;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.sky,
        ).createShader(rect),
    );

    // The isometric grid: a cell's x runs down to the right, its y down
    // to the left, its height straight up (each at 30 degrees, as in
    // the icon).
    final cell = _cellOn411 * w / 411;
    final cos30 = cos(pi / 6);
    final land = h - clearTop;
    // The field shows between its far edge, just under the greeting,
    // and the bottom, where it fades into the page.
    final far = clearTop + land * 0.3;
    final near = h - land * 0.2;
    final origin = Offset(w / 2, far - cell * 3.75);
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

    // The foot of the field fades into the page, so the goals and the
    // tiles below seem to grow out of the land.
    final fadeRect = Rect.fromLTRB(0, h - land * 0.3, w, h + 1);
    canvas.drawRect(
      fadeRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [background.withValues(alpha: 0), background],
        ).createShader(fadeRect),
    );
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
      old.background != background ||
      old.clearTop != clearTop ||
      old.seed != seed;
}
