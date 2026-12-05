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

/// How tall the hours above each bar are.
const double _labelHeight = 18;

/// How tall the bars' area is.
const double _barsHeight = 52;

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
    final muted = colors.onSurfaceVariant;
    final labelStyle = textTheme.labelSmall?.copyWith(color: muted);
    return Semantics(
      label: [
        for (final (index, night) in slept.indexed)
          '${describeToday(mornings[index])}: '
              '${night == null ? 'not logged' : formatDuration(night)}',
        if (average != null) 'average ${formatDuration(average)}',
      ].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // What the bars are, and what the dashed line is: a key, not a
          // sentence.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Spacing.small,
            children: [
              Text(
                'Hours slept',
                style: textTheme.labelLarge?.copyWith(color: muted),
              ),
              if (average != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      child: CustomPaint(
                        size: const Size(16, 2),
                        painter: _Dashes(color: colors.onSurface),
                      ),
                    ),
                    const SizedBox(width: Spacing.tight + 2),
                    Text('Avg ', style: labelStyle),
                    Text(_hours(average), style: textTheme.titleSmall),
                  ],
                ),
            ],
          ),
          const SizedBox(height: Spacing.small),
          Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (index, night) in slept.indexed) ...[
                    if (index > 0) const SizedBox(width: Spacing.small),
                    Expanded(
                      child: Column(
                        children: [
                          // The hours on top of each bar, so the chart
                          // can be read, not only looked at.
                          SizedBox(
                            height: _labelHeight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                night == null ? '–' : _hours(night),
                                style: index == slept.length - 1
                                    ? textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      )
                                    : labelStyle,
                              ),
                            ),
                          ),
                          SizedBox(
                            height: _barsHeight,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: _Bar(
                                fraction: night == null
                                    ? null
                                    : night.inMinutes / longest.inMinutes,
                                // The last night, the one this page is
                                // about, at full strength.
                                color: index == slept.length - 1
                                    ? colors.primary
                                    : colors.primary.withValues(alpha: 0.4),
                                emptyColor: colors.outlineVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              // The average, as a dashed line across the bars.
              if (average != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: _barsHeight * average.inMinutes / longest.inMinutes,
                  child: CustomPaint(
                    size: const Size.fromHeight(2),
                    painter: _Dashes(color: colors.onSurface),
                  ),
                ),
            ],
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
                    style: labelStyle,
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

/// A night's length in hours, to the tenth, as on a chart axis: `7.3`.
String _hours(Duration night) => (night.inMinutes / 60).toStringAsFixed(1);

/// A dashed line across its whole width, for the average.
class _Dashes extends CustomPainter {
  const _Dashes({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1.5;
    final y = size.height / 2;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + 4).clamp(0, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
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
