// SPDX-License-Identifier: GPL-3.0-or-later

/// The top bar of the Habits, Food, Exercise and Sleep tabs, and the row
/// with the date and the day bar that Home shares with them.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../theme.dart';
import 'section_card.dart';
import 'iso_block_border.dart';

/// How tall the row with the date and the day bar is.
const double _dayRowHeight = 60;

/// The day row's width when it sits on the title's row (a wide window).
const double _dayRowWidth = 380;

/// The least width of a tab's top bar button, wide enough for the
/// longest label in use ("Your foods").
const double _actionWidth = 128;

/// From this width on (in logical pixels), the date and the day bar sit
/// on the title's row.
const double _wideBar = 600;

/// Narrower than this (in logical pixels), the date is written short.
const double _narrowWidth = 400;

/// A tab's top bar: the tab's name and its buttons, see-through, on the
/// sky of Home's landscape (see `IsoBackdrop`), the title white, as
/// Home's greeting is.
///
/// For a tab about one [day], the date and the day bar go on a row under
/// the title, or, on a wide window (a phone on its side, a tablet, a
/// desktop), on the title's own row, which leaves more of a short screen
/// to the page. [onDayChanged] is called with a newly chosen day.
PreferredSizeWidget tabAppBar(
  BuildContext context, {
  required Widget title,
  List<Widget>? actions,
  DateTime? day,
  ValueChanged<DateTime>? onDayChanged,
}) {
  // Every tab's button the same width, so switching tabs does not make
  // it jump in size; a longer label (or larger text) still fits.
  actions = [
    for (final action in actions ?? const <Widget>[])
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: _actionWidth),
        child: action,
      ),
  ];
  // See-through, on the sky; the title white with a soft shadow, as on
  // Home.
  final titleStyle =
      Theme.of(context).appBarTheme.titleTextStyle ??
      Theme.of(context).textTheme.titleLarge;
  AppBar bar({
    required List<Widget> actions,
    PreferredSizeWidget? bottom,
    double? toolbarHeight,
  }) => AppBar(
    toolbarHeight: toolbarHeight,
    title: title,
    actions: actions,
    bottom: bottom,
    backgroundColor: Colors.transparent,
    foregroundColor: Colors.white,
    // Light status bar icons, on the sky.
    systemOverlayStyle: SystemUiOverlayStyle.light,
    // The buttons on the right sit on blocks (the day row, the action
    // button), not on the sky: their icons keep the page's color, not
    // the title's white.
    actionsIconTheme: IconThemeData(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    titleTextStyle: titleStyle?.copyWith(
      color: Colors.white,
      shadows: const [Shadow(color: Colors.black38, blurRadius: 6)],
    ),
  );
  if (day == null) {
    return bar(actions: actions);
  }
  if (MediaQuery.sizeOf(context).width >= _wideBar) {
    // The same day row as under the title on a phone, in a block of its
    // own, so the date and its arrows read clearly on the sky.
    return bar(
      toolbarHeight: _dayRowHeight,
      actions: [
        SizedBox(
          width: _dayRowWidth,
          child: DayRow(day: day, onChanged: onDayChanged!),
        ),
        ...actions,
      ],
    );
  }
  return bar(
    actions: actions,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(_dayRowHeight),
      child: SizedBox(
        height: _dayRowHeight,
        child: DayRow(day: day, onChanged: onDayChanged!),
      ),
    ),
  );
}

/// The day being shown, as one contained bar under a tab's title (and
/// on Home's tabs' pattern): a calendar icon and the date on the left,
/// which open the calendar when pressed, with a "Today" tag on today;
/// the arrows to step a day back or forward, and to jump to today, on
/// the right. One shape, so the day is found at a glance.
class DayRow extends StatelessWidget {
  /// Creates the row for [day], reporting a newly chosen day to
  /// [onChanged].
  const DayRow({super.key, required this.day, required this.onChanged});

  /// The day shown.
  final DateTime day;

  /// Called with a newly chosen day.
  final ValueChanged<DateTime> onChanged;

  Future<void> _pickDay(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      // Only days that have been: there is no data ahead.
      lastDate: today(),
    );
    if (picked != null) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isToday = day == today();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      // A block of the isometric world, like the cards under it.
      child: Container(
        decoration: isoBlock(
          context,
          edge: isToday ? colors.outlineVariant : colors.primary,
          edgeWidth: isToday ? 1 : 1.5,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: 'Pick a day, ${describeToday(day)} shown',
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(controlRadius),
                  onTap: () => _pickDay(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 10),
                        // One line: a long date shrinks a little rather
                        // than wrap.
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _DateText(day: day),
                          ),
                        ),
                        const SizedBox(width: Spacing.small),
                        // Another day than today says so in the accent,
                        // as logging to the wrong day is easy to miss.
                        Flexible(
                          child: Text(
                            describeDay(day),
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: isToday
                                  ? colors.onSurfaceVariant
                                  : colors.primary,
                              fontWeight: isToday ? null : FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous day',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => onChanged(addDays(day, -1)),
            ),
            // Grayed out on today: there is nothing ahead to show.
            IconButton(
              tooltip: 'Next day',
              icon: const Icon(Icons.chevron_right),
              onPressed: isToday ? null : () => onChanged(addDays(day, 1)),
            ),
            IconButton(
              tooltip: 'Go to today',
              icon: const Icon(Icons.keyboard_double_arrow_right),
              onPressed: isToday ? null : () => onChanged(today()),
            ),
          ],
        ),
      ),
    );
  }
}

/// The date as the day rows write it: "Saturday, 21 Nov", or on a narrow
/// phone the short form, "Sat 21 Nov", so it keeps its size beside the
/// day bar.
class _DateText extends StatelessWidget {
  const _DateText({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      MediaQuery.sizeOf(context).width < _narrowWidth
          ? formatShortDate(day)
          : describeToday(day),
      maxLines: 1,
      style: theme.textTheme.titleSmall,
    );
  }
}
