// SPDX-License-Identifier: GPL-3.0-or-later

/// The habits module's main screen: a grid of habits (top to bottom) and
/// days (today on the left, the past to the right).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/theme.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../habit.dart';
import '../habit_actions.dart';
import '../habit_log.dart';
import '../habit_marks.dart';
import 'habit_form_screen.dart';
import '../habit_order.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/iso_void.dart';

/// How many days the grid shows; scroll sideways to see further back.
const int _shownDays = 60;

/// The narrowest a past day's column may be. Narrow, so more days fit;
/// the columns are then widened a little so whole days fill the card.
const double _minDayWidth = 34;

/// Today's column is wider: it is the one tapped every day, and the
/// extra width keeps it apart from yesterday, so mis-taps are rarer.
const double _todayWidth = 40;

/// The height of one habit's row. Compact on purpose, so many habits
/// fit on one screen, yet tall enough for a name on two lines. Under the
/// usual 48 tap target, but over WCAG's 24 (see "Accessibility" in
/// docs/design.md).
const double _rowHeight = 42;

/// How round the ends of today's column are.
const Radius _todayCorner = Radius.zero;

/// The height of the row of dates at the top.
const double _headerHeight = 48;

/// The size of the ✓ and ✗ marks.
const double _markSize = 18;

/// The habits grid. Tap a day to cycle it: nothing → ✓ → ✗ → nothing.
class HabitsScreen extends StatefulWidget {
  /// Creates the screen.
  const HabitsScreen({super.key, required this.appState});

  /// The app-wide state, with the event log.
  final AppState appState;

  @override
  State<HabitsScreen> createState() => _HabitsScreenState();
}

// FollowsToday moves today's column on by itself after midnight.
class _HabitsScreenState extends State<HabitsScreen> with FollowsToday {
  @override
  AppState get dayState => widget.appState;

  AppState get appState => widget.appState;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return IsoBackdrop(
      // The tab in Home's world: its sky behind the title, its land
      // under the page (see iso_void.dart).
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: tabAppBar(
          context,
          title: const Text('Habits'),
          day: shownDay,
          onDayChanged: showDay,
          // A new habit is rare, so a text action at the top right, where
          // every tab keeps its labeled action. (The order is in the grid's
          // empty corner, above the names it sorts.)
          actions: [
            ActionButton(
              icon: Icons.add,
              label: 'New habit',
              onPressed: () =>
                  _open(context, HabitFormScreen(appState: appState)),
            ),
          ],
        ),
        body: RefreshIndicator(
          // Pull down to read the data folder again, for example after a
          // sync.
          onRefresh: appState.reloadEvents,
          child: ListenableBuilder(
            listenable: appState,
            builder: (context, _) {
              final log = HabitLog.of(appState);
              final habits = habitsInOrder(appState, log);
              return ListView(
                // Pull to refresh works even when the content is short.
                physics: const AlwaysScrollableScrollPhysics(),

                padding: pagePadding,
                children: [
                  if (log.invalidCount > 0)
                    ProblemText(
                      '${log.invalidCount} items in the data could not be read '
                      'and are not shown.',
                    ),
                  if (habits.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: Spacing.screen),
                      child: NoteText('No habits yet.'),
                    )
                  else
                    Card(
                      margin: const EdgeInsets.only(top: Spacing.medium),
                      // Not clipped: a clip would cut off the block's
                      // edge, and the grid would look flat under the
                      // date bar.
                      // Room above the dates and below the last habit, so
                      // today's column ends inside the card, not at its edge.
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Spacing.small,
                        ),
                        child: _HabitGrid(
                          // The day shown first: today, or a day looked
                          // back to with the date bar.
                          today: shownDay,
                          appState: appState,
                          log: log,
                          habits: habits,
                          onEditHabit: (habit) => _open(
                            context,
                            HabitFormScreen(appState: appState, habit: habit),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The grid: habit names in a fixed column on the left, and the days in
/// a sideways-scrolling area, today first.
class _HabitGrid extends StatelessWidget {
  const _HabitGrid({
    required this.today,
    required this.appState,
    required this.log,
    required this.habits,
    required this.onEditHabit,
  });

  final DateTime today;
  final AppState appState;
  final HabitLog log;
  final List<Habit> habits;
  final ValueChanged<Habit> onEditHabit;

  @override
  Widget build(BuildContext context) {
    final todayDate = today;
    final days = [
      for (var back = 0; back < _shownDays; back++) addDays(todayDate, -back),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        // Names get just over a quarter of the width, so most of it
        // shows days; long names wrap onto a second line.
        final nameWidth = (constraints.maxWidth * 0.27).clamp(80.0, 150.0);
        // As many whole past days as fit beside today, widened to fill
        // the card exactly, so no column is cut in half at the edge.
        final pastWidth = constraints.maxWidth - nameWidth - _todayWidth;
        final pastShown = (pastWidth / _minDayWidth).floor();
        final dayWidth = pastShown > 0 ? pastWidth / pastShown : _minDayWidth;
        final lastHabit = habits.last;
        // The whole width of the days, for the lines between habits.
        final allDaysWidth = _todayWidth + dayWidth * (days.length - 1);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: nameWidth,
              child: Column(
                children: [
                  SizedBox(
                    height: _headerHeight,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _OrderButton(appState: appState),
                    ),
                  ),
                  for (final habit in habits) ...[
                    _HabitName(habit: habit, onTap: () => onEditHabit(habit)),
                    if (habit != lastHabit)
                      const _RowLine(width: double.infinity, indent: 10),
                  ],
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (final day in days)
                          _DayHeader(
                            day: day,
                            isToday: day == todayDate,
                            width: day == todayDate ? _todayWidth : dayWidth,
                          ),
                      ],
                    ),
                    for (final habit in habits) ...[
                      Row(
                        children: [
                          for (final day in days)
                            _DayCell(
                              appState: appState,
                              log: log,
                              habit: habit,
                              day: day,
                              isToday: day == todayDate,
                              isLastRow: habit == lastHabit,
                              width: day == todayDate ? _todayWidth : dayWidth,
                            ),
                        ],
                      ),
                      if (habit != lastHabit) _RowLine(width: allDaysWidth),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A faint line between two habits, so the eye can follow a row across
/// the days. [indent] leaves room on the left, under the names.
class _RowLine extends StatelessWidget {
  const _RowLine({required this.width, this.indent = 0});

  /// How long the line is: a scrolling row has no width of its own.
  final double width;

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 1,
      margin: EdgeInsets.only(left: indent),
      color: Theme.of(context).colorScheme.outlineVariant
          .withValues(alpha: 0.35),
    );
  }
}

/// A habit's name; tap it to rename or delete the habit.
class _HabitName extends StatelessWidget {
  const _HabitName({required this.habit, required this.onTap});

  final Habit habit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      hint: 'Edit habit',
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: _rowHeight,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, Spacing.tight, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                habit.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: habit.textColor(Theme.of(context)),
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A day at the top of a column: weekday and day of the month, with
/// today in the accent color.
class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.isToday,
    required this.width,
  });

  final DateTime day;
  final bool isToday;

  /// The column's width.
  final double width;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textTheme = theme.textTheme;
    final todayBand = colors.primary.withValues(alpha: 0.08);
    final color = isToday
        ? accentTextOn(
            theme,
            Color.alphaBlend(todayBand, colors.surfaceContainer),
          )
        : colors.onSurfaceVariant;
    return Container(
      width: width,
      height: _headerHeight,
      // Today's column is a soft band with a rounded top.
      decoration: BoxDecoration(
        color: isToday ? todayBand : null,
        borderRadius: const BorderRadius.vertical(top: _todayCorner),
      ),
      // With large text, the day and date shrink to fit the header,
      // instead of spilling out of it.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // One line each, whatever the font, so the header keeps its
            // height.
            Text(
              weekdays[day.weekday - 1],
              style: textTheme.labelSmall?.copyWith(color: color),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
            ),
            Text(
              '${day.day}',
              style: textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: isToday ? FontWeight.bold : null,
              ),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
            ),
          ],
        ),
      ),
    );
  }
}

/// One habit on one day: ✓, ✗, or nothing recorded (an empty ring
/// today, a dot before). Tapping
/// moves it on: nothing → ✓ → ✗ → nothing.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.appState,
    required this.log,
    required this.habit,
    required this.day,
    required this.isToday,
    required this.isLastRow,
    required this.width,
  });

  final AppState appState;
  final HabitLog log;
  final Habit habit;
  final DateTime day;

  /// Today's column has a soft tint, so it stands out.
  final bool isToday;

  /// Whether this is the bottom habit, where today's band gets its
  /// rounded end.
  final bool isLastRow;

  /// The column's width.
  final double width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final date = formatDate(day);
    final mark = log.markOn(habit.id, date);
    // A day not done where the chain held around it needed nothing: a
    // dot in the habit's color, whether it is marked ✗ or not at all.
    // It comes from the days around it, so tapping cannot take it away.
    final isCovered = mark != DayMark.done && log.isCoveredOn(habit, date);
    final Widget icon;
    final String meaning;
    switch (mark) {
      case _ when isCovered:
        icon = CoveredMark(size: _markSize, color: habit.displayColor(theme));
        meaning = 'covered';
      case DayMark.done:
        icon = BoldCheck(size: _markSize, color: habit.displayColor(theme));
        meaning = 'done';
      case DayMark.notDone:
        // Quieter than a ✓: a "no" is information, not an alarm.
        icon = Icon(
          Icons.close,
          size: _markSize,
          color: colors.onSurfaceVariant.withValues(alpha: 0.45),
        );
        meaning = 'not done';
      case DayMark.none:
        // Today, an empty square in the habit's color: a box waiting to be
        // ticked. Past days, only a quiet small square, so the grid stays calm.
        icon = isToday
            ? Icon(
                Icons.check_box_outline_blank,
                size: _markSize * 0.8,
                color: habit.displayColor(theme).withValues(alpha: 0.7),
              )
            : Icon(Icons.square, size: 5, color: colors.outlineVariant);
        meaning = 'not recorded';
    }
    return Semantics(
      label: '${habit.name}, ${formatShortDate(day)}: $meaning',
      button: true,
      child: Material(
        color: isToday
            ? colors.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: isLastRow
            ? const BorderRadius.vertical(bottom: _todayCorner)
            : null,
        child: InkWell(
          onTap: () {
            // A light tick confirms the tap at once, before saving.
            HapticFeedback.selectionClick();
            final actions = HabitActions(appState);
            saveOrShowError(context, () {
              // A covered day goes straight to ✓: stepping it to ✗ or to
              // nothing would leave the same dot, a tap that does nothing.
              if (isCovered) {
                return actions.recordDay(habit.id, date, done: true);
              }
              return actions.cycleDay(habit.id, date, log);
            });
          },
          child: SizedBox(
            width: width,
            height: _rowHeight,
            // The new mark grows in, so the change is easy to see.
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: Center(key: ValueKey('$mark $meaning'), child: icon),
            ),
          ),
        ),
      ),
    );
  }
}

/// The grid corner's button for the order of the habits: as added, or by
/// color (similar colors together). The choice is saved, and Home's
/// tile follows it.
class _OrderButton extends StatelessWidget {
  const _OrderButton({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final byColor = appState.settings?.sortsHabitsByColor ?? false;
    return PopupMenuButton<String>(
      tooltip: 'Order of the habits',
      icon: const Icon(Icons.sort),
      onSelected: appState.setHabitOrder,
      itemBuilder: (context) => [
        CheckedPopupMenuItem(
          value: 'added',
          checked: !byColor,
          child: const Text('As added'),
        ),
        CheckedPopupMenuItem(
          value: 'colour',
          checked: byColor,
          child: const Text('By color'),
        ),
      ],
    );
  }
}
