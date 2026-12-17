// SPDX-License-Identifier: GPL-3.0-or-later

/// A stretch of the clock drawn as a bar, for the home screen: a night's
/// sleep, or the day since waking up.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/clock_time.dart';
import '../../core/dates.dart';

/// How tall the dashed midnight line is: well above and below the bar.
const double _midnightLineHeight = 22;

/// A stretch from [start] to [end] as the filled part of a bar that
/// covers [trackHours] hours from [trackStartHour]: its two times above
/// its ends, a dashed line at midnight, and a scale under the bar every
/// 6 hours. A mark, not a chart: it shows at a glance whether the
/// stretch was early or late, long or short.
class TimeSpanBar extends StatelessWidget {
  /// Creates the bar.
  const TimeSpanBar({
    super.key,
    required this.start,
    required this.end,
    required this.trackStartHour,
    required this.trackHours,
    required this.startLabel,
    required this.endLabel,
    required this.description,
  }) : emptyLabel = null;

  /// The bar with nothing on it yet, just its scale: as tall as a filled
  /// one, so the page does not move when the stretch is filled in.
  ///
  /// It looks unfilled on purpose, not like a thin bar of nothing: its
  /// track a dashed outline, with [emptyLabel] (such as "Not logged
  /// yet") where the times would be, if given.
  const TimeSpanBar.empty({
    super.key,
    required this.trackStartHour,
    required this.trackHours,
    required this.description,
    this.emptyLabel,
  }) : start = null,
       end = null,
       startLabel = '',
       endLabel = '';

  /// The night that sleep usually falls in: 18:00 to noon the next
  /// day, so the scale under the bar reads every 6 hours: 6 pm, 12 am,
  /// 6 am, 12 pm.
  static const int nightStartHour = 18;

  /// How long that night bar is, in hours.
  static const int nightHours = 18;

  /// Where the filled part begins; null for an empty bar.
  final ClockTime? start;

  /// Where it ends; null for an empty bar.
  final ClockTime? end;

  /// The hour the bar starts at.
  final int trackStartHour;

  /// How many hours the bar covers; it may run past midnight.
  final int trackHours;

  /// The text under the start, such as `11:20 pm`.
  final String startLabel;

  /// The text under the end, such as `7:00 am` or `now`.
  final String endLabel;

  /// For an empty bar, a word or two where the times would be, or null
  /// for none.
  final String? emptyLabel;

  /// What a screen reader says, such as "Bed at 11:20 pm, woke at
  /// 7:00 am".
  final String description;

  /// Where [time] falls on the bar, from 0 to 1. Times before the bar's
  /// start count as the next day; times outside it stay at its ends.
  double _position(ClockTime time) {
    var hours = time.hour + time.minute / 60 - trackStartHour;
    if (hours < 0) {
      hours += 24;
    }
    return (hours / trackHours).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: description,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // The times, above the two ends of the filled part.
            _labels(style, Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 3),
            // The bar as three parts side by side, sized in proportion:
            // before the stretch, the stretch, and after it. (Flex parts
            // rather than measured widths, so the tile's height can be
            // worked out before it is laid out.)
            // Midnight, where one day ends and the next begins, is a
            // tall, faint dashed line across the bar.
            SizedBox(
              height: _midnightLineHeight,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (start == null || end == null)
                    // Empty: a dashed outline of the track, a slot
                    // waiting to be filled.
                    CustomPaint(
                      size: const Size(double.infinity, 8),
                      painter: _DashedBoxPainter(
                        Theme.of(context).colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.6),
                      ),
                    )
                  else
                    Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.zero,
                      ),
                      child: _stretch(color),
                    ),
                  if (_midnight != null)
                    Align(
                      alignment: Alignment(-1 + 2 * _midnight!, 0),
                      child: CustomPaint(
                        size: const Size(1.5, _midnightLineHeight),
                        painter: _DashedLinePainter(
                          Theme.of(context).colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            // The scale under the bar, quiet like an axis: every 6 hours,
            // so it is clear the bar is one night, not a whole day.
            _scale(
              style?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: (style.fontSize ?? 11) - 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The bar's stretch from [from] to [to] in [color], as three parts
  /// side by side, sized in proportion: before the stretch, the stretch,
  /// and after it. (Flex parts rather than measured widths, so the
  /// tile's height can be worked out before it is laid out.)
  /// The bar's parts, in thousandths of its width: before the stretch,
  /// the stretch (never thinner than a sliver, so it always shows), and
  /// after it.
  (int, int, int) _parts() {
    final start = _position(this.start!);
    final end = _position(this.end!);
    final before = (start * 1000).round();
    final filled = max(30, ((end - start) * 1000).round());
    final after = max(0, 1000 - before - filled);
    return (before, filled, after);
  }

  /// The two times over the two ends of the stretch, not over the ends
  /// of the bar: the bar is a whole night, and the times belong to the
  /// sleep in it. The space around them is shared out as
  /// the bar is, so they sit close to the stretch's ends, and never run
  /// off the edge.
  Widget _labels(TextStyle? style, Color muted) {
    if (start == null || end == null) {
      // A line as tall as the times would be: the empty label in the
      // middle, quietly, or nothing.
      return Text(
        emptyLabel ?? '',
        textAlign: TextAlign.center,
        style: style?.copyWith(color: muted),
      );
    }
    final (before, filled, after) = _parts();
    return Row(
      children: [
        if (before > 0) Spacer(flex: before),
        Text(startLabel, style: style),
        Spacer(flex: filled),
        Text(endLabel, style: style),
        if (after > 0) Spacer(flex: after),
      ],
    );
  }

  /// Where midnight is along the bar, from 0 to 1, or null if the bar
  /// does not cross it.
  double? get _midnight {
    final hoursToMidnight = (24 - trackStartHour) % 24;
    if (hoursToMidnight == 0 || hoursToMidnight >= trackHours) {
      return null;
    }
    return hoursToMidnight / trackHours;
  }

  /// The hours under the bar, every 6 hours from its start to its end
  /// (`6 pm · 12 am · 6 am · 12 pm`), each placed where it is along the
  /// bar.
  Widget _scale(TextStyle? style) {
    return Stack(
      children: [
        // Keeps the row one line tall.
        Text('', style: style),
        for (var offset = 0; offset <= trackHours; offset += 6)
          Align(
            alignment: Alignment(-1 + 2 * offset / trackHours, 0),
            child: Text(
              hourLabel((trackStartHour + offset) % 24),
              style: style,
            ),
          ),
      ],
    );
  }

  Widget _stretch(Color color) {
    if (start == null || end == null) {
      return const SizedBox.shrink();
    }
    final (before, filled, after) = _parts();
    return Row(
      // The filled part takes the bar's full height.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (before > 0) Spacer(flex: before),
        Expanded(
          flex: filled,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.zero,
            ),
          ),
        ),
        if (after > 0) Spacer(flex: after),
      ],
    );
  }
}

/// An hour on the clock, short, as a scale shows it: `6 pm`, `12 am`,
/// `12 pm`; or `18:00` with the 24-hour clock. The same form for every
/// hour, so the scale reads evenly.
String hourLabel(int hour) {
  if (showTimesIn24Hours) {
    return '${hour.toString().padLeft(2, '0')}:00';
  }
  final onTwelve = hour % 12 == 0 ? 12 : hour % 12;
  return '$onTwelve ${hour < 12 ? 'am' : 'pm'}';
}

/// A vertical dashed line, filling its height: short dashes with gaps.
class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 3.0;
    const gap = 2.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width;
    final x = size.width / 2;
    for (var y = 0.0; y < size.height; y += dash + gap) {
      canvas.drawLine(
        Offset(x, y),
        Offset(x, (y + dash).clamp(0, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// A rectangle's outline in short dashes, filling its size: the track of
/// an empty bar.
class _DashedBoxPainter extends CustomPainter {
  _DashedBoxPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 4.0;
    const gap = 3.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    // Top and bottom edges, then the two ends.
    for (final y in [0.5, size.height - 0.5]) {
      for (var x = 0.0; x < size.width; x += dash + gap) {
        canvas.drawLine(
          Offset(x, y),
          Offset((x + dash).clamp(0, size.width), y),
          paint,
        );
      }
    }
    for (final x in [0.5, size.width - 0.5]) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_DashedBoxPainter oldDelegate) =>
      oldDelegate.color != color;
}
