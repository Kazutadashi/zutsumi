// SPDX-License-Identifier: GPL-3.0-or-later

/// The food module: a food diary and calorie tracker.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/dates.dart';
import '../../core/module.dart';
import 'screens/nutrient_goals_screen.dart';
import '../body/body_log.dart';
import '../body/screens/body_screen.dart';
import 'nutrients.dart';
import 'food_diary.dart';
import 'food_table.dart';
import 'screens/food_diary_screen.dart';
import 'food_charts.dart';
import 'food_demo.dart';
import '../../core/number_input.dart';
import '../../core/units.dart';
import '../../core/widgets/settings_rows.dart';

/// The food module, as seen by the core app.
class FoodModule extends ZutsumiModule {
  /// Creates the module.
  const FoodModule();

  @override
  String get moduleName => foodModuleName;

  @override
  String get title => 'Food';

  @override
  IconData get icon => Icons.restaurant;

  /// The energy eaten on [day] ("so far" today, or "of" the limit), with
  /// protein, carbs and fat as the mark, each against its daily amount;
  /// then how much is left (or when the last meal was, without a
  /// limit), and the daily average over the week before.
  @override
  HomeRow homeRow(AppState appState, DateTime day, DateTime now) {
    final diary = FoodDiary.of(appState);
    final date = formatDate(day);
    final entries = diary.entriesOn(date);
    if (entries.isEmpty) {
      final average = _averageEnergy(diary, day);
      return HomeRow(
        detail: average == null
            ? 'Nothing logged yet'
            : 'avg ${formatEnergy(average)}',
      );
    }
    final values = diary.totalOn(date).values;
    final target = BodyLog.of(appState).energyTargetOn(date);
    final energy = values[energyKey] ?? 0;
    // With a limit, how much is left (or over); then protein, carbs and
    // fat, when known (quick entries have none).
    String grams(String key, String letter) {
      final amount = values[key];
      return amount == null ? '' : '$letter ${amount.round()}';
    }

    final macros = [
      grams('proteins_g', 'P'),
      grams('carbohydrates_g', 'C'),
      grams('fat_g', 'F'),
    ].where((part) => part.isNotEmpty).join('  ');
    return HomeRow(
      number: formatThousands(energy.round()),
      unit: 'kcal',
      detail: [
        if (target != null)
          energy <= target
              ? '${formatThousands((target - energy).round())} left'
              : '${formatThousands((energy - target).round())} over',
        if (macros.isNotEmpty) macros,
      ].join(' · '),
    );
  }

  /// The energy eaten on each of the seven days, in kilocalories.
  @override
  List<WeekRow> weekRows(AppState appState, DateTime day) {
    final diary = FoodDiary.of(appState);
    // Nothing ever logged: no row yet, as for the other modules.
    if (diary.entries.isEmpty) {
      return const [];
    }
    final cells = [
      for (final column in weekEndingOn(day))
        if (diary.entriesOn(formatDate(column)).isEmpty)
          null
        else
          '${diary.totalOn(formatDate(column)).energyKcal.round()}',
    ];
    return [
      WeekRow(
        label: 'Food (kcal)',
        cells: cells,
        description: 'Energy eaten each day, in kilocalories',
      ),
    ];
  }

  /// Staying at or under the calorie limit, when there is one. It is
  /// met all day long until the day's food goes over, as the owner
  /// chose: a day is judged by what was eaten, not by being finished.
  @override
  List<DayGoal> dayGoals(AppState appState, DateTime day) {
    final date = formatDate(day);
    final limit = BodyLog.of(appState).energyTargetOn(date);
    final eaten = FoodDiary.of(appState).totalOn(date).energyKcal;
    return [
      DayGoal(
        title: 'Food',
        icon: Icon(icon),
        progress: limit == null ? null : (eaten <= limit ? 1 : 0),
        status: limit == null
            ? null
            : '${formatThousands(eaten.round())} of '
                  '${formatEnergy(limit)}',
        editor: _CalorieLimitField(appState: appState),
      ),
    ];
  }

  /// The food list: `tables/foods.csv`, one row per food.
  @override
  List<TableSpec> get tables => [foodTableSpec];

  /// Days with any food logged.
  @override
  Set<String> datesLogged(AppState appState) => {
    for (final entry in FoodDiary.of(appState).entries)
      if (!entry.isDeleted) entry.date,
  };

  /// Body details and the daily calorie limit: set there, and also
  /// reached from the Food page.
  @override
  Widget? buildSettingsCard(AppState appState) =>
      BodySettingsCard(appState: appState);

  @override
  Widget buildScreen(AppState appState) => FoodDiaryScreen(appState: appState);

  /// Energy eaten, on days with food logged, and weight, on days
  /// weighed (the body details live with Food).
  @override
  List<TrendMeasure> trendMeasures(AppState appState) {
    final diary = FoodDiary.of(appState);
    final body = BodyLog.of(appState);
    return [
      if (diary.entries.isNotEmpty)
        TrendMeasure(
          label: 'Food',
          valueOn: (date) => diary.entriesOn(date).isEmpty
              ? null
              : diary.totalOn(date).energyKcal,
          format: (kcal) => '${formatThousands(kcal.round())} kcal',
        ),
      if (body.weights.any((weight) => !weight.isDeleted))
        TrendMeasure(
          label: 'Weight',
          valueOn: (date) => body.weightOn(date)?.weightKg,
          format: formatWeight,
          // Weight moves slowly: 1 % (about 0.7 kg) is already a change.
          steadyWithin: 0.01,
        ),
    ];
  }

  @override
  List<ChartSpec> charts(AppState appState) => foodCharts(appState);

  @override
  List<DemoEvent> demoEvents(DemoPlan plan) => foodDemoEvents(plan);
}

/// The average energy a day over the week before [day], counting only
/// days with food logged (a day not logged is not a day without food);
/// null without any.
double? _averageEnergy(FoodDiary diary, DateTime day) {
  var total = 0.0;
  var loggedDays = 0;
  for (final before in daysBefore(day)) {
    final date = formatDate(before);
    if (diary.entriesOn(date).isNotEmpty) {
      total += diary.totalOn(date).energyKcal;
      loggedDays++;
    }
  }
  return loggedDays == 0 ? null : total / loggedDays;
}

/// The calorie limit, as a row that opens the food goals: the one place
/// it is set, with the other nutrition goals.
class _CalorieLimitField extends StatelessWidget {
  const _CalorieLimitField({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final limit = BodyLog.of(appState).energyTargetOn(formatDate(today()));
    return SettingsRow(
      icon: Icons.local_fire_department_outlined,
      title: 'Calorie limit',
      subtitle: limit == null ? 'None' : formatEnergy(limit),
      opensScreen: true,
      isInset: false,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => NutrientGoalsScreen(appState: appState),
        ),
      ),
    );
  }
}
