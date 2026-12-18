// SPDX-License-Identifier: GPL-3.0-or-later

/// The Appearance section of Settings: the background (day, night or
/// black), the two colors, the moving landscape, units and the clock.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../iso_palette.dart';
import '../theme.dart';
import '../ui/choice_tabs.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';
import '../widgets/color_circles.dart';
import '../widgets/color_wheel.dart';

/// The Appearance section, as rows.
class AppearanceSection extends StatelessWidget {
  /// Creates the section.
  const AppearanceSection({super.key, required this.appState});

  /// The app-wide state, holding the saved choices.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final settings = appState.settings;
    return Section(
      label: 'Appearance',
      children: [
        ChoiceRow<ThemeMode>(
          name: 'Background',
          choices: const [
            (ThemeMode.system, 'System'),
            (ThemeMode.light, 'Day'),
            (ThemeMode.dark, 'Night'),
          ],
          selected: parseThemeMode(settings?.themeMode),
          onChanged: (mode) => appState.setThemeMode(mode.name),
        ),
        _ColorRow(
          name: 'Color',
          purpose: 'color',
          choices: [
            // The app's own color first: in use until another is chosen.
            AccentChoice('Default', Palette.dark().accent),
            for (final choice in accentChoices)
              if (choice.color != silverColor) choice,
          ],
          systemColor: appState.systemAccentColor,
          saved: settings?.accentColor,
          fallback: Palette.dark().accent,
          onChosen: appState.setAccentColor,
        ),
        _ColorRow(
          name: 'Landscape',
          purpose: 'landscape color',
          choices: [
            const AccentChoice('Blue', defaultSecondaryColor),
            for (final choice in accentChoices)
              if (choice.color != silverColor && choice.name != 'Blue') choice,
          ],
          saved: settings?.secondaryColor,
          fallback: defaultSecondaryColor,
          onChosen: appState.setSecondaryColor,
        ),
        // For OLED screens: true black instead of the night's navy.
        _CheckRow(
          name: 'Black at night',
          detail: 'For OLED screens: saves power',
          value: settings?.usesTrueBlack ?? false,
          onChanged: appState.setTrueBlack,
        ),
        // Waves across the landscape now and then; off for slower phones.
        _CheckRow(
          name: 'Moving landscape',
          detail: 'Off for slower phones',
          value: settings?.movesLandscape ?? true,
          onChanged: appState.setMovingLandscape,
        ),
        ChoiceRow<bool>(
          name: 'Units',
          choices: const [(false, 'kg, cm'), (true, 'lb, ft')],
          selected: settings?.usesImperialUnits ?? false,
          onChanged: (isImperial) =>
              appState.setUnits(isImperial ? 'imperial' : 'metric'),
        ),
        ChoiceRow<bool>(
          name: 'Clock',
          choices: const [(false, '19:30'), (true, '7:30 pm')],
          selected: settings?.uses12HourClock ?? false,
          onChanged: (is12Hour) =>
              appState.setClockStyle(is12Hour ? '12h' : '24h'),
        ),
      ],
    );
  }
}

/// A row that is on or off: its name, a quieter line, and a square
/// check box at the right (the app has no round switches). Pressing
/// anywhere on the row turns it over.
class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.name,
    required this.detail,
    required this.value,
    required this.onChanged,
  });

  final String name;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // One thing for a screen reader: "Black at night, checked".
    return MergeSemantics(
      child: ListRow(
        name: name,
        detail: detail,
        onTap: () => onChanged(!value),
        trailing: Checkbox(
          value: value,
          onChanged: (checked) => onChanged(checked ?? false),
        ),
      ),
    );
  }
}

/// A color to choose: its [name], then the colors in a grid, the one in
/// use marked, and last any other color from a wheel. With
/// [systemColor], the phone's own color comes first.
class _ColorRow extends StatelessWidget {
  const _ColorRow({
    required this.name,
    required this.purpose,
    required this.choices,
    required this.saved,
    required this.onChosen,
    this.systemColor,
    this.fallback,
  });

  final String name;

  /// What the color is for, read out with each one: `landscape color`.
  final String purpose;

  final List<AccentChoice> choices;

  /// The saved setting: `#RRGGBB`, `system`, or null if never chosen.
  final String? saved;

  /// Called with the setting to save.
  final ValueChanged<String> onChosen;

  /// The phone's own color, if it has one.
  final Color? systemColor;

  /// The color in use while none was chosen, if one of [choices] is.
  final Color? fallback;

  @override
  Widget build(BuildContext context) {
    final systemColor = this.systemColor;
    final isSystem = saved == systemAccentSetting && systemColor != null;
    final chosen = parseHexColor(saved) ?? fallback;
    bool isChosen(Color color) =>
        !isSystem && chosen?.toARGB32() == color.toARGB32();
    final isOther =
        chosen != null && !isSystem && !choices.any((c) => isChosen(c.color));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.x16,
        Space.x12,
        Space.x16,
        Space.x16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(name, style: TypeScale.of(context).body),
          const SizedBox(height: Space.x12),
          ColorCircleGrid(
            circles: [
              if (systemColor != null)
                ColorCircle(
                  choice: AccentChoice('System', systemColor),
                  purpose: purpose,
                  isSelected: isSystem,
                  icon: Icons.smartphone,
                  onTap: () => onChosen(systemAccentSetting),
                ),
              for (final choice in choices)
                ColorCircle(
                  choice: choice,
                  purpose: purpose,
                  isSelected: isChosen(choice.color),
                  onTap: () => onChosen(accentColorToHex(choice.color)),
                ),
              CustomColorCircle(
                color: isOther ? chosen : null,
                purpose: purpose,
                onPicked: (color) => onChosen(accentColorToHex(color)),
                asShown: (color) => color,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
