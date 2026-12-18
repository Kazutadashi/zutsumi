// SPDX-License-Identifier: GPL-3.0-or-later

/// The app's theme: the foundations in `tokens.dart` applied to
/// Flutter's own widgets (buttons, fields, dialogs, pickers, the
/// navigation bar), so a built-in widget looks like the app's own.
library;

import 'package:material_ui/material_ui.dart';

import '../iso_palette.dart';
import '../theme.dart' show readableOn, textContrast;
import 'page_fade.dart';
import 'tokens.dart';

/// Builds the theme, light or dark; with [trueBlack], the dark page is
/// true black. [accent] is the user's color, if they chose one: it
/// colors everything that has a color (the data's marks, the chosen,
/// what can be pressed), made just lighter or darker where it would not
/// read on the page. [secondary] colors the landscape.
///
/// Everything is square, flat and quiet: no shadows, no outlines around
/// groups, one accent. Material's generated colors are replaced by the
/// palette's roles, so no stray tint appears anywhere.
ThemeData buildAppTheme(
  Brightness brightness, {
  bool trueBlack = false,
  Color? accent,
  Color secondary = defaultSecondaryColor,
}) {
  final isDark = brightness == Brightness.dark;
  final base = isDark ? Palette.dark(trueBlack: trueBlack) : Palette.light();
  final palette = accent == null ? base : _withAccent(base, accent);
  final type = TypeScale.withColors(ink: palette.text1, quiet: palette.text2);
  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: palette.accent,
    onPrimary: palette.onAccent,
    primaryContainer: palette.raised,
    onPrimaryContainer: palette.text1,
    secondary: palette.accent,
    onSecondary: palette.onAccent,
    secondaryContainer: palette.raised,
    onSecondaryContainer: palette.text1,
    tertiary: palette.accent,
    onTertiary: palette.onAccent,
    error: palette.error,
    onError: palette.page,
    surface: palette.page,
    onSurface: palette.text1,
    onSurfaceVariant: palette.text2,
    surfaceContainerLowest: palette.page,
    surfaceContainerLow: palette.surface,
    surfaceContainer: palette.surface,
    surfaceContainerHigh: palette.raised,
    surfaceContainerHighest: palette.raised,
    outline: palette.text3,
    outlineVariant: palette.line,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: palette.text1,
    onInverseSurface: palette.page,
    inversePrimary: palette.accent,
    surfaceTint: Colors.transparent,
  );
  const square = RoundedRectangleBorder();
  // The line under a field: quiet at rest, the accent while typing.
  UnderlineInputBorder underline(Color color, double width) =>
      UnderlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: color, width: width),
      );
  final textTheme = _materialText(type, palette);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    fontFamily: sansFamily,
    textTheme: textTheme,
    // See-through: every page is drawn over the one landscape behind
    // the app (see LandscapeBackdrop).
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: palette.page,
    // The landscape takes the secondary color (see `iso_palette.dart`);
    // the rest of the app takes the palette.
    extensions: [
      palette,
      type,
      IsoPalette.from(
        palette.accent,
        secondary: secondary,
        isDark: isDark,
        trueBlack: trueBlack,
      ),
    ],
    // Screens cross-fade, so the landscape behind them never moves.
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const PageFadeTransitionsBuilder(),
      },
    ),
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkRipple.splashFactory,
    dividerTheme: DividerThemeData(color: palette.line, thickness: 1, space: 1),
    // A field is its value over a line: no box, no fill.
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: false,
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      border: underline(palette.text3, 1),
      enabledBorder: underline(palette.text3, 1),
      focusedBorder: underline(palette.accent, 2),
      errorBorder: underline(palette.error, 1),
      focusedErrorBorder: underline(palette.error, 2),
      labelStyle: type.small,
      floatingLabelStyle: type.small,
      hintStyle: type.value.copyWith(color: palette.text3),
      helperStyle: type.small,
      errorStyle: type.small.copyWith(color: palette.error),
      suffixStyle: type.small,
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: palette.accent,
      selectionColor: palette.accent.withValues(alpha: 0.3),
      selectionHandleColor: palette.accent,
    ),
    // The one main action of a screen: filled with the accent.
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        shape: square,
        minimumSize: const Size(64, Space.row),
        textStyle: textTheme.labelLarge,
        elevation: 0,
      ),
    ),
    // Every other action: the accent's word, no fill.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.accent,
        shape: square,
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.text1,
        shape: square,
        side: BorderSide(color: palette.text3),
        textStyle: textTheme.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: palette.text2,
        shape: square,
      ),
    ),
    // Choices (such as kg or lb): the chosen one in the accent's word on
    // the raised gray, the others plain.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(square),
        side: WidgetStatePropertyAll(BorderSide(color: palette.line)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.raised
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accent
              : palette.text2,
        ),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: square,
      side: BorderSide(color: palette.text2, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(palette.onAccent),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onAccent
            : palette.text2,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : palette.raised,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    // The tabs: no pill; the open one is the accent's icon and word.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: palette.page,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => type.small.copyWith(
          color: states.contains(WidgetState.selected)
              ? palette.accent
              : palette.text2,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w400,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 22,
          color: states.contains(WidgetState.selected)
              ? palette.accent
              : palette.text2,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: palette.page,
      indicatorColor: Colors.transparent,
      selectedIconTheme: IconThemeData(color: palette.accent),
      unselectedIconTheme: IconThemeData(color: palette.text2),
      selectedLabelTextStyle: type.small.copyWith(
        color: palette.accent,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: type.small,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: palette.text1,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      toolbarHeight: 56,
      titleTextStyle: type.title,
      actionsPadding: const EdgeInsets.only(right: Space.x8),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.x16),
      titleTextStyle: type.body,
      subtitleTextStyle: type.small,
      iconColor: palette.text2,
      minVerticalPadding: 8,
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: square,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: square,
      titleTextStyle: type.title,
      contentTextStyle: type.body,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: square,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: square,
      textStyle: type.body,
    ),
    // Undo and errors: a quiet strip above the tabs.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.raised,
      contentTextStyle: type.body,
      actionTextColor: palette.accent,
      shape: square,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: palette.raised),
      textStyle: type.small.copyWith(color: palette.text1),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.accent,
      linearTrackColor: palette.line,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: square,
      dayShape: const WidgetStatePropertyAll(square),
      todayBorder: BorderSide(color: palette.accent),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: palette.surface,
      shape: square,
      hourMinuteShape: square,
      dayPeriodShape: square,
      dialBackgroundColor: palette.raised,
      hourMinuteColor: palette.raised,
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: square,
      collapsedShape: square,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: palette.raised,
      side: BorderSide.none,
      shape: square,
      labelStyle: type.body,
    ),
  );
}

/// Material's text roles, for Flutter's own widgets, set from the type
/// scale: so a dialog, a picker or a list tile uses the same sizes as
/// the app's own text.
TextTheme _materialText(TypeScale type, Palette palette) {
  final quiet = palette.text2;
  return TextTheme(
    displayLarge: type.hero.copyWith(fontSize: 57),
    displayMedium: type.hero.copyWith(fontSize: 45),
    displaySmall: type.hero,
    headlineLarge: type.hero.copyWith(fontSize: 32),
    headlineMedium: type.hero.copyWith(fontSize: 28),
    headlineSmall: type.value.copyWith(fontSize: 24),
    titleLarge: type.title,
    titleMedium: type.body.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
    titleSmall: type.body.copyWith(fontSize: 14, fontWeight: FontWeight.w500),
    bodyLarge: type.body,
    bodyMedium: type.body.copyWith(fontSize: 14),
    bodySmall: type.small,
    labelLarge: type.body.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
    labelMedium: type.small.copyWith(fontWeight: FontWeight.w500),
    labelSmall: type.label.copyWith(color: quiet),
  );
}

/// [palette] with the user's [accent]: made just lighter or darker,
/// keeping its hue, until it reads as text on the page, with dark or
/// white text on it, whichever is clearer.
Palette _withAccent(Palette palette, Color accent) {
  final readable = readableOn(accent, palette.page, minimum: textContrast);
  return palette.copyWith(
    accent: readable,
    onAccent: readable.computeLuminance() > 0.3
        ? const Color(0xFF0B0E14)
        : const Color(0xFFFFFFFF),
  );
}
