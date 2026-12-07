// SPDX-License-Identifier: GPL-3.0-or-later

/// The app's look: light or dark, and the accent color the user chose.
library;

import 'package:material_ui/material_ui.dart';

import 'iso_palette.dart';
import 'widgets/iso_block_border.dart';

/// One accent color the user can pick.
class AccentChoice {
  /// Creates a choice named [name] with [color].
  const AccentChoice(this.name, this.color);

  /// The color's name, read out by screen readers.
  final String name;

  /// The color itself.
  final Color color;
}

/// The colors offered for the accent and for habits, around the color
/// wheel from red to pink, then brown and gray. Any other color can be
/// picked from the wheel (see `color_wheel.dart`).
const List<AccentChoice> accentChoices = [
  AccentChoice('Silver', silverColor),
  AccentChoice('Red', Color(0xFFE53935)),
  AccentChoice('Deep orange', Color(0xFFF4511E)),
  AccentChoice('Orange', Color(0xFFFB8C00)),
  AccentChoice('Amber', Color(0xFFFFB300)),
  AccentChoice('Lime', Color(0xFFC0CA33)),
  AccentChoice('Light green', Color(0xFF7CB342)),
  AccentChoice('Green', Color(0xFF43A047)),
  AccentChoice('Teal', Color(0xFF00897B)),
  AccentChoice('Cyan', Color(0xFF00ACC1)),
  AccentChoice('Blue', Color(0xFF1E88E5)),
  AccentChoice('Indigo', Color(0xFF3949AB)),
  AccentChoice('Deep purple', Color(0xFF5E35B1)),
  AccentChoice('Purple', Color(0xFF8E24AA)),
  AccentChoice('Pink', Color(0xFFD81B60)),
  AccentChoice('Brown', Color(0xFF6D4C41)),
  AccentChoice('Gray', Color(0xFF757575)),
];

/// Whether [color] is one of [accentChoices].
bool isPresetColor(Color color) =>
    accentChoices.any((choice) => choice.color.toARGB32() == color.toARGB32());

/// Silver: the lit tops of the Home header's cells, and the default
/// accent.
const Color silverColor = Color(0xFFC3CBDA);

/// The accent color until the user picks one: silver, the tops of the
/// header's cells.
const Color defaultAccentColor = silverColor;

/// The saved accent setting meaning "use the phone's system color".
const String systemAccentSetting = 'system';

/// Works out which accent color to use.
///
/// [savedSetting] is the setting from `settings.json`: `system`, a
/// `#RRGGBB` color, or null if never set. [systemAccent] is the phone's
/// own accent, or null if it has none. Until the user picks a color,
/// silver is used, the color of the Home header's cells; the phone's
/// color only when chosen.
Color chooseAccentColor(String? savedSetting, Color? systemAccent) {
  if (savedSetting == null) {
    return defaultAccentColor;
  }
  if (savedSetting == systemAccentSetting) {
    return systemAccent ?? defaultAccentColor;
  }
  return parseAccentColor(savedSetting);
}

/// Returns true if the system color is in use (see [chooseAccentColor]).
bool usesSystemAccent(String? savedSetting, Color? systemAccent) =>
    savedSetting == systemAccentSetting && systemAccent != null;

/// Matches a color written as `#RRGGBB`.
final RegExp _hexColorPattern = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// Reads a color saved by [accentColorToHex]. Returns
/// [defaultAccentColor] if [hex] is missing or not a `#RRGGBB` color.
Color parseAccentColor(String? hex) => parseHexColor(hex) ?? defaultAccentColor;

/// Reads a color written as `#RRGGBB`. Returns null if [hex] is not
/// one, for example missing or from a tool that wrote something else.
Color? parseHexColor(Object? hex) {
  if (hex is! String || !_hexColorPattern.hasMatch(hex)) {
    return null;
  }
  final rgb = int.parse(hex.substring(1), radix: 16);
  return Color(0xFF000000 | rgb);
}

/// Writes [color] as `#RRGGBB`, for saving in the settings file.
String accentColorToHex(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// Reads a theme mode saved by its name (`system`, `light` or `dark`).
/// Anything else means [ThemeMode.system].
ThemeMode parseThemeMode(String? name) {
  for (final mode in ThemeMode.values) {
    if (mode.name == name) {
      return mode;
    }
  }
  return ThemeMode.system;
}

/// The main text color in dark mode: a soft, slightly cool white (about
/// 90 % of white), which reads clearly on the navy without the glare of
/// pure white.
const Color darkText = Color(0xFFE4E8EF);

/// The corner radius of every control: fields, buttons, choices. Zero:
/// the app is drawn in the isometric launcher icon's style, all sharp
/// corners and straight edges, with nothing rounded.
const double controlRadius = 0;

/// The corner radius of cards: zero, as for controls.
const double cardRadius = 0;

/// Builds the app's theme from the [accent] color, light or dark.
///
/// Flutter works out a full set of colors from the accent: a main
/// color for buttons, plus "container" colors for other things. Left
/// alone, those come out as several different shades (for example
/// bright orange, pale peach and brown), which looks unrelated. So every
/// accent-colored part uses the one main color here, and what is
/// selected (the open tab, the chosen option) gets a faint wash of it.
/// Nothing else is tinted: secondary buttons and saved values are a
/// neutral gray.
///
/// The main color is the accent as chosen, so what is picked is what the
/// app shows; only a color too faint to read on the cards is made just
/// lighter or darker, keeping its hue (see [readableOn]). The other
/// colors (outlines, errors, surfaces' tints) are worked out from it by
/// Flutter. See `lib/core/widgets/section_card.dart` for the rest of the
/// look.
///
/// The phone's system color is used the same way, at full strength,
/// rather than as Android's pastel ("tonal spot") version of it.
///
/// In dark mode, text is a soft white ([darkText]) rather than the
/// theme's tinted off-white: clear, without the glare of pure white.
/// The dark background is a very
/// deep navy, the night sky of the Home landscape, so every screen
/// belongs with it and cards stand out from the page. With [trueBlack],
/// the background is true black instead (which saves power on OLED
/// screens), and cards are the darkest grays that still show their
/// edges.
ThemeData buildTheme(
  Color accent,
  Brightness brightness, {
  Color secondary = defaultSecondaryColor,
  bool trueBlack = false,
}) {
  final generated = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
    // "Fidelity" keeps the worked-out colors close to the one chosen,
    // at full strength: Android's own "tonal spot" turns most colors
    // into soft pastels, which looked washed out.
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  final isDark = brightness == Brightness.dark;
  // The isometric world, from the accent: the page is its void, cards
  // are blocks in it (see `iso_palette.dart`).
  final iso = IsoPalette.from(
    accent,
    secondary: secondary,
    isDark: isDark,
    trueBlack: trueBlack,
  );
  Color shade(double lightness) =>
      HSLColor.fromAHSL(1, iso.hue, 0.3 * iso.strength, lightness).toColor();
  final page = iso.voidColor;
  final card = iso.blockFace;
  // The main color is the one chosen, as it is: what is picked is what
  // the app shows. Only a color too faint to read on the cards (silver
  // on white, a dark green on navy) is made just lighter or darker until
  // it reads, keeping its hue; most colors are not changed at all.
  final main = readableOn(accent, card);
  // Black or white on it, whichever reads better.
  const ink = Color(0xFF14161C);
  final onMain = contrastRatio(ink, main) >= contrastRatio(Colors.white, main)
      ? ink
      : Colors.white;
  final raised = isDark
      ? (trueBlack ? shade(0.13) : shade(0.19))
      : generated.surfaceContainerHigh;
  // The accent is kept for what is chosen or acted on. A selected
  // choice gets this faint wash of it; nothing else is tinted.
  final selected = Color.alphaBlend(main.withValues(alpha: 0.12), card);
  // The bottom bar: a surface of its own, unlike the cards, so a card
  // going under it is plainly cut off: a deeper wash of the accent in
  // light mode, darker than the page in dark mode.
  final bar = isDark ? (trueBlack ? Colors.black : shade(0.045)) : shade(0.89);
  final colorScheme = generated.copyWith(
    // Main text a soft white in dark mode: pure white glares on the
    // navy; gray text stays gray.
    onSurface: isDark ? darkText : null,
    surface: page,
    surfaceContainerLowest: isDark ? bar : Colors.white,
    surfaceContainerLow: isDark ? shade(trueBlack ? 0.06 : 0.1) : null,
    surfaceContainer: card,
    surfaceContainerHigh: raised,
    surfaceContainerHighest: isDark ? shade(trueBlack ? 0.17 : 0.24) : null,
    primary: main,
    onPrimary: onMain,
    primaryContainer: main,
    onPrimaryContainer: onMain,
    secondary: main,
    onSecondary: onMain,
    // Secondary buttons and saved values: a neutral gray fill, not a
    // pastel of the accent, so the accent still means something.
    secondaryContainer: raised,
    onSecondaryContainer: isDark ? darkText : generated.onSurface,
  );
  // Card edges: a hairline, so cards separate from the page without a
  // shadow.
  final edge = isDark
      ? Colors.white.withValues(alpha: 0.08)
      : generated.outlineVariant;
  // Sharp corners on everything (see [controlRadius]).
  const controlShape = RoundedRectangleBorder();
  // Buttons are small cells of the header: their face in the primary
  // color, their sides in the secondary, as the cards' are.
  final buttonBlock = IsoBlockBorder(
    depth: 3,
    sideColor: iso.blockSide,
    bottomColor: iso.blockBottom,
  );
  final theme = ThemeData(
    colorScheme: colorScheme,
    extensions: [iso],
    // Standard density: every button and icon button can be tapped over
    // at least 48 × 48, as Android's accessibility guidance asks. (Compact
    // density shrank them to 40, which an accessibility check showed.)
    // Buttons still look the same size; the extra is room around them.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    // Every text field gets an outline, so anything the user can change
    // looks the same on every screen. A quiet outline at rest, so a form
    // full of fields is not heavy; the accent, thicker, while typing.
    inputDecorationTheme: InputDecorationTheme(
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(controlRadius)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(controlRadius)),
        borderSide: BorderSide(
          color: colorScheme.outline.withValues(alpha: 0.6),
        ),
      ),
      isDense: true,
      // Fields are white (the card color), so one on the gray page
      // looks like a field, not a hole.
      filled: true,
      fillColor: card,
      // Dense, but padded to the 48 that a tap target needs.
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      // The label always sits on the border, so a field's unit ("kcal")
      // and example ("2 slices") show before anything is typed.
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    // Choices (Female/Male, Grams/Milliliters): the chosen one filled
    // with the selected wash and its label in the accent, the others
    // plain with a quieter label, so the choice is what stands out.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? selected
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              // In light mode, the accent made just dark enough to read
              // as text (4.5:1) on the selected wash.
              ? (isDark
                    ? Colors.white
                    : readableOn(main, selected, minimum: textContrast))
              : colorScheme.onSurfaceVariant,
        ),
        side: WidgetStatePropertyAll(
          BorderSide(color: colorScheme.outline.withValues(alpha: 0.6)),
        ),
        shape: WidgetStatePropertyAll(controlShape),
      ),
    ),
    // The open tab: the selected wash behind its icon, as for any other
    // choice.
    navigationBarTheme: NavigationBarThemeData(
      // A stronger wash than elsewhere, to show on the bar's own tint.
      indicatorColor: Color.alphaBlend(
        main.withValues(alpha: isDark ? 0.28 : 0.2),
        bar,
      ),
      // Its own surface, set apart from the tinted page and the white
      // cards (see the border in `home_screen.dart`).
      backgroundColor: bar,
      elevation: 0,
      indicatorShape: controlShape,
    ),
    // The side rail (in landscape) is the bottom bar turned on its side:
    // the same surface and the same indicator.
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: bar,
      indicatorColor: Color.alphaBlend(
        main.withValues(alpha: isDark ? 0.28 : 0.2),
        bar,
      ),
      indicatorShape: controlShape,
    ),
    // Everything Material would round, made sharp: the touch highlight
    // of icon buttons, dialogs, messages, menus, check boxes, progress
    // bars and the date picker's days.
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: controlShape),
    ),
    dialogTheme: const DialogThemeData(shape: controlShape),
    snackBarTheme: const SnackBarThemeData(shape: controlShape),
    popupMenuTheme: const PopupMenuThemeData(shape: controlShape),
    checkboxTheme: const CheckboxThemeData(shape: controlShape),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: colorScheme.inverseSurface),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      borderRadius: BorderRadius.zero,
      stopIndicatorRadius: 0,
    ),
    datePickerTheme: const DatePickerThemeData(
      shape: controlShape,
      dayShape: WidgetStatePropertyAll(controlShape),
    ),
    timePickerTheme: const TimePickerThemeData(
      shape: controlShape,
      hourMinuteShape: controlShape,
      dayPeriodShape: controlShape,
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: controlShape,
      collapsedShape: controlShape,
    ),
    // Buttons are small blocks too, with a shallower edge.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonBlock),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      // Edged in the accent, as the tinted buttons are, so it reads as
      // a button and not as a card.
      style: OutlinedButton.styleFrom(
        shape: buttonBlock,
        side: BorderSide(color: main.withValues(alpha: 0.6)),
        foregroundColor: colorScheme.onSurface,
      ),
    ),
    // Text buttons are small accent text: made readable (4.5:1).
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: controlShape,
        foregroundColor: readableOn(main, card, minimum: textContrast),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      visualDensity: VisualDensity.compact,
    ),
    // Flat cards with a hairline edge: white on a gray page in light
    // mode, a lighter navy in dark mode. No shadows.
    cardTheme: CardThemeData(
      elevation: 0,
      color: card,
      // A block in the void: its face, with a thin bottom and right
      // edge in the block colors (as the Home header's terraces).
      shape: IsoBlockBorder(
        side: BorderSide(color: edge),
        depth: 4,
        sideColor: iso.blockSide,
        bottomColor: iso.blockBottom,
      ),
    ),
    // Chips show logged things, such as a set of 20 reps. Filled with
    // a neutral gray, they look like data, never like an empty
    // text field.
    chipTheme: ChipThemeData(
      backgroundColor: raised,
      side: BorderSide.none,
      shape: controlShape,
    ),
    // A slightly lower title bar than Material's 64, so more of each
    // screen is content; the same on every screen.
    // It also keeps the page's color when content scrolls under it:
    // Material would switch it to a lighter gray, which looks like a
    // stray box (on the Habits grid in landscape, for example). A plain
    // color here is used whether or not anything is under it.
    appBarTheme: AppBarTheme(
      toolbarHeight: 52,
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      // A button at the end of the bar lines up with the cards' right
      // edge, as the title lines up with their left.
      actionsPadding: const EdgeInsets.only(right: 16),
    ),
  );
  return theme.copyWith(
    textTheme: _withTabularDigits(_withTypeScale(theme.textTheme)),
  );
}

/// The app's type scale: Material's sizes, with weights that make a
/// hierarchy. Big numbers and titles are semibold (600), so the eye
/// finds them first; body text stays regular; small labels medium.
///
/// | Role | Style | Size / weight |
/// | --- | --- | --- |
/// | Big number (Home tiles, the day's total) | `headlineSmall` | 26 / 600 |
/// | Screen title | `titleLarge` | 22 / 600 |
/// | Section and card title | `titleMedium` | 16 / 600 |
/// | Value in a row | `titleSmall` | 14 / 600 |
/// | Body | `bodyMedium` | 14 / 400 |
/// | Label, caption | `labelMedium` | 12 / 500 |
TextTheme _withTypeScale(TextTheme textTheme) {
  TextStyle? semibold(TextStyle? style) =>
      style?.copyWith(fontWeight: FontWeight.w600);
  return textTheme.copyWith(
    headlineSmall: semibold(textTheme.headlineSmall)?.copyWith(fontSize: 26),
    titleLarge: semibold(textTheme.titleLarge),
    titleMedium: semibold(textTheme.titleMedium),
    titleSmall: semibold(textTheme.titleSmall),
  );
}

/// Gives every text style digits of equal width, so numbers line up in
/// columns and a value that changes ("25 min ago") does not shift
/// sideways; and small labels normal letter spacing.
TextTheme _withTabularDigits(TextTheme textTheme) {
  TextStyle? tabular(TextStyle? style) =>
      style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  return textTheme.copyWith(
    displayLarge: tabular(textTheme.displayLarge),
    displayMedium: tabular(textTheme.displayMedium),
    displaySmall: tabular(textTheme.displaySmall),
    headlineLarge: tabular(textTheme.headlineLarge),
    headlineMedium: tabular(textTheme.headlineMedium),
    headlineSmall: tabular(textTheme.headlineSmall),
    titleLarge: tabular(textTheme.titleLarge),
    titleMedium: tabular(textTheme.titleMedium),
    titleSmall: tabular(textTheme.titleSmall),
    bodyLarge: tabular(textTheme.bodyLarge),
    bodyMedium: tabular(textTheme.bodyMedium),
    bodySmall: tabular(textTheme.bodySmall),
    labelLarge: tabular(textTheme.labelLarge),
    // Material spaces these small labels out (0.5), which looks forced
    // on ordinary words ("Counted in", "Space used"). Nearly normal
    // spacing here; headings in capitals set their own, wider.
    labelMedium: tabular(textTheme.labelMedium)?.copyWith(letterSpacing: 0.1),
    labelSmall: tabular(textTheme.labelSmall)?.copyWith(letterSpacing: 0.1),
  );
}

/// A habit color as the app really shows it in [theme]: made readable
/// on the cards (see [readableOn]). Swatches for habits show this.
Color habitColorAsShown(Color color, ThemeData theme) =>
    readableOn(color, theme.colorScheme.surfaceContainer);

/// The contrast that marks and large text need against their background
/// (WCAG's level for graphics and large text).
const double readableContrast = 3;

/// The contrast ordinary text needs against its background (WCAG's level
/// for text, 1.4.3).
const double textContrast = 4.5;

/// [color], made only as much lighter or darker as it takes to stand out
/// against [background] by at least [minimum]: [readableContrast] (3:1)
/// for marks and large text, [textContrast] (4.5:1) for ordinary text. Its hue stays,
/// so a habit's color is still its own: on a light card a yellow
/// becomes a deeper yellow, on a dark card a navy becomes a brighter
/// blue. A color that already stands out is returned as it is.
Color readableOn(
  Color color,
  Color background, {
  double minimum = readableContrast,
}) {
  final isDarkBackground = background.computeLuminance() < 0.5;
  var hsl = HSLColor.fromColor(color);
  // Small steps towards white on dark, towards black on light; at most
  // twenty, which covers the whole range of lightness.
  for (var step = 0; step < 20; step++) {
    if (contrastRatio(hsl.toColor(), background) >= minimum) {
      break;
    }
    final lightness = hsl.lightness + (isDarkBackground ? 0.05 : -0.05);
    hsl = hsl.withLightness(lightness.clamp(0.0, 1.0));
  }
  return hsl.toColor();
}

/// The accent as small text on [background]: as chosen if it reads
/// there (4.5:1, the level small text needs), else made just lighter or
/// darker. The accent itself only promises 3:1 on the cards, enough for
/// icons, fills and large text.
Color accentTextOn(ThemeData theme, Color background) =>
    readableOn(theme.colorScheme.primary, background, minimum: textContrast);

/// How much two colors differ in brightness, from 1 (the same) to 21
/// (black on white), as WCAG defines it.
double contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}
