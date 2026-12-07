// SPDX-License-Identifier: GPL-3.0-or-later

/// The colors of Zutsumi's isometric world, made from two colors chosen in
/// Settings, as the cells of the Home header are:
///
/// - the **primary** color (the accent, silver by default) is the lit
///   top of things: the header cells' tops, and everything the accent
///   colors in the app (icons, buttons, what is chosen);
/// - the **secondary** color (blue by default) is their sides: the
///   cells' sides and the cards' edges, and the hue of the void the app
///   floats in, of its grid, and of the header's sky.
///
/// Choosing other colors changes the whole world at once, the header
/// included.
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

/// The default secondary color: the blocks' sides, the void and the sky.
const Color defaultSecondaryColor = Color(0xFF3F5DBF);

/// The header at one time of day: its sky from top to horizon, and its
/// blocks' top, front and side faces.
typedef SkyColors = ({List<Color> sky, Color top, Color front, Color side});

/// The isometric colors of one theme (see the library comment). Read it
/// with [IsoPalette.of].
@immutable
class IsoPalette extends ThemeExtension<IsoPalette> {
  /// Creates a palette.
  const IsoPalette({
    required this.primary,
    required this.secondary,
    required this.voidColor,
    required this.blockFace,
    required this.blockBottom,
    required this.blockSide,
    required this.grid,
  });

  /// The palette for the [primary] color (the accent), the [secondary]
  /// color, light or dark (or true black).
  factory IsoPalette.from(
    Color primary, {
    Color secondary = defaultSecondaryColor,
    required bool isDark,
    bool trueBlack = false,
  }) {
    final hsl = HSLColor.fromColor(secondary);
    final hue = hsl.hue;
    // Tones of the secondary color: its grays for the void and faces,
    // stronger for the blocks' sides.
    final s = hsl.saturation.clamp(0.0, 1.0);
    Color tone(double saturation, double lightness) =>
        HSLColor.fromAHSL(1, hue, saturation * s, lightness).toColor();
    if (isDark && trueBlack) {
      return IsoPalette(
        primary: primary,
        secondary: secondary,
        voidColor: Colors.black,
        blockFace: tone(0.12, 0.085),
        // The sides in the secondary color, as the header cells' sides.
        blockBottom: tone(1, 0.34),
        blockSide: tone(1, 0.25),
        grid: tone(0.3, 0.5).withValues(alpha: 0.06),
      );
    }
    if (isDark) {
      return IsoPalette(
        primary: primary,
        secondary: secondary,
        voidColor: tone(0.45, 0.065),
        blockFace: tone(0.32, 0.135),
        blockBottom: tone(1, 0.4),
        blockSide: tone(1, 0.3),
        grid: tone(0.4, 0.6).withValues(alpha: 0.07),
      );
    }
    return IsoPalette(
      primary: primary,
      secondary: secondary,
      voidColor: tone(0.35, 0.935),
      blockFace: tone(0.3, 0.992),
      blockBottom: tone(0.55, 0.62),
      blockSide: tone(0.6, 0.47),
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

  /// The primary color: the lit tops of the header's cells.
  final Color primary;

  /// The secondary color: the sides of the header's cells and of the
  /// cards, and the hue of the void.
  final Color secondary;

  /// The secondary color's hue, 0 to 360.
  double get hue => HSLColor.fromColor(secondary).hue;

  /// How colorful the secondary color is, 0 to 1: the grays here
  /// follow it.
  double get strength => HSLColor.fromColor(secondary).saturation;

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
    // The tops are the primary color, lit by the time of day: [amount]
    // of it over black, a little of the sky's [glow] mixed in.
    Color lit(double amount, {Color? glow}) {
      final base = glow == null ? primary : Color.lerp(primary, glow, 0.18)!;
      return Color.lerp(Colors.black, base, amount)!;
    }

    // The warm glow of dawn and dusk at the horizon: orange, whatever
    // the colors.
    const warm = 25.0;
    return switch (phase) {
      SkyPhase.dawn => (
        sky: [
          // Dark enough at the top for the white greeting and titles.
          tone(0.35, 0.3),
          tone(0.32, 0.36),
          tone(0.8, 0.82, atHue: warm),
        ],
        top: lit(0.8, glow: const Color(0xFFFFB07A)),
        front: tone(0.55, 0.42),
        side: tone(0.6, 0.28),
      ),
      SkyPhase.day => (
        // Dark enough at the top for the white greeting and titles;
        // light only toward the horizon.
        sky: [tone(0.55, 0.3), tone(0.6, 0.36), tone(0.55, 0.82)],
        top: lit(0.86),
        front: tone(0.6, 0.46),
        side: tone(0.65, 0.3),
      ),
      SkyPhase.dusk => (
        sky: [
          tone(0.4, 0.1),
          tone(0.35, 0.28),
          tone(0.35, 0.52, atHue: warm),
        ],
        top: lit(0.92, glow: const Color(0xFFFFC8A8)),
        front: tone(0.55, 0.5),
        side: tone(0.6, 0.32),
      ),
      SkyPhase.night => (
        sky: [tone(0.45, 0.06), tone(0.42, 0.13), tone(0.36, 0.22)],
        top: lit(0.9),
        front: tone(0.6, 0.48),
        side: tone(0.65, 0.3),
      ),
    };
  }

  @override
  IsoPalette copyWith({
    Color? primary,
    Color? secondary,
    Color? voidColor,
    Color? blockFace,
    Color? blockBottom,
    Color? blockSide,
    Color? grid,
  }) => IsoPalette(
    primary: primary ?? this.primary,
    secondary: secondary ?? this.secondary,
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
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      voidColor: Color.lerp(voidColor, other.voidColor, t)!,
      blockFace: Color.lerp(blockFace, other.blockFace, t)!,
      blockBottom: Color.lerp(blockBottom, other.blockBottom, t)!,
      blockSide: Color.lerp(blockSide, other.blockSide, t)!,
      grid: Color.lerp(grid, other.grid, t)!,
    );
  }
}
