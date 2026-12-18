// SPDX-License-Identifier: GPL-3.0-or-later

/// One chart on a screen of its own, opened from a row of the Charts
/// screen: a larger plot, with the days shown chosen freely.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../dates.dart';
import '../module.dart';
import '../ui/choice_tabs.dart';
import '../ui/screen_header.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';
import '../widgets/section_card.dart';
import 'chart_view.dart';

/// The usual periods, each ending today.
enum ChartPeriod {
  /// The last 7 days.
  week('Week', 7),

  /// The last 30 days.
  month('Month', 30),

  /// The last 13 weeks.
  quarter('3 mo', 91),

  /// The last 365 days.
  year('Year', 365),

  /// Everything ever logged.
  all('All', null);

  const ChartPeriod(this.label, this.days);

  /// Its name on the period switch.
  final String label;

  /// How many days it covers, ending today; null for all of them.
  final int? days;
}

/// How tall the plot is on this screen, where it has the room.
const double _plotHeight = 240;

/// The chart called [title] of [module], over a period chosen at the top:
/// one of the usual periods, or any days picked on a calendar, and ‹ ›
/// to step back and forward by the same number of days.
///
/// The chart is looked up again whenever the data changes, so new
/// entries show at once.
class ChartScreen extends StatefulWidget {
  /// Creates the screen.
  const ChartScreen({
    super.key,
    required this.appState,
    required this.module,
    required this.title,
  });

  /// The app-wide state.
  final AppState appState;

  /// The module the chart belongs to.
  final ZutsumiModule module;

  /// The chart's title, which finds it among the module's charts.
  final String title;

  @override
  State<ChartScreen> createState() => _ChartScreenState();
}

class _ChartScreenState extends State<ChartScreen> {
  /// The period chosen, or null when [_customDays] are shown instead.
  ChartPeriod? _period = ChartPeriod.quarter;

  /// Days picked on the calendar or reached with ‹ ›.
  DateTimeRange? _customDays;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: ScreenHeader(title: widget.title, hasBack: true),
        body: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            final spec = widget.module
                .charts(widget.appState)
                .where((chart) => chart.title == widget.title)
                .firstOrNull;
            if (spec == null) {
              return const Section(
                label: 'Chart',
                isFirst: true,
                children: [
                  ListRow(
                    name: 'Nothing is logged for this chart any more',
                    isMuted: true,
                  ),
                ],
              );
            }
            final days = _daysShown(spec);
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                Padding(
                  // The words' own padding lines them up with the edge.
                  padding: const EdgeInsets.symmetric(horizontal: Space.x8),
                  child: ChoiceTabs<ChartPeriod?>(
                    choices: [
                      for (final period in ChartPeriod.values)
                        (period, period.label),
                    ],
                    // Picked days are none of the usual periods.
                    selected: _period,
                    onChanged: (period) => setState(() {
                      _period = period;
                      _customDays = null;
                    }),
                  ),
                ),
                _DaysBar(
                  days: days,
                  onEarlier: () => _show(_stepped(days, back: true)),
                  onLater: days.end == today()
                      ? null
                      : () => _show(_stepped(days, back: false)),
                  onPick: () => _pickDays(days),
                ),
                ChartView(
                  spec: spec,
                  first: days.start,
                  last: days.end,
                  plotHeight: _plotHeight,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Shows [days] instead of a usual period.
  void _show(DateTimeRange days) {
    setState(() {
      _period = null;
      _customDays = days;
    });
  }

  /// Lets the user pick the first and last day on a calendar.
  Future<void> _pickDays(DateTimeRange shown) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today(),
      initialDateRange: shown,
      helpText: 'Days to show',
    );
    if (picked != null) {
      _show(picked);
    }
  }

  /// The days shown: those picked, or the period chosen.
  ///
  /// A period reaching back before anything was logged starts at the
  /// first day logged instead (at least a week before today), so a new
  /// chart is not mostly empty.
  DateTimeRange _daysShown(ChartSpec spec) {
    final custom = _customDays;
    if (custom != null) {
      return custom;
    }
    final last = today();
    final days = _period?.days;
    var first = spec.firstDate ?? last;
    if (days != null && addDays(last, -(days - 1)).isAfter(first)) {
      first = addDays(last, -(days - 1));
    }
    final latestStart = addDays(last, -6);
    return DateTimeRange(
      start: first.isAfter(latestStart) ? latestStart : first,
      end: last,
    );
  }
}

/// The same number of days as [days], just before them ([back]) or just
/// after them, never past today.
DateTimeRange _stepped(DateTimeRange days, {required bool back}) {
  final length = daysBetween(days.start, days.end) + 1;
  if (back) {
    return DateTimeRange(
      start: addDays(days.start, -length),
      end: addDays(days.end, -length),
    );
  }
  final last = today();
  var end = addDays(days.end, length);
  if (end.isAfter(last)) {
    end = last;
  }
  return DateTimeRange(start: addDays(end, -(length - 1)), end: end);
}

/// Days from [first] to [last] in a few words: `26 Oct – 21 Nov 2026`,
/// with both years when they differ: `1 Dec 2025 – 31 Jan 2026`.
String describeDays(DateTime first, DateTime last) {
  String dayAndMonth(DateTime day) => '${day.day} ${shortMonthName(day.month)}';
  if (first.year == last.year) {
    return '${dayAndMonth(first)} – ${dayAndMonth(last)} ${last.year}';
  }
  return '${dayAndMonth(first)} ${first.year} – '
      '${dayAndMonth(last)} ${last.year}';
}

/// The days shown, in one line: back by as many days, the days
/// themselves (pressed, a calendar to pick others), and forward.
class _DaysBar extends StatelessWidget {
  const _DaysBar({
    required this.days,
    required this.onEarlier,
    required this.onLater,
    required this.onPick,
  });

  final DateTimeRange days;
  final VoidCallback onEarlier;

  /// Null on days ending today: there is nothing later.
  final VoidCallback? onLater;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: 'Earlier',
          color: palette.text2,
          icon: const Icon(Icons.chevron_left),
          onPressed: onEarlier,
        ),
        Expanded(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: palette.text1),
            icon: Icon(Icons.date_range, size: 18, color: palette.text2),
            label: Text(describeDays(days.start, days.end)),
            onPressed: onPick,
          ),
        ),
        IconButton(
          tooltip: 'Later',
          color: palette.text2,
          icon: const Icon(Icons.chevron_right),
          onPressed: onLater,
        ),
      ],
    );
  }
}
