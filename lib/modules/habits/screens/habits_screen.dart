// SPDX-License-Identifier: GPL-3.0-or-later

/// The habits module's main screen: a grid of habits (top to bottom) and
/// days (the day shown on the left, the past to the right).
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/section_card.dart' show ProblemText;
import '../habit.dart';
import '../habit_actions.dart';
import '../habit_log.dart';
import '../habit_marks.dart';
import '../habit_order.dart';
import '../habits_module.dart';
import 'habit_form_screen.dart';

/// How many days the grid shows; scroll sideways to see further back.
const int _shownDays = 60;

/// The narrowest a past day's column may be; the columns are then
/// widened a little so whole days fill the row.
const double _minDayWidth = 40;

/// The day shown's column is wider: it is the one pressed every day,
/// and the extra width keeps it apart from the day before.
const double _todayWidth = 48;

/// The height of one habit's row: a full tap target, room for a name on
/// two lines.
const double _rowHeight = 48;

/// The height of the row of days at the top.
const double _headerHeight = 40;

/// The size of a done day's square.
const double _markSize = 14;

/// The habits grid. Press a day to cycle it: nothing → done → not done
/// → nothing.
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
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: true),
        header: ScreenHeader(
          title: 'Habits',
          // The order of the habits: as added, or by color.
          action: _OrderButton(appState: appState),
          day: shownDay,
          onDayChanged: showDay,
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
              final date = formatDate(shownDay);
              final counting = habitsCountingOn(log, habits, date);
              final done = habitsDoneOn(log, habits, date);
              return ListView(
                // Pull to refresh works even when the content is short.
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: Space.x32),
                children: [
                  if (log.invalidCount > 0)
                    ProblemText(
                      '${log.invalidCount} items in the data could not be '
                      'read and are not shown.',
                    ),
                  Section(
                    label: showsToday ? 'Today' : formatShortDate(shownDay),
                    figure: habits.isEmpty ? null : '$done / $counting done',
                    isFirst: true,
                    children: [
                      if (habits.isEmpty)
                        const ListRow(name: 'No habits yet', isMuted: true)
                      else
                        _HabitGrid(
                          // The day shown first: today, or a day looked
                          // back to with the day bar.
                          today: shownDay,
                          appState: appState,
                          log: log,
                          habits: habits,
                          onEditHabit: (habit) => _open(
                            context,
                            HabitFormScreen(appState: appState, habit: habit),
                          ),
                        ),
                      ListRow.action(
                        name: 'New habit',
                        onTap: () =>
                            _open(context, HabitFormScreen(appState: appState)),
                      ),
                    ],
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
/// a sideways-scrolling area, the day shown first.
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
    final days = [
      for (var back = 0; back < _shownDays; back++) addDays(today, -back),
    ];
    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = scaler.scale(_rowHeight) > _rowHeight + 16
        ? scaler.scale(_rowHeight) - 16
        : _rowHeight;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Names get about a third of the width, so most of it shows
        // days; long names wrap onto a second line. With large text
        // they get more, up to half, so words are not broken.
        final nameWidth = scaler
            .scale((constraints.maxWidth * 0.34).clamp(96.0, 180.0))
            .clamp(96.0, constraints.maxWidth * 0.5);
        // As many whole past days as fit beside the day shown, widened
        // to fill the row exactly, so no column is cut at the edge.
        final pastWidth = constraints.maxWidth - nameWidth - _todayWidth;
        final pastShown = (pastWidth / _minDayWidth).floor();
        final dayWidth = pastShown > 0 ? pastWidth / pastShown : _minDayWidth;
        double widthOf(DateTime day) => day == today ? _todayWidth : dayWidth;
        final lastHabit = habits.last;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: nameWidth,
              child: Column(
                children: [
                  const SizedBox(height: _headerHeight),
                  for (final habit in habits) ...[
                    const Divider(indent: Space.x16),
                    _HabitName(
                      habit: habit,
                      height: rowHeight,
                      onTap: () => onEditHabit(habit),
                    ),
                  ],
                  const Divider(indent: Space.x16),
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
                            isToday: day == today,
                            width: widthOf(day),
                          ),
                      ],
                    ),
                    for (final habit in habits) ...[
                      SizedBox(
                        width: _todayWidth + dayWidth * (days.length - 1),
                        child: const Divider(),
                      ),
                      Row(
                        children: [
                          for (final day in days)
                            _DayCell(
                              appState: appState,
                              log: log,
                              habit: habit,
                              day: day,
                              isToday: day == today,
                              width: widthOf(day),
                              height: rowHeight,
                            ),
                        ],
                      ),
                      if (habit == lastHabit)
                        SizedBox(
                          width: _todayWidth + dayWidth * (days.length - 1),
                          child: const Divider(),
                        ),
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

/// A habit's name, after a small square in its color; pressed, it opens
/// the habit to change or delete it.
class _HabitName extends StatelessWidget {
  const _HabitName({
    required this.habit,
    required this.height,
    required this.onTap,
  });

  final Habit habit;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    return Semantics(
      button: true,
      hint: 'Edit habit',
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Space.x16, 0, Space.x8, 0),
            child: Row(
              children: [
                DoneMark(size: 8, color: habit.displayColor(Theme.of(context))),
                const SizedBox(width: Space.x8),
                Expanded(
                  child: Text(
                    habit.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: type.body.copyWith(fontSize: 14, height: 1.2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A day at the top of a column: weekday letter and day of the month,
/// the day shown in the accent.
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
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final style = type.label.copyWith(
      color: isToday ? palette.accent : palette.text2,
    );
    return SizedBox(
      width: width,
      height: _headerHeight,
      // With large text, the day and date shrink to fit the header,
      // instead of spilling out of it.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(letters[day.weekday - 1], style: style, maxLines: 1),
            Text(
              '${day.day}',
              style: style.copyWith(letterSpacing: 0),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

/// One habit on one day. Done: a filled square in the habit's color.
/// Not done: a quiet ✗. Nothing yet: on the day shown, an outlined
/// square waiting to be filled; before it, a faint dot. A day the
/// habit's frequency covers (the chain held around it) shows a small
/// square in its color. Pressing moves it on: nothing → done → not done
/// → nothing.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.appState,
    required this.log,
    required this.habit,
    required this.day,
    required this.isToday,
    required this.width,
    required this.height,
  });

  final AppState appState;
  final HabitLog log;
  final Habit habit;
  final DateTime day;

  /// The day shown's column has a faint band, so it stands out.
  final bool isToday;

  /// The column's width and the row's height.
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final color = habit.displayColor(Theme.of(context));
    final date = formatDate(day);
    final mark = log.markOn(habit.id, date);
    // A day not done where the chain held around it needed nothing: a
    // small square in the habit's color, whether it is marked not done
    // or not at all. It comes from the days around it, so pressing
    // cannot take it away.
    final isCovered = mark != DayMark.done && log.isCoveredOn(habit, date);
    final Widget icon;
    final String meaning;
    switch (mark) {
      case _ when isCovered:
        icon = CoveredMark(size: _markSize, color: color);
        meaning = 'covered';
      case DayMark.done:
        icon = DoneMark(size: _markSize, color: color);
        meaning = 'done';
      case DayMark.notDone:
        // Quiet: a "no" is information, not an alarm.
        icon = Icon(Icons.close, size: _markSize, color: palette.text3);
        meaning = 'not done';
      case DayMark.none:
        icon = isToday
            ? Container(
                width: _markSize,
                height: _markSize,
                decoration: BoxDecoration(
                  border: Border.all(color: color, width: 1.5),
                ),
              )
            : Container(width: 3, height: 3, color: palette.text3);
        meaning = 'not recorded';
    }
    return Semantics(
      label: '${habit.name}, ${formatShortDate(day)}: $meaning',
      button: true,
      child: Material(
        color: isToday
            ? palette.accent.withValues(alpha: 0.06)
            : Colors.transparent,
        child: InkWell(
          onTap: () {
            // A light tick confirms the press at once, before saving.
            HapticFeedback.selectionClick();
            final actions = HabitActions(appState);
            saveOrShowError(context, () {
              // A covered day goes straight to done: stepping it to not
              // done or to nothing would leave the same mark, a press
              // that does nothing.
              if (isCovered) {
                return actions.recordDay(habit.id, date, done: true);
              }
              return actions.cycleDay(habit.id, date, log);
            });
          },
          child: SizedBox(
            width: width,
            height: height,
            // The new mark grows in, so the change is easy to see.
            child: AnimatedSwitcher(
              duration: Motion.quick,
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

/// The button for the order of the habits: as added, or by color
/// (similar colors together). The choice is saved, and Home follows it.
class _OrderButton extends StatelessWidget {
  const _OrderButton({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final byColor = appState.settings?.sortsHabitsByColor ?? false;
    return PopupMenuButton<String>(
      tooltip: 'Order of the habits',
      icon: Icon(Icons.sort, color: Palette.of(context).text1),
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
