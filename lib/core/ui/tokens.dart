// SPDX-License-Identifier: GPL-3.0-or-later

/// The design's foundations, in one place: spacing, colors and type.
/// Every screen takes its measures from here and nowhere else, so the
/// whole app keeps one rhythm, one palette and one type scale.
///
/// The rules behind these values are in `docs/design.md`.
library;

import 'package:material_ui/material_ui.dart';

/// The spacing scale. Every gap, margin and padding is one of these.
abstract final class Space {
  /// Between a value and its unit, an icon and its word.
  static const double x4 = 4;

  /// Between a section's label and its first row; between controls in a
  /// row.
  static const double x8 = 8;

  /// Between a row's icon and its name.
  static const double x12 = 12;

  /// The page's side margin; a row's inner padding.
  static const double x16 = 16;

  /// Between sections.
  static const double x24 = 24;

  /// Before the first section, under a header.
  static const double x32 = 32;

  /// A row of one line: also the least size of anything pressed.
  static const double row = 48;

  /// A row of two lines.
  static const double row2 = 64;
}

/// The app's colors, as roles: what each color is for, never a hue
/// picked on the spot. One accent (the user's color, if they chose
/// one), used for what can be acted on and for the data's marks: bars,
/// chart lines, what is done; everything else is a step of gray.
@immutable
class Palette extends ThemeExtension<Palette> {
  /// Creates a palette.
  const Palette({
    required this.page,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text1,
    required this.text2,
    required this.text3,
    required this.accent,
    required this.onAccent,
    required this.warning,
    required this.error,
  });

  /// The dark palette: a near-black navy, with [trueBlack] true black
  /// (saves power on OLED screens at night).
  factory Palette.dark({bool trueBlack = false}) => Palette(
    page: trueBlack ? const Color(0xFF000000) : const Color(0xFF0B0E14),
    surface: trueBlack ? const Color(0xFF0D1017) : const Color(0xFF131824),
    raised: const Color(0xFF1B2231),
    line: const Color(0x1AFFFFFF),
    text1: const Color(0xFFE6E9EF),
    text2: const Color(0xFF9AA3B3),
    text3: const Color(0xFF636C7C),
    accent: const Color(0xFF4FC3D9),
    onAccent: const Color(0xFF06181C),
    warning: const Color(0xFFE0A955),
    error: const Color(0xFFEF7A7A),
  );

  /// The light palette.
  factory Palette.light() => const Palette(
    page: Color(0xFFF3F4F7),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE9ECF1),
    line: Color(0x1A000000),
    text1: Color(0xFF151A23),
    text2: Color(0xFF515A6A),
    text3: Color(0xFF868D99),
    accent: Color(0xFF086978),
    onAccent: Color(0xFFFFFFFF),
    warning: Color(0xFF8F6200),
    error: Color(0xFFB3261E),
  );

  /// The palette of the theme around [context]; without one (a theme
  /// not built by `buildAppTheme`, as in some tests), the default
  /// palette for the theme's brightness.
  static Palette of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<Palette>() ??
        (theme.brightness == Brightness.dark
            ? Palette.dark()
            : Palette.light());
  }

  /// The page: everything sits on it.
  final Color page;

  /// One step up from the page: the navigation bar, sheets, menus.
  final Color surface;

  /// One more step: a field being typed in, a pressed row.
  final Color raised;

  /// Hairlines between rows, and under fields.
  final Color line;

  /// Values and names: the text that matters.
  final Color text1;

  /// Labels, units, second lines.
  final Color text2;

  /// What is missing or disabled.
  final Color text3;

  /// What can be acted on, and what is selected or done.
  final Color accent;

  /// Text and icons on the accent.
  final Color onAccent;

  /// Something to notice: data from another device that is out of date.
  final Color warning;

  /// Something wrong.
  final Color error;

  @override
  Palette copyWith({Color? accent, Color? onAccent}) => Palette(
    page: page,
    surface: surface,
    raised: raised,
    line: line,
    text1: text1,
    text2: text2,
    text3: text3,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    warning: warning,
    error: error,
  );

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      page: mix(page, other.page),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      line: mix(line, other.line),
      text1: mix(text1, other.text1),
      text2: mix(text2, other.text2),
      text3: mix(text3, other.text3),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      warning: mix(warning, other.warning),
      error: mix(error, other.error),
    );
  }
}

/// The sans-serif family: IBM Plex Sans, bundled (see `assets/fonts`).
const String sansFamily = 'IBM Plex Sans';

/// The monospaced family, for times and raw data: IBM Plex Mono.
const String monoFamily = 'IBM Plex Mono';

/// The type scale: six styles, each with one job. Nothing is sized by
/// feel. Plex's digits are all one width, so numbers line up in
/// columns.
@immutable
class TypeScale extends ThemeExtension<TypeScale> {
  /// Creates the scale, its text in [ink] (labels and small text in
  /// [quiet]).
  factory TypeScale.withColors({required Color ink, required Color quiet}) {
    return TypeScale._(
      hero: TextStyle(
        fontFamily: sansFamily,
        fontSize: 40,
        fontWeight: FontWeight.w300,
        height: 1.1,
        letterSpacing: -0.5,
        color: ink,
      ),
      value: TextStyle(
        fontFamily: sansFamily,
        fontSize: 20,
        fontWeight: FontWeight.w500,
        height: 1.2,
        color: ink,
      ),
      title: TextStyle(
        fontFamily: sansFamily,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.2,
        color: ink,
      ),
      body: TextStyle(
        fontFamily: sansFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: ink,
      ),
      label: TextStyle(
        fontFamily: sansFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: 1.2,
        color: quiet,
      ),
      small: TextStyle(
        fontFamily: sansFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.3,
        color: quiet,
      ),
      mono: TextStyle(
        fontFamily: monoFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.3,
        color: quiet,
      ),
    );
  }

  const TypeScale._({
    required this.hero,
    required this.value,
    required this.title,
    required this.body,
    required this.label,
    required this.small,
    required this.mono,
  });

  /// The type scale of the theme around [context]; without one, the
  /// scale in the default palette's colors (see [Palette.of]).
  static TypeScale of(BuildContext context) {
    final scale = Theme.of(context).extension<TypeScale>();
    if (scale != null) {
      return scale;
    }
    final palette = Palette.of(context);
    return TypeScale.withColors(ink: palette.text1, quiet: palette.text2);
  }

  /// The one figure a screen is about, such as the hours slept: 40,
  /// light.
  final TextStyle hero;

  /// A row's number: 20, medium.
  final TextStyle value;

  /// A screen's title: 20, semibold.
  final TextStyle title;

  /// Names and text: 15, regular.
  final TextStyle body;

  /// Section labels and column heads, in capitals: 11, semibold, spaced.
  final TextStyle label;

  /// Units and second lines: 12, muted.
  final TextStyle small;

  /// Times and raw data in the monospaced voice: 12, muted.
  final TextStyle mono;

  @override
  TypeScale copyWith() => this;

  @override
  TypeScale lerp(TypeScale? other, double t) {
    if (other == null) {
      return this;
    }
    TextStyle mix(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return TypeScale._(
      hero: mix(hero, other.hero),
      value: mix(value, other.value),
      title: mix(title, other.title),
      body: mix(body, other.body),
      label: mix(label, other.label),
      small: mix(small, other.small),
      mono: mix(mono, other.mono),
    );
  }
}

/// The animation times: quick for a change in place, a little longer
/// for moving between screens.
abstract final class Motion {
  /// A value changing in place, such as a saved set's flash.
  static const Duration quick = Duration(milliseconds: 150);

  /// A screen or a section moving.
  static const Duration move = Duration(milliseconds: 250);
}
