// SPDX-License-Identifier: GPL-3.0-or-later

/// What every module (habits, exercise, food, ...) offers the core app.
///
/// The core knows nothing about any specific module. It only shows the
/// modules listed in `lib/modules/all_modules.dart`, using this
/// interface.
library;

import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'charts/chart_data.dart';
import 'dates.dart';
import 'day_goal.dart';
import 'demo/demo_plan.dart';
import 'events/event.dart';
import 'tables/object_table.dart';
import 'trends.dart';
import 'widgets/info_tile.dart';

export 'charts/chart_data.dart';
export 'day_goal.dart';
export 'demo/demo_plan.dart' show DemoEvent, DemoPlan;
export 'tables/object_table.dart' show TableSpec;
export 'trends.dart' show TrendMeasure;
export 'widgets/info_tile.dart' show LabeledValues, TileDetail, TileRow;

/// A module: one area of the app, such as the food diary.
abstract class ZutsumiModule {
  /// Lets modules be constant, as in `allModules`.
  const ZutsumiModule();

  /// The module's name in event files, for example `food`. It must never
  /// change, because it is stored in every event the module writes.
  String get moduleName;

  /// The module's name on screen, for example `Food`. Home uses it as
  /// the label of the module's tile and of its row in the week grid.
  String get title;

  /// The icon shown next to the module's title.
  IconData get icon;

  /// The module's icon as a widget, for the tab bar, its Home tile and
  /// its cards. It is [icon] unless a module draws its own; either way it
  /// takes its size and color from the surrounding `IconTheme`.
  Widget buildIcon() => Icon(icon);

  /// The icon on the tab bar while the tab is not open: an outline, as
  /// Material's icons are. [buildIcon] (filled) shows on the open tab.
  Widget buildOutlinedIcon() => buildIcon();

  /// Builds the module's main screen.
  Widget buildScreen(AppState appState);

  /// The module's tile on Home for [day]: today's value, one small mark,
  /// and a line or two of gray text, the 7-day average last. See
  /// [HomeTile].
  ///
  /// [day] is today (see `currentDay` in `dates.dart`) unless the user
  /// looks back at another day on Home; then values worked out from the
  /// time ("3 h ago") become clock times. [now] is the current time;
  /// tests pass a fixed one.
  ///
  /// The tile keeps its shape whether or not anything was logged, with
  /// "–" as the value until something is, so Home never jumps.
  HomeTile homeTile(AppState appState, DateTime day, DateTime now);

  /// The module's rows in Home's week grid, usually one: one value for
  /// each of the seven days ending on [day], oldest first. Empty for no
  /// row.
  List<WeekRow> weekRows(AppState appState, DateTime day) => const [];

  /// The module's goals for a full day on [day], shown as the thin bar
  /// at the top of Home and on the Day goals screen, such as Food's
  /// "under the calorie limit". Each [DayGoal] carries its fields for
  /// setting it. A goal not set, or with nothing to do on [day], is
  /// still listed (so it can be set) with no progress. Empty for none.
  List<DayGoal> dayGoals(AppState appState, DateTime day) => const [];

  /// The module's object tables: things kept one row each in a CSV file
  /// in `tables/`, changed in place, such as Food's `foods.csv`. The app
  /// reads them with the events and saves rows for the module (see
  /// `AppState.saveTableRow`). Empty for none.
  List<TableSpec> get tables => const [];

  /// Rows of [spec] made from events of an older layout that kept the
  /// things as events (such as `food_created`), for things the table
  /// does not have yet. The app adds them to the table once, so nothing
  /// kept the old way is lost. Empty for none.
  List<Map<String, String>> rowsFromEvents(
    TableSpec spec,
    List<Event> events,
  ) => const [];

  /// A card for the Settings screen, such as Food's body details and
  /// calorie limit, or null for none.
  Widget? buildSettingsCard(AppState appState) => null;

  /// Every day (`YYYY-MM-DD`) with anything logged in this module, for
  /// Home's logging calendar, which shows days with gaps in the data.
  Set<String> datesLogged(AppState appState) => const {};

  /// The module's measures on Home's "Lately" card, such as steps or
  /// hours slept: each compares this week with the four weeks before.
  /// Empty for none.
  List<TrendMeasure> trendMeasures(AppState appState) => const [];

  /// The module's charts on the Charts screen (opened from Home), such
  /// as weight or hours slept over time: one [ChartSpec] per measure,
  /// with one value per day logged. The core draws them all the same
  /// way, with the running mean, the summary numbers and the period
  /// chosen; see `lib/core/charts/`. Leave out a chart with no data at
  /// all. Empty for none.
  List<ChartSpec> charts(AppState appState) => const [];

  /// Made-up events for the demo (Settings › Show example data): a few weeks
  /// of everyday use of this module, made with [plan]. Empty for none.
  List<DemoEvent> demoEvents(DemoPlan plan) => const [];
}

/// A module's tile on Home. Every tile has the same parts in the same
/// places, so tiles side by side line up: the module's icon and title
/// (from the module), then [value], then [mark], then [rows].
///
/// For example, Food: "1007 kcal" "so far", Protein / Carbs / Fat as the
/// mark, then the rows "Left today 993 kcal" and "Avg (7 days)
/// 1326 kcal".
class HomeTile {
  /// Creates a tile's content.
  const HomeTile({
    required this.value,
    this.valueNote,
    this.mark,
    this.note,
    this.rows = const [],
  });

  /// The text shown for a value that is not known yet.
  static const String unknownValue = unknownTileValue;

  /// Today's value, shown large, for example `4 of 5` or `7 h 8 min`, or
  /// [unknownValue].
  final String value;

  /// A word or two after the value that says what it is, such as
  /// `so far` or `done`.
  final String? valueNote;

  /// One small picture under the value, such as one dot per habit or
  /// last night as a bar. Built by the module, so it can draw its data.
  final Widget? mark;

  /// A short note in the mark's place when there is nothing to draw,
  /// saying exactly what is missing, such as `Bedtime not logged`.
  final String? note;

  /// Up to two rows of a label and a number, the numbers lined up at the
  /// right edge: one fact about today, then the usual, such as "Daily
  /// avg (7 days)". Labels say plainly what the number is, so anyone can
  /// read the tile without asking.
  final List<TileRow> rows;
}

/// A module's row in Home's week grid: one short value per day.
class WeekRow {
  /// Creates the row.
  const WeekRow({
    required this.label,
    required this.cells,
    required this.description,
  });

  /// The row's name with its unit, such as `Sleep (h)` or `Food (kcal)`,
  /// so the numbers need no unit of their own.
  final String label;

  /// Seven short values, oldest day first, the day shown last, such as
  /// `7.5` or `1840`; null for a day without data.
  final List<String?> cells;

  /// What a screen reader says for the row, such as "Sleep each night,
  /// 7 h 40 min on average".
  final String description;
}

/// How many days before the day shown make up "the usual": the 7-day
/// averages on Home.
const int usualDays = 7;

/// The [usualDays] days before [day], most recent first. The day itself
/// is left out: it is usually not over yet, so it would pull an average
/// down.
List<DateTime> daysBefore(DateTime day) => [
  for (var back = 1; back <= usualDays; back++) addDays(day, -back),
];

/// The seven days ending on [day], oldest first: the columns of the week
/// grid.
List<DateTime> weekEndingOn(DateTime day) => [
  for (var back = 6; back >= 0; back--) addDays(day, -back),
];
