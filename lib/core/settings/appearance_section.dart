// SPDX-License-Identifier: GPL-3.0-or-later

/// The part of the settings screen for the background (day, night or
/// black) and the two colors of the isometric world (see
/// `iso_palette.dart`).
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../iso_palette.dart';
import '../theme.dart';
import '../widgets/color_circles.dart';
import '../widgets/color_wheel.dart';
import '../widgets/section_card.dart';

/// Lets the user pick the background, the primary color and the
/// secondary color.
class AppearanceSection extends StatelessWidget {
  /// Creates the section.
  const AppearanceSection({super.key, required this.appState});

  /// The app-wide state, holding the saved choices.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final settings = appState.settings;
    final themeMode = parseThemeMode(settings?.themeMode);
    final systemAccent = appState.systemAccentColor;
    final isSystemChosen = usesSystemAccent(
      settings?.accentColor,
      systemAccent,
    );
    final accent = chooseAccentColor(settings?.accentColor, systemAccent);

    final swatches = <Widget>[
      // The phone's own color comes first, when it has one.
      if (systemAccent != null)
        ColorCircle(
          choice: AccentChoice('System', systemAccent),
          purpose: 'accent color',
          isSelected: isSystemChosen,
          icon: Icons.smartphone,
          onTap: () => appState.setAccentColor(systemAccentSetting),
        ),
      // Each color as it is: the app shows the color chosen.
      for (final choice in accentChoices)
        ColorCircle(
          choice: choice,
          purpose: 'accent color',
          isSelected:
              !isSystemChosen && choice.color.toARGB32() == accent.toARGB32(),
          onTap: () => appState.setAccentColor(accentColorToHex(choice.color)),
        ),
      // Any other color, from a wheel.
      CustomColorCircle(
        color: isSystemChosen || isPresetColor(accent) ? null : accent,
        purpose: 'accent color',
        onPicked: (color) => appState.setAccentColor(accentColorToHex(color)),
        asShown: (color) => color,
      ),
    ];

    // The secondary color: the sides of blocks, the void and the sky.
    // Shown as it is, since it is used as it is.
    final secondary =
        parseHexColor(settings?.secondaryColor) ?? defaultSecondaryColor;
    final secondaryChoices = [
      const AccentChoice('Blue', defaultSecondaryColor),
      for (final choice in accentChoices)
        if (choice.color != silverColor && choice.name != 'Blue') choice,
    ];
    final secondarySwatches = <Widget>[
      for (final choice in secondaryChoices)
        ColorCircle(
          choice: choice,
          purpose: 'secondary color',
          isSelected: choice.color.toARGB32() == secondary.toARGB32(),
          onTap: () =>
              appState.setSecondaryColor(accentColorToHex(choice.color)),
        ),
      CustomColorCircle(
        color:
            secondaryChoices.any(
              (choice) => choice.color.toARGB32() == secondary.toARGB32(),
            )
            ? null
            : secondary,
        purpose: 'secondary color',
        onPicked: (color) =>
            appState.setSecondaryColor(accentColorToHex(color)),
        asShown: (color) => color,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Background'),
        SegmentedButton<ThemeMode>(
          // Fill the card's width, like every other control.
          expandedInsets: EdgeInsets.zero,
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto),
              label: Text('System'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode),
              label: Text('Day'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode),
              label: Text('Night'),
            ),
          ],
          selected: {themeMode},
          showSelectedIcon: false,
          onSelectionChanged: (choice) =>
              appState.setThemeMode(choice.single.name),
        ),
        // For OLED screens: true black instead of the night's navy.
        // A square check box, not a round switch: the app has no round
        // shapes.
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Black at night'),
          subtitle: const Text('For OLED screens: saves power'),
          value: settings?.usesTrueBlack ?? false,
          onChanged: (value) => appState.setTrueBlack(value ?? false),
        ),
        // Waves across the landscape now and then; off for slower phones.
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Moving landscape'),
          subtitle: const Text('Off for slower phones'),
          value: settings?.movesLandscape ?? true,
          onChanged: (value) => appState.setMovingLandscape(value ?? true),
        ),
        const SizedBox(height: 20),
        const FieldLabel('Primary color'),
        ColorCircleGrid(circles: swatches),
        const SizedBox(height: 20),
        const FieldLabel('Secondary color'),
        ColorCircleGrid(circles: secondarySwatches),
        const SizedBox(height: 20),
        const FieldLabel('Units for body measurements'),
        SegmentedButton<bool>(
          expandedInsets: EdgeInsets.zero,
          segments: const [
            ButtonSegment(value: false, label: Text('Metric (kg, cm)')),
            ButtonSegment(value: true, label: Text('Imperial (lb, ft)')),
          ],
          selected: {settings?.usesImperialUnits ?? false},
          showSelectedIcon: false,
          onSelectionChanged: (choice) =>
              appState.setUnits(choice.single ? 'imperial' : 'metric'),
        ),
        const SizedBox(height: 20),
        const FieldLabel('Clock'),
        SegmentedButton<bool>(
          expandedInsets: EdgeInsets.zero,
          segments: [
            ButtonSegment(
              value: false,
              label: Text('24-hour (${_example(24)})'),
            ),
            ButtonSegment(
              value: true,
              label: Text('12-hour (${_example(12)})'),
            ),
          ],
          selected: {settings?.uses12HourClock ?? false},
          showSelectedIcon: false,
          onSelectionChanged: (choice) =>
              appState.setClockStyle(choice.single ? '12h' : '24h'),
        ),
      ],
    );
  }
}

/// An example time for the clock choice: `19:30` or `7:30 pm`.
String _example(int hours) => hours == 24 ? '19:30' : '7:30 pm';
