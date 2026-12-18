// SPDX-License-Identifier: GPL-3.0-or-later

/// The Appearance section of Settings: the background (day, night or
/// black), the moving landscape, units and the clock.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme.dart';
import '../ui/choice_tabs.dart';
import '../ui/section.dart';

/// The Appearance section, as rows. (The app has one designed accent
/// color, so there is no color to choose.)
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
