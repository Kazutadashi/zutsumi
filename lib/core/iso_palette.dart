// SPDX-License-Identifier: GPL-3.0-or-later

/// The colors of Ippo's isometric world, all made from the accent color:
/// the void the app floats in (the page), the blocks in it (the cards,
/// with their two visible edges), the faint grid on the ground, and the
/// Home header's sky and terraces at each time of day.
///
/// Every color takes the accent's hue, so choosing another accent in
/// Settings changes the whole world at once, the header included.
library;

import 'package:material_ui/material_ui.dart';

/// The times of day the Home header shows.
enum SkyPhase {
  /// Early morning: a warm glow at the horizon.
  dawn,

  /// The day: a bright sky.
  day,

  /// The evening: a darkening sky, warm at the horizon.
  dusk,

  /// The night: a deep sky.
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

/// The header at one time of day: its sky from top to horizon, and its
/// blocks' top, front and side faces.
typedef SkyColors = ({List<Color> sky, Color top, Color front, Color side});

/// The isometric colors of one theme (see the library comment). Read it
/// with [IsoPalette.of].
@immutable
class IsoPalette extends ThemeExtension<IsoPalette> {
  /// Creates a palette.
  const IsoPalette({
    required this.hue,
    required this.strength,
    required this.voidColor,
    required this.blockFace,
    required this.blockBottom,
    required this.blockSide,
    required this.grid,
  });

  /// The palette for [accent], light or dark (or true black).
  factory IsoPalette.from(
    Color accent, {
    required bool isDark,
    bool trueBlack = false,
  }) {
    final hsl = HSLColor.fromColor(accent);
    final hue = hsl.hue;
    // Grays of the accent: never more than gently tinted.
    final s = hsl.saturation.clamp(0.0, 1.0);
    Color tone(double saturation, double lightness) =>
        HSLColor.fromAHSL(1, hue, saturation * s, lightness).toColor();
    if (isDark && trueBlack) {
      return IsoPalette(
        hue: hue,
        strength: s,
        voidColor: Colors.black,
        blockFace: tone(0.12, 0.085),
        blockBottom: tone(0.14, 0.055),
        blockSide: tone(0.16, 0.04),
        grid: tone(0.3, 0.5).withValues(alpha: 0.06),
      );
    }
    if (isDark) {
      return IsoPalette(
        hue: hue,
        strength: s,
        voidColor: tone(0.45, 0.065),
        blockFace: tone(0.32, 0.135),
        blockBottom: tone(0.34, 0.105),
        blockSide: tone(0.36, 0.085),
        grid: tone(0.4, 0.6).withValues(alpha: 0.07),
      );
    }
    return IsoPalette(
      hue: hue,
      strength: s,
      voidColor: tone(0.35, 0.935),
      blockFace: tone(0.3, 0.992),
      blockBottom: tone(0.32, 0.8),
      blockSide: tone(0.34, 0.69),
      grid: tone(0.4, 0.35).withValues(alpha: 0.07),
    );
  }

  /// The palette of the theme around [context]; under a theme without
  /// one (a plain Material theme), one made from its main color.
  static IsoPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<IsoPalette>() ??
        IsoPalette.from(
          theme.colorScheme.primary,
          isDark: theme.brightness == Brightness.dark,
        );
  }

  /// The accent's hue, 0 to 360.
  final double hue;

  /// How colorful the accent is, 0 to 1: the grays here follow it.
  final double strength;

  /// The void: the page behind everything.
  final Color voidColor;

  /// A block's face: the card itself.
  final Color blockFace;

  /// A block's bottom edge, a little darker.
  final Color blockBottom;

  /// A block's right edge, the darkest.
  final Color blockSide;

  /// The faint grid lines on the ground of the void.
  final Color grid;

  /// The Home header at [phase]: its sky, and its terraces' faces. The
  /// same in light and dark mode, as a sky is.
  SkyColors sky(SkyPhase phase) {
    Color tone(double saturation, double lightness, {double? atHue}) =>
        HSLColor.fromAHSL(
          1,
          atHue ?? hue,
          (saturation * strength).clamp(0.0, 1.0),
          lightness,
        ).toColor();
    // The warm glow of dawn and dusk at the horizon: orange, whatever
    // the accent.
    const warm = 25.0;
    return switch (phase) {
      SkyPhase.dawn => (
        sky: [
          tone(0.35, 0.42),
          tone(0.32, 0.68),
          tone(0.8, 0.82, atHue: warm),
        ],
        top: tone(0.18, 0.62),
        front: tone(0.18, 0.46),
        side: tone(0.2, 0.32),
      ),
      SkyPhase.day => (
        sky: [tone(0.55, 0.44), tone(0.6, 0.62), tone(0.55, 0.82)],
        top: tone(0.32, 0.66),
        front: tone(0.3, 0.48),
        side: tone(0.3, 0.32),
      ),
      SkyPhase.dusk => (
        sky: [
          tone(0.4, 0.1),
          tone(0.35, 0.28),
          tone(0.35, 0.52, atHue: warm),
        ],
        top: tone(0.18, 0.84),
        front: tone(0.18, 0.6),
        side: tone(0.2, 0.36),
      ),
      SkyPhase.night => (
        sky: [tone(0.45, 0.06), tone(0.42, 0.13), tone(0.36, 0.22)],
        top: tone(0.28, 0.84),
        front: tone(0.24, 0.58),
        side: tone(0.26, 0.36),
      ),
    };
  }

  @override
  IsoPalette copyWith({
    double? hue,
    double? strength,
    Color? voidColor,
    Color? blockFace,
    Color? blockBottom,
    Color? blockSide,
    Color? grid,
  }) => IsoPalette(
    hue: hue ?? this.hue,
    strength: strength ?? this.strength,
    voidColor: voidColor ?? this.voidColor,
    blockFace: blockFace ?? this.blockFace,
    blockBottom: blockBottom ?? this.blockBottom,
    blockSide: blockSide ?? this.blockSide,
    grid: grid ?? this.grid,
  );

  @override
  IsoPalette lerp(IsoPalette? other, double t) {
    if (other == null) {
      return this;
    }
    return IsoPalette(
      hue: hue + (other.hue - hue) * t,
      strength: strength + (other.strength - strength) * t,
      voidColor: Color.lerp(voidColor, other.voidColor, t)!,
      blockFace: Color.lerp(blockFace, other.blockFace, t)!,
      blockBottom: Color.lerp(blockBottom, other.blockBottom, t)!,
      blockSide: Color.lerp(blockSide, other.blockSide, t)!,
      grid: Color.lerp(grid, other.grid, t)!,
    );
  }
}
