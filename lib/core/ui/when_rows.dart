// SPDX-License-Identifier: GPL-3.0-or-later

/// Rows for when something happened, in a form: its day and its time,
/// each a value to press, as the night's times are on Sleep.
library;

import 'package:material_ui/material_ui.dart';

import '../clock_time.dart';
import '../dates.dart';
import 'entry.dart';
import 'section.dart';
import 'tokens.dart';

/// The day something counts for, such as `Thu 17 Dec`. Pressed, the
/// calendar; no day after today, unless [allowsFuture].
class DayRow extends StatelessWidget {
  /// Creates the row.
  const DayRow({
    super.key,
    this.name = 'Day',
    required this.day,
    required this.onChanged,
    this.allowsFuture = false,
  });

  /// What the day is.
  final String name;

  /// The day shown (a date, no time).
  final DateTime day;

  /// Called with the newly picked day.
  final ValueChanged<DateTime> onChanged;

  /// Whether a day after today can be picked (up to a year ahead).
  final bool allowsFuture;

  Future<void> _pick(BuildContext context) async {
    final last = allowsFuture ? addDays(today(), 366) : today();
    final picked = await showDatePicker(
      context: context,
      initialDate: day.isAfter(last) ? last : day,
      firstDate: DateTime(2000),
      lastDate: last,
      helpText: name,
    );
    if (picked != null) {
      onChanged(DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = formatShortDate(day);
    return ListRow(
      icon: Icons.event,
      name: name,
      onTap: () => _pick(context),
      trailing: EntryValue(
        text: shown,
        onTap: () => _pick(context),
        semanticLabel: '$name, $shown',
      ),
    );
  }
}

/// A time on the clock, such as `19:30`, or `--:--` while it is not
/// known ([time] null). Pressed, the clock, starting at the time, else
/// at [suggestion], else now.
class TimeRow extends StatelessWidget {
  /// Creates the row.
  const TimeRow({
    super.key,
    required this.name,
    this.icon = Icons.schedule,
    required this.time,
    required this.onChanged,
    this.suggestion,
    this.onCleared,
  });

  /// Called when the quiet clear button is pressed; the button shows
  /// only while a time is set, and only for a time that may be left
  /// empty (this not null).
  final VoidCallback? onCleared;

  /// What the time is, such as `Eaten at`.
  final String name;

  /// The row's icon.
  final IconData icon;

  /// The time shown, or null for not known.
  final ClockTime? time;

  /// Called with the newly picked time.
  final ValueChanged<ClockTime> onChanged;

  /// Where the clock starts when [time] is null.
  final ClockTime? suggestion;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final start = time ?? suggestion ?? ClockTime(now.hour, now.minute);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start.hour, minute: start.minute),
      helpText: name,
    );
    if (picked != null) {
      onChanged(ClockTime(picked.hour, picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final time = this.time;
    final onCleared = this.onCleared;
    final value = EntryValue(
      text: time == null ? '--:--' : time.shown,
      isEmpty: time == null,
      onTap: () => _pick(context),
      semanticLabel: '$name, ${time == null ? 'not set' : time.shown}',
    );
    return ListRow(
      icon: icon,
      name: name,
      onTap: () => _pick(context),
      trailing: time == null || onCleared == null
          ? value
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Clear $name',
                  iconSize: 18,
                  color: Palette.of(context).text3,
                  icon: const Icon(Icons.close),
                  onPressed: onCleared,
                ),
                value,
              ],
            ),
    );
  }
}
