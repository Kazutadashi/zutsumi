// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for turning clock times into sleep periods.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/modules/sleep/sleep_times.dart';

void main() {
  final monday = DateTime(2026, 11, 16);

  group('napPeriod', () {
    test('a normal afternoon nap', () {
      final nap = napPeriod(
        monday,
        const ClockTime(14, 0),
        const ClockTime(14, 45),
      );
      expect(nap.start, DateTime(2026, 11, 16, 14, 0));
      expect(nap.duration, const Duration(minutes: 45));
    });

    test('a nap past midnight ends the next day', () {
      final nap = napPeriod(
        monday,
        const ClockTime(23, 30),
        const ClockTime(0, 15),
      );
      expect(nap.end, DateTime(2026, 11, 17, 0, 15));
      expect(nap.duration, const Duration(minutes: 45));
    });
  });

  test('equal start and end times are refused', () {
    final nap = napPeriod(
      monday,
      const ClockTime(14, 0),
      const ClockTime(14, 0),
    );
    expect(checkSleepPeriod(nap), isNotNull);
  });

  test('a normal period is accepted', () {
    final nap = napPeriod(
      monday,
      const ClockTime(23, 0),
      const ClockTime(7, 0),
    );
    expect(checkSleepPeriod(nap), isNull);
  });

  group('fellAsleepMoment', () {
    test('earlier on the clock than waking up means after midnight', () {
      expect(
        fellAsleepMoment(monday, const ClockTime(1, 0), const ClockTime(7, 0)),
        DateTime(2026, 11, 17, 1, 0),
      );
    });

    test('later on the clock than waking up is the same day', () {
      expect(
        fellAsleepMoment(monday, const ClockTime(23, 0), const ClockTime(7, 0)),
        DateTime(2026, 11, 16, 23, 0),
      );
    });

    test('without a wake-up, before noon means after midnight', () {
      expect(
        fellAsleepMoment(monday, const ClockTime(2, 0), null),
        DateTime(2026, 11, 17, 2, 0),
      );
      expect(
        fellAsleepMoment(monday, const ClockTime(22, 0), null),
        DateTime(2026, 11, 16, 22, 0),
      );
    });
  });

  test('a day starts at midnight', () {
    expect(currentDay(DateTime(2026, 11, 16, 23, 59)), monday);
    expect(currentDay(DateTime(2026, 11, 17, 0, 0)), DateTime(2026, 11, 17));
    expect(currentDay(DateTime(2026, 11, 17, 1, 30)), DateTime(2026, 11, 17));
  });

  group('checkDayTimes', () {
    final wokeUp = DateTime(2026, 11, 16, 7);

    test('a bedtime after waking up, within a day, is fine', () {
      expect(checkDayTimes(wokeUp, DateTime(2026, 11, 17, 1)), isNull);
      expect(checkDayTimes(wokeUp, null), isNull);
      expect(checkDayTimes(null, DateTime(2026, 11, 17, 1)), isNull);
    });

    test('a bedtime before waking up is refused', () {
      expect(checkDayTimes(wokeUp, DateTime(2026, 11, 16, 6)), isNotNull);
      expect(checkDayTimes(wokeUp, wokeUp), isNotNull);
    });

    test('a bedtime more than a day later is refused', () {
      expect(checkDayTimes(wokeUp, DateTime(2026, 11, 17, 8)), isNotNull);
    });
  });

  group('checkNightTimes', () {
    final fellAsleep = DateTime(2026, 11, 16, 23, 30);

    test('waking up after going to bed, within a day, is fine', () {
      expect(checkNightTimes(fellAsleep, DateTime(2026, 11, 17, 7)), isNull);
      expect(checkNightTimes(fellAsleep, null), isNull);
      expect(checkNightTimes(null, DateTime(2026, 11, 17, 7)), isNull);
    });

    test('waking up before going to bed is refused', () {
      expect(
        checkNightTimes(fellAsleep, DateTime(2026, 11, 16, 23)),
        isNotNull,
      );
      expect(checkNightTimes(fellAsleep, fellAsleep), isNotNull);
    });

    test('waking up more than a day later is refused', () {
      expect(checkNightTimes(fellAsleep, DateTime(2026, 11, 18, 0)), isNotNull);
    });
  });

  group('checkInBedTimes', () {
    final wentToBed = DateTime(2026, 11, 16, 23, 30);

    test('asleep after going to bed, or the same moment, is fine', () {
      expect(checkInBedTimes(wentToBed, DateTime(2026, 11, 17, 0, 10)), isNull);
      expect(checkInBedTimes(wentToBed, wentToBed), isNull);
      expect(checkInBedTimes(wentToBed, null), isNull);
    });

    test('asleep before going to bed is refused', () {
      expect(checkInBedTimes(wentToBed, DateTime(2026, 11, 16, 23)), isNotNull);
    });
  });

  test('localDateTimeOf reads the time as lived', () {
    expect(
      localDateTimeOf('2026-11-17T01:30:00.000+09:00'),
      DateTime(2026, 11, 17, 1, 30),
    );
  });

  test('formatShortDate', () {
    expect(formatShortDate(DateTime(2026, 11, 19)), 'Thu 19 Nov');
  });

  test('formatTimeAgo', () {
    expect(formatTimeAgo(const Duration(seconds: 30)), 'Just now');
    expect(formatTimeAgo(const Duration(minutes: 25)), '25 min ago');
    expect(formatTimeAgo(const Duration(hours: 3)), '3 h ago');
  });

  test('formatDuration', () {
    expect(formatDuration(const Duration(hours: 7, minutes: 30)), '7 h 30 min');
    expect(formatDuration(const Duration(hours: 8)), '8 h');
    expect(formatDuration(const Duration(minutes: 45)), '45 min');
  });

  test('clock times are written as HH:MM', () {
    expect(const ClockTime(7, 5).toString(), '07:05');
    expect(const ClockTime(23, 30).toString(), '23:30');
  });
}
