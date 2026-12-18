// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep module: when you woke up and fell asleep each day, and
/// naps.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/dates.dart';
import '../../core/clock_time.dart';
import '../../core/module.dart';
import '../../core/widgets/moon_icon.dart';
import 'screens/sleep_goal_fields.dart';
import 'screens/sleep_screen.dart';
import 'sleep_goal.dart';
import 'sleep_log.dart';
import 'sleep_charts.dart';
import 'sleep_demo.dart';

/// The sleep module, as seen by the core app.
class SleepModule extends ZutsumiModule {
  /// Creates the module.
  const SleepModule();

  @override
  String get moduleName => sleepModuleName;

  @override
  String get title => 'Sleep';

  @override
  IconData get icon => Icons.bedtime;

  /// A full, even crescent with a small star, drawn by hand: Material's
  /// moons are thin or lopsided at small sizes.
  @override
  Widget buildIcon() => const MoonIcon();

  @override
  Widget buildOutlinedIcon() => const MoonIcon(isOutlined: true);

  /// Asleep by a time the night before, and up by a time that morning,
  /// when a goal is set: each half done is half the goal.
  @override
  List<DayGoal> dayGoals(AppState appState, DateTime day) {
    final log = SleepLog.of(appState);
    final date = formatDate(day);
    final goal = log.goalOn(date);
    final editor = SleepGoalFields(appState: appState);
    if (goal == null) {
      return [DayGoal(title: 'Sleep', icon: buildIcon(), editor: editor)];
    }
    final bedtime = log.fellAsleepOf(formatDate(addDays(day, -1)))?.clock;
    final wakeUp = log.wakeUpOn(date)?.clock;
    final asleepBy = goal.asleepBy;
    final upBy = goal.upBy;
    // Each part of the goal: whether it was met (not logged is not met).
    final parts = [
      if (asleepBy != null) bedtime != null && isNoLaterThan(bedtime, asleepBy),
      if (upBy != null) wakeUp != null && isNoLaterThan(wakeUp, upBy),
    ];
    final met = parts.where((isMet) => isMet).length;
    return [
      DayGoal(
        title: 'Sleep',
        icon: buildIcon(),
        progress: progressOf(met, parts.length),
        status: _sleepStatus(bedtime, wakeUp),
        editor: editor,
      ),
    ];
  }

  /// The sleep the night before [day], drawn as a bar from bedtime to
  /// waking up; then how long you have been awake (or naps), and the
  /// nightly average over the week before.
  @override
  HomeRow homeRow(AppState appState, DateTime day, DateTime now) {
    final log = SleepLog.of(appState);
    final date = formatDate(day);
    final sleptBefore = log.sleepBefore(date);
    final bedtimeBefore = log.fellAsleepOf(formatDate(addDays(day, -1)));
    final wakeUp = log.wakeUpOn(date);
    if (sleptBefore == null || bedtimeBefore == null || wakeUp == null) {
      // Say exactly what is missing, so it is easy to fill in.
      return HomeRow(
        detail: wakeUp != null
            ? 'Fell asleep not logged'
            : bedtimeBefore != null
            ? 'Wake-up not logged'
            : 'Not logged yet',
      );
    }
    return HomeRow(
      number: (sleptBefore.inMinutes / 60).toStringAsFixed(1),
      unit: 'h',
      detail: '${bedtimeBefore.clock} – ${wakeUp.clock}',
    );
  }

  /// The hours slept the night before each of the seven days, to a
  /// tenth: `7.5`.
  @override
  List<WeekRow> weekRows(AppState appState, DateTime day) {
    final log = SleepLog.of(appState);
    final hours = [
      for (final column in weekEndingOn(day))
        log.sleepBefore(formatDate(column))?.inMinutes,
    ];
    if (hours.every((minutes) => minutes == null)) {
      return const [];
    }
    return [
      WeekRow(
        label: 'Sleep (h)',
        cells: [
          for (final minutes in hours)
            minutes == null ? null : (minutes / 60).toStringAsFixed(1),
        ],
        description: 'Hours slept each night',
      ),
    ];
  }

  /// Days with a wake-up, a bedtime or a nap logged.
  @override
  Set<String> datesLogged(AppState appState) {
    final log = SleepLog.of(appState);
    return {
      for (final moment in log.moments)
        if (!moment.isDeleted) moment.date,
      for (final nap in log.naps)
        if (!nap.isDeleted) nap.date,
    };
  }

  @override
  Widget buildScreen(AppState appState) => SleepScreen(appState: appState);

  /// Hours slept each night.
  @override
  List<TrendMeasure> trendMeasures(AppState appState) {
    final log = SleepLog.of(appState);
    if (log.moments.every((moment) => moment.isDeleted)) {
      return const [];
    }
    return [
      TrendMeasure(
        label: 'Sleep',
        valueOn: (date) {
          final minutes = log.sleepBefore(date)?.inMinutes;
          return minutes?.toDouble();
        },
        // The exact average, written as the tile writes its average, so
        // the two always show the same minutes.
        format: (minutes) => formatDuration(
          Duration(
            microseconds: (minutes * Duration.microsecondsPerMinute).round(),
          ),
        ),
      ),
    ];
  }

  @override
  List<ChartSpec> charts(AppState appState) => sleepCharts(appState);

  @override
  List<DemoEvent> demoEvents(DemoPlan plan) => sleepDemoEvents(plan);
}

/// The night's times in short, such as `23:40 to 06:50`, or what is
/// missing, as on the Sleep tile.
String _sleepStatus(ClockTime? bedtime, ClockTime? wakeUp) {
  if (bedtime == null && wakeUp == null) {
    return 'Not logged yet';
  }
  if (bedtime == null) {
    return 'Fell asleep not logged';
  }
  if (wakeUp == null) {
    return 'Wake-up not logged';
  }
  return '${bedtime.shown} to ${wakeUp.shown}';
}
