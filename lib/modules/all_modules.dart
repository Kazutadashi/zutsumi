// SPDX-License-Identifier: GPL-3.0-or-later

/// The list of modules the app shows.
///
/// This is the only place that knows every module. To add a module,
/// create its folder in `lib/modules/` and add it to this list; nothing
/// else needs to change.
library;

import '../core/app_state.dart';
import '../core/demo/demo_plan.dart';
import '../core/module.dart';
import 'exercise/exercise_module.dart';
import 'food/food_module.dart';
import 'habits/habits_module.dart';
import 'sleep/sleep_module.dart';

/// Every module, in the order shown on the home screen.
const List<ZutsumiModule> allModules = [
  HabitsModule(),
  FoodModule(),
  ExerciseModule(),
  SleepModule(),
];

/// The demo's made-up data from every module, ending at [now], as files
/// by their path in the data folder. See `demo_plan.dart`.
Map<String, String> demoFilesForAllModules(DateTime now) {
  final plan = DemoPlan(now: now);
  final events = [for (final module in allModules) ...module.demoEvents(plan)];
  return demoFiles(plan, events);
}

/// Starts the demo with every module's made-up data, ending now.
Future<void> startDemo(AppState appState) {
  return appState.startDemo(demoFilesForAllModules(DateTime.now()));
}
