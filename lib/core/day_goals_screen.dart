// SPDX-License-Identifier: GPL-3.0-or-later

/// The Day goals screen, opened from the thin bar at the top of Home:
/// each goal of a full day, how far along it is, and its fields.
library;

import 'package:material_ui/material_ui.dart';

import '../modules/all_modules.dart';
import 'app_state.dart';
import 'dates.dart';
import 'day_goal.dart';
import 'widgets/day_goals_bar.dart';
import 'widgets/section_card.dart';

/// Every module's day goals (see `IppoModule.dayGoals`), one card each:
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          day == today() ? 'Day goals' : 'Day goals, ${formatShortDate(day)}',
        ),
      ),
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final goals = [
            for (final module in allModules) ...module.dayGoals(appState, day),
          ];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              _Summary(goals: goals, isToday: day == today()),
              for (final goal in goals) _GoalCard(goal: goal),
            ],
          );
        },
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final counting = goals.where((goal) => goal.counts).toList();
    final met = counting.where((goal) => goal.isMet).length;
    final isFull = isFullDay(goals);
    final accent = isFull ? fullDayGold : colors.primary;
    return Card(
      margin: const EdgeInsets.only(top: Spacing.small),
      color: isFull ? const Color(0xFFFFF4D8) : null,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  counting.isEmpty ? '–' : '$met of ${counting.length}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: isFull ? const Color(0xFF8A5A00) : null,
                  ),
                ),
                const SizedBox(width: Spacing.small),
                Expanded(
                  child: Text(
                    counting.isEmpty
                        ? 'No goals set yet'
                        : isFull
                        ? 'Every goal met: a full day'
                        : (isToday ? 'goals met today' : 'goals met'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Spacing.medium),
            // A segment per goal that counts, filled as far as it is.
            Row(
              children: [
                for (final (index, goal) in counting.indexed) ...[
                  if (index > 0) const SizedBox(width: 4),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: goal.progress,
                        minHeight: 6,
                        color: accent,
                        backgroundColor: colors.surfaceContainerHigh,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One goal: its icon, title and a status pill; how far along it is, as
/// a thin bar with the numbers; then the fields that set it.
class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal});

  final DayGoal goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final editor = goal.editor;
    final status = goal.status;
    return SectionCard(
      children: [
        CardHeader(
          iconWidget: goal.icon,
          title: goal.title,
          action: _StatusPill(goal: goal),
        ),
        if (goal.counts || status != null) ...[
          const SizedBox(height: Spacing.small),
          if (goal.counts)
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: goal.progress,
                minHeight: 6,
                color: colors.primary,
                backgroundColor: colors.surfaceContainerHigh,
              ),
            ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                status,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
        ],
        if (editor != null) ...[
          const SizedBox(height: Spacing.medium),
          const Divider(height: 1),
          const SizedBox(height: Spacing.medium),
          editor,
        ],
      ],
    );
  }
}

/// A goal's state in a word: "Done" (solid, with a check) once met, how
/// far along otherwise, or "Not set" when it does not count today.
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.goal});

  final DayGoal goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (goal.isMet) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: colors.primary,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 16, color: colors.onPrimary),
            const SizedBox(width: 4),
            Text(
              'Done',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    if (!goal.counts) {
      // A goal with nothing to set (habits) has simply nothing due.
      return ValueBadge(text: goal.editor == null ? 'Nothing due' : 'Not set');
    }
    return ValueBadge(text: '${((goal.progress ?? 0) * 100).round()} %');
  }
}
