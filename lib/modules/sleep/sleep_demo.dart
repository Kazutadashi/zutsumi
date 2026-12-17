// SPDX-License-Identifier: GPL-3.0-or-later

/// Made-up nights and naps for the demo (see `demo_plan.dart`).
library;

import '../../core/dates.dart';
import '../../core/events/timestamp.dart';
import '../../core/module.dart';
import 'sleep_goal.dart';
import 'sleep_log.dart';

/// Getting up around 07:00 and to bed around 23:15, a little later at
/// weekends and later this week, with a nap on Saturday afternoons; a
/// sleep goal of asleep by 23:30 and up by 07:30, kept on every full
/// day (see `DemoPlan.isFullDay`).
List<DemoEvent> sleepDemoEvents(DemoPlan plan) {
  final events = <DemoEvent>[
    plan.event(
      plan.at(plan.firstDay, 9),
      sleepModuleName,
      'sleep_goal_recorded',
      {
        'date': formatDate(plan.firstDay),
        'asleep_by': '23:30',
        'up_by': '07:30',
      },
    ),
  ];
  for (final day in plan.days) {
    final date = formatDate(day);
    final isWeekend =
        day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
    // A full day starts on time; others may sleep in at weekends.
    final wakeHours = plan.isFullDay(day)
        ? 6.8 + plan.wobble(0.4)
        : (isWeekend ? 8 : 6.9) + plan.wobble(0.4);
    final woke = plan.soFar(day, wakeHours);
    // In the small hours of today nobody has woken up yet: the night
    // goes on until [nightEndHour], so no wake-up is made up.
    if (!woke.isBefore(plan.at(day, nightEndHour.toDouble()))) {
      events.add(
        plan.event(
          woke.add(const Duration(minutes: 1)),
          sleepModuleName,
          'woke_up_recorded',
          {'date': date, 'at': formatTimestamp(woke)},
        ),
      );
    }
    // Tonight's bedtime counts for tomorrow's goal: on time before a full
    // day. Otherwise, hours past 24 are after midnight; the night still
    // belongs to [day], and the plan leaves tonight out until it
    // happens. This week, bedtimes slip about 40 minutes later, so
    // Lately shows less sleep than usual.
    final later = plan.daysAgo(day) < 7 ? 0.7 : 0.0;
    final bedHours = plan.isFullDay(addDays(day, 1))
        ? 22.9 + plan.wobble(0.35)
        : (isWeekend ? 23.8 : 23.2) + later + plan.wobble(0.5);
    final bedtime = plan.at(day, bedHours);
    // In bed a little before sleep comes: 10 to 25 minutes, by the date
    // (not from the random numbers, so the other demo values stay put).
    final inBed = bedtime.subtract(Duration(minutes: 10 + day.day % 4 * 5));
    events.add(
      plan.event(
        bedtime.add(const Duration(minutes: 1)),
        sleepModuleName,
        'went_to_bed_recorded',
        {'date': date, 'at': formatTimestamp(inBed)},
      ),
    );
    events.add(
      plan.event(
        bedtime.add(const Duration(minutes: 1)),
        sleepModuleName,
        'fell_asleep_recorded',
        {'date': date, 'at': formatTimestamp(bedtime)},
      ),
    );
    if (day.weekday == DateTime.saturday) {
      final start = plan.at(day, 14.5);
      final end = start.add(Duration(minutes: 20 + plan.random.nextInt(25)));
      events.add(
        plan.event(
          end.add(const Duration(minutes: 2)),
          sleepModuleName,
          'nap_recorded',
          {
            'date': date,
            'started_at': formatTimestamp(start),
            'ended_at': formatTimestamp(end),
          },
        ),
      );
    }
  }
  return events;
}
