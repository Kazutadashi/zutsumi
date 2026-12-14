// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep goal of a full day: asleep by a time, and up by a time.
library;

import '../../core/clock_time.dart';
import '../../core/dates.dart';

/// A sleep goal from [date] on: asleep by [asleepBy] the night before a
/// day, and up by [upBy] that morning. Recorded by
/// `sleep_goal_recorded`; see "Module: sleep" in `docs/data-format.md`.
class SleepGoal {
  /// Creates a goal.
  const SleepGoal({required this.date, this.asleepBy, this.upBy});

  /// Reads one from a `sleep_goal_recorded` event's [data]; null if it
  /// is not valid.
  static SleepGoal? fromJson(Map<String, Object?> data) {
    final date = data['date'];
    if (date is! String || !isValidDate(date)) {
      return null;
    }
    final asleepBy = ClockTime.tryParse(data['asleep_by']);
    final upBy = ClockTime.tryParse(data['up_by']);
    // A field given but not a time is a mistake, not "no goal".
    if ((data['asleep_by'] != null && asleepBy == null) ||
        (data['up_by'] != null && upBy == null)) {
      return null;
    }
    return SleepGoal(date: date, asleepBy: asleepBy, upBy: upBy);
  }

  /// The first day it applies to, `YYYY-MM-DD`.
  final String date;

  /// The latest bedtime, or null for none.
  final ClockTime? asleepBy;

  /// The latest wake-up, or null for none.
  final ClockTime? upBy;

  /// Whether there is any goal at all.
  bool get isSet => asleepBy != null || upBy != null;
}

/// The hour a night ends, for sleep: until then you are still in the
/// evening before, so going to bed at 01:00 ends that day. (Other
/// modules' days start at midnight: see `currentDay`.)
const int nightEndHour = 5;

/// Whether [time] is no later than [limit], on a clock where a day runs
/// from 05:00 to 05:00 (see [nightEndHour]): so 00:30 is later than
/// 23:00, as a bedtime is.
bool isNoLaterThan(ClockTime time, ClockTime limit) =>
    _sinceDayStart(time) <= _sinceDayStart(limit);

/// The minutes from the start of the day (05:00) to [time].
int _sinceDayStart(ClockTime time) =>
    (time.minutesSinceMidnight - nightEndHour * 60) % (24 * 60);
