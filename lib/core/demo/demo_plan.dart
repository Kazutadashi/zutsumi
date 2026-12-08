// SPDX-License-Identifier: GPL-3.0-or-later

/// Making up data for the demo: a few weeks of everyday use, ending now.
///
/// Each module makes up its own events (see `ZutsumiModule.demoEvents`),
/// and rows of its tables (with [DemoPlan.addRow]), with the help of a
/// [DemoPlan], so a new module can add demo data
/// without changing anything here. The events are made fresh each time,
/// around today, so the demo always looks current; nothing is stored in
/// the app and nothing is downloaded.
library;

import 'dart:math';

import '../dates.dart';
import '../events/event.dart';
import '../events/timestamp.dart';
import '../events/uuid_v7.dart';
import '../events/event_files.dart';
import '../events/event_log_reader.dart';
import '../tables/object_table.dart';

/// The demo's device: the made-up events look as if another phone wrote
/// them. A fixed id, so it never clashes with a real device.
const String demoDeviceId = '01900000-0000-7000-8000-00000000de30';

/// The demo device's name, shown in Settings under Devices.
const String demoDeviceName = 'Example data';

/// One made-up event, before it is written out.
class DemoEvent {
  /// Creates an event that happened at [moment].
  const DemoEvent({
    required this.id,
    required this.moment,
    required this.module,
    required this.type,
    required this.data,
  });

  /// The event's id. Other events refer to it: a meal to its food, a
  /// check-off to its habit.
  final String id;

  /// When it was recorded.
  final DateTime moment;

  /// The module, such as `food`.
  final String module;

  /// The event type, such as `food_created`.
  final String type;

  /// The event's data, as described in `docs/data-format.md`.
  final Map<String, Object?> data;
}

/// The days the demo covers, ending today, and helpers for making up
/// events on them.
///
/// Its random numbers come from a fixed seed, so the demo is the same
/// every time apart from the dates.
class DemoPlan {
  /// Creates a plan for [dayCount] days ending on the day of [now]:
  /// about six months, so the charts have a real history to show.
  DemoPlan({required this.now, this.dayCount = 182})
    : today = currentDay(now),
      random = Random(20261120);

  /// The moment the demo starts. Nothing is made up after it.
  final DateTime now;

  /// The day of [now] (see `currentDay`), at midnight.
  final DateTime today;

  /// How many days the demo covers.
  final int dayCount;

  /// Random numbers for making things vary from day to day.
  final Random random;

  /// Rows made up for object tables, such as the food list, by table.
  final Map<TableSpec, List<Map<String, String>>> tableRows = {};

  /// Makes up a row of [spec]'s table with [fields], made at [moment],
  /// and returns its new id.
  String addRow(TableSpec spec, DateTime moment, Map<String, String> fields) {
    final id = generateUuidV7(now: moment, random: random);
    (tableRows[spec] ??= []).add(
      stampRow(
        {spec.idColumn: id, ...fields},
        before: null,
        now: moment,
        deviceId: demoDeviceId,
      ),
    );
    return id;
  }

  /// The first day, at midnight.
  DateTime get firstDay => addDays(today, -(dayCount - 1));

  /// Every day the demo covers, oldest first.
  List<DateTime> get days => [
    for (var index = 0; index < dayCount; index++) addDays(firstDay, index),
  ];

  /// How many days before today [day] is: 0 for today.
  int daysAgo(DateTime day) => today.difference(day).inDays;

  /// [hours] after midnight on [day], such as 7.5 for 07:30. Hours past
  /// 24 run into the next morning.
  DateTime at(DateTime day, double hours) =>
      day.add(Duration(minutes: (hours * 60).round()));

  /// Whether [day] is one of the demo's full days, when every goal is
  /// met: today (so Home opens gold), and about two days in five
  /// before it. Every module asks this, so they agree. Worked out from
  /// the date alone, not from [random], so asking never changes the
  /// other numbers.
  bool isFullDay(DateTime day) {
    if (daysAgo(day) == 0) {
      return true;
    }
    final seed = day.year * 10000 + day.month * 100 + day.day;
    return Random(seed).nextDouble() < 0.4;
  }

  /// [hours] after midnight on [day], but on today never later than
  /// just before [now]: for what is done in the morning (waking up,
  /// a workout), so it shows even when the demo starts early.
  DateTime soFar(DateTime day, double hours) {
    final planned = at(day, hours);
    if (daysAgo(day) != 0) {
      return planned;
    }
    final latest = now.subtract(const Duration(minutes: 2));
    final earliest = at(day, 0.05);
    if (planned.isBefore(latest)) {
      return planned;
    }
    return latest.isBefore(earliest) ? earliest : latest;
  }

  /// A random amount between -[spread] and +[spread].
  double wobble(double spread) => (random.nextDouble() * 2 - 1) * spread;

  /// Whether something happens, with the given [chance] from 0 to 1.
  bool chance(double chance) => random.nextDouble() < chance;

  /// Makes up an event recorded at [moment].
  ///
  /// Its id draws from [random], so every event shifts the numbers that
  /// follow. Events added to the demo later can pass their own
  /// [idRandom] instead, so the rest of the demo stays as it was.
  DemoEvent event(
    DateTime moment,
    String module,
    String type,
    Map<String, Object?> data, {
    Random? idRandom,
  }) {
    return DemoEvent(
      id: generateUuidV7(now: moment, random: idRandom ?? random),
      moment: moment,
      module: module,
      type: type,
      data: data,
    );
  }
}

/// The demo's data folder: [events] as the event file, oldest first,
/// from the demo device, and the rows of [plan]'s tables, as files by
/// their path. Events after [plan]'s `now` are left out: the demo never
/// shows something that has not happened yet.
Map<String, String> demoFiles(DemoPlan plan, List<DemoEvent> events) {
  final sorted = [
    for (final event in events)
      if (!event.moment.isAfter(plan.now)) event,
  ]..sort((a, b) => a.moment.compareTo(b.moment));
  final lines = StringBuffer();
  for (final demo in sorted) {
    final recordedAt = formatTimestamp(demo.moment);
    final event = Event(
      formatVersion: currentFormatVersion,
      id: demo.id,
      recordedAt: recordedAt,
      recordedAtUtc: parseTimestamp(recordedAt)!,
      deviceId: demoDeviceId,
      deviceName: demoDeviceName,
      module: demo.module,
      type: demo.type,
      data: demo.data,
    );
    lines.writeln(event.toJsonLine());
  }
  return {
    '$eventsFolderName/$eventsFileName': lines.toString(),
    for (final MapEntry(key: spec, value: rows) in plan.tableRows.entries)
      spec.path: rows
          .fold(ObjectTable.empty(spec), (table, row) => table.withRow(row))
          .toCsv(),
  };
}
