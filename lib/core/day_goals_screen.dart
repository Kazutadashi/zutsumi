// SPDX-License-Identifier: GPL-3.0-or-later

/// The Day goals screen, opened from the thin bar at the top of Home:
/// each goal of a full day, how far along it is, and its fields.
library;

import 'package:material_ui/material_ui.dart';

import '../modules/all_modules.dart';
import 'app_state.dart';
import 'dates.dart';
import 'day_goal.dart';
import 'ui/screen_header.dart';
import 'ui/section.dart';
import 'ui/tokens.dart';
import 'widgets/day_goals_bar.dart';
import 'widgets/section_card.dart' show belowNavigationBar;

/// Every module's day goals (see `ZutsumiModule.dayGoals`), one section each:
/// how far along it is on [day], then the fields that set it. Fields
/// save by themselves, from today on, so past days keep their goals.
class DayGoalsScreen extends StatelessWidget {
  /// Creates the screen for [day].
  const DayGoalsScreen({super.key, required this.appState, required this.day});

  /// The app-wide state.
  final AppState appState;

  /// The day whose progress is shown, as on Home.
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final isToday = day == today();
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: ScreenHeader(
          title: isToday ? 'Day goals' : 'Day goals, ${formatShortDate(day)}',
          hasBack: true,
        ),
        body: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final goals = [
              for (final module in allModules)
                ...module.dayGoals(appState, day),
            ];
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                _Summary(goals: goals, isToday: isToday),
                for (final goal in goals) _GoalSection(goal: goal),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The day at a glance, at the top: how many goals are met, large, and
/// a bar with a segment per goal; gold once every goal is met.
class _Summary extends StatelessWidget {
  const _Summary({required this.goals, required this.isToday});

  final List<DayGoal> goals;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final counting = goals.where((goal) => goal.counts).toList();
    final met = counting.where((goal) => goal.isMet).length;
    final isFull = isFullDay(goals);
    final color = isFull ? fullDayGold : palette.accent;
    return Section(
      label: isToday ? 'Today' : 'The day',
      figure: counting.isEmpty
          ? 'No goals set'
          : isFull
          ? 'A full day'
          : null,
      isFirst: true,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Figure(
                number: counting.isEmpty ? null : '$met / ${counting.length}',
                unit: 'met',
                isHero: true,
              ),
              const SizedBox(height: Space.x12),
              // A segment per goal that counts, filled as far as it is.
              Row(
                children: [
                  for (final (index, goal) in counting.indexed) ...[
                    if (index > 0) const SizedBox(width: Space.x4),
                    Expanded(
                      child: _Bar(progress: goal.progress, color: color),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One goal: how far along it is, in words and as a thin bar, then the
/// rows that set it. Its state in a word is the section's figure.
class _GoalSection extends StatelessWidget {
  const _GoalSection({required this.goal});

  final DayGoal goal;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final editor = goal.editor;
    final status = goal.status;
    return Section(
      label: goal.title,
      figure: _stateWord(goal),
      children: [
        if (goal.counts || status != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (status != null) Text(status, style: type.body),
                if (goal.counts) ...[
                  const SizedBox(height: Space.x8),
                  _Bar(progress: goal.progress, color: palette.accent),
                ],
              ],
            ),
          ),
        ?editor,
      ],
    );
  }
}

/// A goal's state in a word: done once met; how far along otherwise;
/// or not set when it does not count.
String _stateWord(DayGoal goal) {
  if (goal.isMet) {
    return 'Done';
  }
  if (!goal.counts) {
    // A goal with nothing to set (habits) has simply nothing due.
    return goal.editor == null ? 'Nothing due' : 'Not set';
  }
  return '${((goal.progress ?? 0) * 100).round()} %';
}

/// A thin, square bar filled as far as [progress] (0 to 1; null is
/// empty), in [color] on the raised color.
class _Bar extends StatelessWidget {
  const _Bar({required this.progress, required this.color});

  final double? progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 4,
      child: ColoredBox(
        color: Palette.of(context).raised,
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: (progress ?? 0).clamp(0.0, 1.0),
            child: ColoredBox(color: color, child: const SizedBox.expand()),
          ),
        ),
      ),
    );
  }
}
