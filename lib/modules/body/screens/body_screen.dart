// SPDX-License-Identifier: GPL-3.0-or-later

/// The screen for body details, weight, and the daily calorie limit.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/units.dart';
import '../../../core/ui/choice_tabs.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../body_actions.dart';
import '../body_log.dart';
import '../bmr.dart';
import 'sources_screen.dart';
import 'weight_row.dart';
import '../../../core/ui/section.dart';

/// Three sections, top to bottom: about you (sex, year of birth, height);
/// your weight today, with the last few weighings; and the daily
/// calories: the BMR worked out from them, the energy used in a day at
/// each activity level, and the limit you set.
class BodyScreen extends StatelessWidget {
  /// Creates the screen.
  const BodyScreen({super.key, required this.appState});

  /// The app-wide state, with the event log.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: ScreenHeader(
          title: 'Body and calories',
          hasBack: true,
          // How the numbers are worked out, with sources.
          action: HeaderAction(
            icon: Icons.info_outline,
            tooltip: 'How these are worked out',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => const SourcesScreen(),
              ),
            ),
          ),
        ),
        body: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final log = BodyLog.of(appState);
            final date = formatDate(today());
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                _ProfileSection(appState: appState, log: log),
                _WeightSection(appState: appState, log: log, date: date),
                _CaloriesSection(log: log, date: date),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Today's weight, typed in as on the Food tab, and the last few
/// weighings under it.
class _WeightSection extends StatelessWidget {
  const _WeightSection({
    required this.appState,
    required this.log,
    required this.date,
  });

  final AppState appState;
  final BodyLog log;
  final String date;

  @override
  Widget build(BuildContext context) {
    final earlier = [
      for (final weight in log.weights.reversed)
        if (!weight.isDeleted && weight.date.compareTo(date) < 0) weight,
    ].take(5);
    return Section(
      label: 'Weight',
      children: [
        WeightRow(
          key: ValueKey('weight $date'),
          appState: appState,
          log: log,
          date: date,
        ),
        for (final weight in earlier)
          ListRow(
            name: describeDayOf(weight.date),
            isMuted: true,
            trailing: Figure(
              number: formatAmount(
                roundToTenth(weightInShownUnit(weight.weightKg)),
              ),
              unit: weightUnit,
            ),
          ),
      ],
    );
  }
}

/// Sex, year of birth and height: set once, changed rarely.
class _ProfileSection extends StatefulWidget {
  const _ProfileSection({required this.appState, required this.log});

  final AppState appState;
  final BodyLog log;

  @override
  State<_ProfileSection> createState() => _ProfileSectionState();
}

class _ProfileSectionState extends State<_ProfileSection> {
  late Sex? _sex = widget.log.sex;
  late final TextEditingController _birthYear = TextEditingController(
    text: widget.log.birthYear?.toString() ?? '',
  );
  // Height in cm, or in feet and inches with imperial units.
  late final TextEditingController _height = TextEditingController(
    text: widget.log.heightCm == null ? '' : formatAmount(widget.log.heightCm!),
  );
  late final TextEditingController _feet = TextEditingController(
    text: widget.log.heightCm == null
        ? ''
        : '${feetAndInches(widget.log.heightCm!).$1}',
  );
  late final TextEditingController _inches = TextEditingController(
    text: widget.log.heightCm == null
        ? ''
        : '${feetAndInches(widget.log.heightCm!).$2}',
  );
  String? _problem;

  @override
  void dispose() {
    _birthYear.dispose();
    _height.dispose();
    _feet.dispose();
    _inches.dispose();
    super.dispose();
  }

  /// The height typed in feet and inches, in centimeters, or null.
  double? _imperialHeight() {
    final feet = int.tryParse(_feet.text.trim()) ?? 0;
    final inches =
        double.tryParse(_inches.text.trim().replaceAll(',', '.')) ?? 0;
    if (feet <= 0 && inches <= 0) {
      return null;
    }
    return centimetersFrom(feet, inches);
  }

  /// Whether what is on screen is what was last saved, so the button
  /// can say "Saved", as the weight and limit buttons do.
  bool get _isSaved {
    final log = widget.log;
    final heightCm = log.heightCm;
    if (log.sex == null || log.birthYear == null || heightCm == null) {
      return false;
    }
    final height = showImperialUnits
        ? _imperialHeight()
        : parsePositive(_height.text);
    return _sex == log.sex &&
        int.tryParse(_birthYear.text.trim()) == log.birthYear &&
        height != null &&
        (height - heightCm).abs() < 0.05;
  }

  Future<void> _save() async {
    final sex = _sex;
    final year = int.tryParse(_birthYear.text.trim());
    final height = showImperialUnits
        ? _imperialHeight()
        : parsePositive(_height.text);
    final thisYear = DateTime.now().year;
    if (sex == null ||
        year == null ||
        year < 1900 ||
        year > thisYear ||
        height == null ||
        height > 300) {
      setState(
        () =>
            _problem = 'Choose a sex, and enter a year of birth and a height.',
      );
      return;
    }
    setState(() => _problem = null);
    HapticFeedback.selectionClick();
    await saveOrShowError(
      context,
      () =>
          BodyActions(widget.appState)
              .saveProfile(sex: sex, birthYear: year, heightCm: height),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Redraw on each change, so Saved turns back into Save.
    void changed(String _) => setState(() {});
    return Section(
      label: 'About you',
      isFirst: true,
      children: [
        ChoiceRow<Sex?>(
          name: 'Sex',
          choices: const [(Sex.female, 'Female'), (Sex.male, 'Male')],
          selected: _sex,
          onChanged: (sex) => setState(() => _sex = sex),
        ),
        NumberEntryRow(
          name: 'Year of birth',
          controller: _birthYear,
          unit: '',
          placeholder: '----',
          allowsDecimals: false,
          onChanged: changed,
        ),
        if (showImperialUnits) ...[
          NumberEntryRow(
            name: 'Height',
            controller: _feet,
            unit: 'ft',
            allowsDecimals: false,
            onChanged: changed,
          ),
          NumberEntryRow(
            name: 'and',
            controller: _inches,
            unit: 'in',
            onChanged: changed,
          ),
        ] else
          NumberEntryRow(
            name: 'Height',
            controller: _height,
            unit: 'cm',
            onChanged: changed,
          ),
        if (_problem != null) ProblemRow(_problem!),
        if (_isSaved)
          const ListRow(icon: Icons.check, name: 'Saved', isMuted: true)
        else
          ListRow.action(icon: Icons.check, name: 'Save', onTap: _save),
      ],
    );
  }
}

/// The BMR and the energy used in a day at each activity level: the
/// numbers that help choose a daily calorie limit. The limit itself is
/// set with the other daily goals, on the Food tab.
class _CaloriesSection extends StatelessWidget {
  const _CaloriesSection({required this.log, required this.date});

  final BodyLog log;
  final String date;

  @override
  Widget build(BuildContext context) {
    final birthYear = log.birthYear;
    final bmr = basalMetabolicRate(
      sex: log.sex,
      weightKg: log.weightAsOf(date),
      heightCm: log.heightCm,
      ageYears: birthYear == null ? null : DateTime.now().year - birthYear,
    );
    Widget kcal(double value) =>
        Figure(number: formatThousands(value.round()), unit: 'kcal');
    return Section(
      label: 'Daily calories',
      children: [
        if (bmr == null)
          const ListRow(name: 'Needs the details above', isMuted: true)
        else ...[
          ListRow(name: 'Burned at rest (BMR)', trailing: kcal(bmr)),
          // The energy used in a day, by activity.
          for (final level in ActivityLevel.values)
            ListRow(
              name: level.description,
              trailing: kcal(bmr * level.factor),
            ),
        ],
      ],
    );
  }
}

/// The Settings card that opens the body screen.
class BodySettingsCard extends StatelessWidget {
  /// Creates the card.
  const BodySettingsCard({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ListRow(
      icon: Icons.person_outline,
      name: 'Body and calories',
      opens: true,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => BodyScreen(appState: appState),
        ),
      ),
    );
  }
}
