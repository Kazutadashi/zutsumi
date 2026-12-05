// SPDX-License-Identifier: GPL-3.0-or-later

/// Last night and the seven before it as a small bar chart on the Sleep
/// tab: one bar per night, its height the time slept, so a short night
/// stands out.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/dates.dart';
import '../../../core/widgets/section_card.dart';
import '../sleep_log.dart';

/// The weekday letters under the bars, Monday first.
const List<String> _weekdayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// How tall the bars' area is.
const double _barsHeight = 72;

/// The time a full-height bar stands for, unless a night was longer.
const Duration _fullBar = Duration(hours: 10);

/// The eight nights up to the morning of [day], oldest first, each bar
/// labeled with the weekday it ended on, and the average of the seven
/// before last night: the same nights, and the same number, as Home's
/// "Avg (7 nights)" (last night is the day's own, and left out of
/// averages like every day shown). A night not logged shows as a thin
/// mark at the bottom: not known, not zero.
class NightBars extends StatelessWidget {
  /// Creates the chart from [log], for the nights up to [day].
  const NightBars({super.key, required this.log, required this.day});

  /// The sleep data.
  final SleepLog log;

  /// The last night shown is the one before this day.
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final mornings = [
      for (var back = 7; back >= 0; back--) addDays(day, -back),
    ];
    final slept = [
      for (final morning in mornings) log.sleepBefore(formatDate(morning)),
    ];
    final known = slept.whereType<Duration>().toList();
    final longest = known.fold(
      _fullBar,
      (most, night) => night > most ? night : most,
    );
    final average = log.averageSleepBefore(day);
    return Semantics(
      label: average == null
          ? 'No earlier nights logged'
          : 'Average of the 7 nights before, ${formatDuration(average)}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Side by side, or one under the other with large text.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: Spacing.small,
            children: [
              Text(
                'Last 8 nights',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (average != null)
                Text(
                  'Avg (7 nights) ${formatDuration(average)}',
                  style: textTheme.titleSmall,
                ),
            ],
          ),
          const SizedBox(height: Spacing.small),
          SizedBox(
            height: _barsHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (index, night) in slept.indexed) ...[
                  if (index > 0) const SizedBox(width: Spacing.small),
                  Expanded(
                    child: _Bar(
                      fraction: night == null
                          ? null
                          : night.inMinutes / longest.inMinutes,
                      // The last night, the one this page is about, is
                      // full strength; the earlier ones lighter.
                      color: index == slept.length - 1
                          ? colors.primary
                          : colors.primary.withValues(alpha: 0.45),
                      emptyColor: colors.outlineVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Spacing.tight),
          Row(
            children: [
              for (final (index, morning) in mornings.indexed) ...[
                if (index > 0) const SizedBox(width: Spacing.small),
                Expanded(
                  child: Text(
                    _weekdayLetters[morning.weekday - 1],
                    textAlign: TextAlign.center,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// One night's bar: [fraction] of the full height, or, when the night
/// is not known (null), a thin mark.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.color,
    required this.emptyColor,
  });

  final double? fraction;
  final Color color;
  final Color emptyColor;

  @override
  Widget build(BuildContext context) {
    final fraction = this.fraction;
    return Container(
      height: fraction == null
          ? 3
          : (_barsHeight * fraction).clamp(3, _barsHeight),
      decoration: BoxDecoration(
        color: fraction == null ? emptyColor : color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
    );
  }
}
