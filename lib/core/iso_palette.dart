// SPDX-License-Identifier: GPL-3.0-or-later

/// The colors of Ippo's isometric world, made from two chosen colors and
/// a background style:
///
/// - the **primary** color (silver by default) is the blocks' face: the
///   cards, every screen opened from a tab, and the tops of the Home
///   header's cells;
/// - the **secondary** color (the accent, blue by default) is the
///   blocks' sides: card edges, buttons, the sides of the header's
///   cells, and the sky's hue;
/// - the **background style** is the void the tabs float in: day, night
///   or black, with a faint isometric grid.
///
/// Choosing other colors in Settings changes the whole world at once,
/// the header included.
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

/// The void the tabs float in.
enum VoidStyle {
  /// A pale, cool gray.
  day,

  /// A deep night, in the secondary color's hue.
  night,

  /// Pure black (saves power on OLED screens).
  black,
}

/// The default primary color: the blocks' face.
const Color defaultBlockColor = Color(0xFFDCE1E9);

/// The block colors offered in Settings: light, calm faces that dark
/// text reads well on.
const List<({String name, Color color})> blockChoices = [
  (name: 'Silver', color: defaultBlockColor),
  (name: 'White', color: Color(0xFFF4F5F7)),
  (name: 'Stone', color: Color(0xFFD6D3CC)),
  (name: 'Sand', color: Color(0xFFE6DCC8)),
  (name: 'Sage', color: Color(0xFFD3DFD2)),
  (name: 'Mist', color: Color(0xFFD5E2EC)),
  (name: 'Lilac', color: Color(0xFFDDD8EA)),
  (name: 'Blush', color: Color(0xFFEAD8D6)),
];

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
    required this.primary,
    required this.voidColor,
    required this.isVoidDark,
    required this.blockFace,
    required this.blockBottom,
    required this.blockSide,
    required this.grid,
  });

  /// The palette for the [secondary] color (the accent), the [primary]
  /// block color and the background [style].
  factory IsoPalette.from(
    Color secondary, {
    Color primary = defaultBlockColor,
    VoidStyle style = VoidStyle.day,
  }) {
    final hsl = HSLColor.fromColor(secondary);
    final hue = hsl.hue;
    final s = hsl.saturation.clamp(0.0, 1.0);
    Color tone(double saturation, double lightness) =>
        HSLColor.fromAHSL(1, hue, saturation * s, lightness).toColor();
    final isDark = style != VoidStyle.day;
    return IsoPalette(
      hue: hue,
      strength: s,
      primary: primary,
      voidColor: switch (style) {
        VoidStyle.day => tone(0.28, 0.8),
        VoidStyle.night => tone(0.45, 0.075),
        VoidStyle.black => Colors.black,
      },
      isVoidDark: isDark,
      blockFace: primary,
      // The sides in the secondary color, as the header's cells.
      blockBottom: tone(0.62, 0.52),
      blockSide: tone(0.66, 0.36),
      grid: isDark
          ? tone(0.4, 0.7).withValues(alpha: 0.08)
          : tone(0.5, 0.25).withValues(alpha: 0.08),
    );
  }

  /// The palette of the theme around [context]; under a theme without
  /// one (a plain Material theme), one made from its main color.
  static IsoPalette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<IsoPalette>() ??
        IsoPalette.from(theme.colorScheme.primary);
  }

  /// The accent's hue, 0 to 360.
  final double hue;

  /// How colorful the accent is, 0 to 1: the grays here follow it.
  final double strength;

  /// The primary color: the blocks' face, and the header cells' tops.
  final Color primary;

  /// The void: the background the tabs float in.
  final Color voidColor;

  /// Whether the void is dark, so what is drawn on it is light.
  final bool isVoidDark;

  /// The color of text and icons drawn straight on the void.
  Color get onVoid =>
      isVoidDark ? const Color(0xFFE6EAF2) : const Color(0xFF1B2230);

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
    // The cells' tops are the primary color, in the light of the time
    // of day; their front and side the secondary color, in shadow.
    Color lit(double amount, {Color? glow}) {
      final base = glow == null ? primary : Color.lerp(primary, glow, 0.18)!;
      return Color.lerp(Colors.black, base, amount)!;
    }

    return switch (phase) {
      SkyPhase.dawn => (
        sky: [
          tone(0.35, 0.42),
          tone(0.32, 0.68),
          tone(0.8, 0.82, atHue: warm),
        ],
        top: lit(0.78, glow: const Color(0xFFFFB07A)),
        front: tone(0.4, 0.46),
        side: tone(0.42, 0.32),
      ),
      SkyPhase.day => (
        sky: [tone(0.55, 0.44), tone(0.6, 0.62), tone(0.55, 0.82)],
        top: lit(0.8),
        front: tone(0.5, 0.46),
        side: tone(0.5, 0.32),
      ),
      SkyPhase.dusk => (
        sky: [
          tone(0.4, 0.1),
          tone(0.35, 0.28),
          tone(0.35, 0.52, atHue: warm),
        ],
        top: lit(0.92, glow: const Color(0xFFFFC8A8)),
        front: tone(0.42, 0.52),
        side: tone(0.44, 0.34),
      ),
      SkyPhase.night => (
        sky: [tone(0.45, 0.06), tone(0.42, 0.13), tone(0.36, 0.22)],
        top: lit(0.9),
        front: tone(0.42, 0.5),
        side: tone(0.44, 0.32),
      ),
    };
  }

  @override
  IsoPalette copyWith({
    double? hue,
    double? strength,
    Color? primary,
    Color? voidColor,
    bool? isVoidDark,
    Color? blockFace,
    Color? blockBottom,
    Color? blockSide,
    Color? grid,
  }) => IsoPalette(
    hue: hue ?? this.hue,
    strength: strength ?? this.strength,
    primary: primary ?? this.primary,
    voidColor: voidColor ?? this.voidColor,
    isVoidDark: isVoidDark ?? this.isVoidDark,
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
      primary: Color.lerp(primary, other.primary, t)!,
      voidColor: Color.lerp(voidColor, other.voidColor, t)!,
      isVoidDark: t < 0.5 ? isVoidDark : other.isVoidDark,
      blockFace: Color.lerp(blockFace, other.blockFace, t)!,
      blockBottom: Color.lerp(blockBottom, other.blockBottom, t)!,
      blockSide: Color.lerp(blockSide, other.blockSide, t)!,
      grid: Color.lerp(grid, other.grid, t)!,
    );
  }
}
