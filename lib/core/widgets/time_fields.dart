// SPDX-License-Identifier: GPL-3.0-or-later

/// Fields for a time, or a date and time, that open the system pickers.
library;

import 'package:material_ui/material_ui.dart';

import '../clock_time.dart';
import '../dates.dart';
import 'section_card.dart';

/// A time the user can change. It looks like a text field (outline and
/// label), and tapping it opens the system clock picker.
///
/// [time] null shows "Not set".
class TimeField extends StatelessWidget {
  /// Creates the field showing [time] with [label].
  const TimeField({
    super.key,
    required this.label,
    required this.time,
    required this.onChanged,
    this.suggestion,
    this.onCleared,
  });

  /// Called when the small clear button inside the field is pressed; the
  /// button shows only while a time is set, in place of the clock. Null
  /// for a time that cannot be left empty.
  final VoidCallback? onCleared;

  /// What the time is, for example `Start`.
  final String label;

  /// The time shown, or null for "Not set".
  final ClockTime? time;

  /// Where the picker starts when [time] is null; now if not given.
  final ClockTime? suggestion;

  /// Called with the newly picked time.
  final ValueChanged<ClockTime> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final start = time ?? suggestion ?? ClockTime(now.hour, now.minute);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start.hour, minute: start.minute),
      helpText: label,
    );
    if (picked != null) {
      onChanged(ClockTime(picked.hour, picked.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final time = this.time;
    final textTheme = Theme.of(context).textTheme;
    final onCleared = this.onCleared;
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.zero,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          // Inside the field, small and gray: part of it, not a second
          // control beside it.
          suffixIcon: time != null && onCleared != null
              ? IconButton(
                  tooltip: 'Clear $label',
                  iconSize: 18,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  icon: const Icon(Icons.close),
                  onPressed: onCleared,
                )
              : const Icon(Icons.schedule),
        ),
        child: Text(
          time == null ? 'Not set' : time.shown,
          style: time == null
              ? textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )
              : textTheme.titleLarge,
        ),
      ),
    );
  }
}

/// A day the user can change, such as "Thu 19 Nov". It looks like a
/// text field (outline and label), and tapping it opens the calendar. No
/// day after today can be picked, as nothing can be logged there yet,
/// unless [allowsFuture] (for a plan, such as a goal from next week).
class DateField extends StatelessWidget {
  /// Creates the field showing [day] with [label].
  const DateField({
    super.key,
    required this.label,
    required this.day,
    required this.onChanged,
    this.allowsFuture = false,
  });

  /// What the day is, for example `Day`.
  final String label;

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
      helpText: label,
    );
    if (picked != null) {
      onChanged(DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _pick(context),
      borderRadius: BorderRadius.zero,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(
          _shortDay(day),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}

/// [day] briefly enough for half a phone's width: `Today`, `Yesterday`,
/// or the date, such as `19 Nov`.
String _shortDay(DateTime day) {
  final daysAgo = daysBetween(day, today());
  if (daysAgo == 0) {
    return 'Today';
  }
  if (daysAgo == 1) {
    return 'Yesterday';
  }
  return '${day.day} ${shortMonthName(day.month)}';
}

/// A day and a time side by side at equal width, such as when a meal was
/// eaten: the [day] it counts for, and the [time] on the clock (null for
/// "Not set"). Changing the day moves the thing to another day.
class DayAndTimeFields extends StatelessWidget {
  /// Creates the two fields.
  const DayAndTimeFields({
    super.key,
    required this.day,
    required this.time,
    required this.onDayChanged,
    required this.onTimeChanged,
  });

  /// The day shown.
  final DateTime day;

  /// The time shown, or null for "Not set".
  final ClockTime? time;

  /// Called with a newly picked day.
  final ValueChanged<DateTime> onDayChanged;

  /// Called with a newly picked time.
  final ValueChanged<ClockTime> onTimeChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: DateField(label: 'Day', day: day, onChanged: onDayChanged),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TimeField(
            label: 'Eaten at',
            time: time,
            onChanged: onTimeChanged,
          ),
        ),
      ],
    );
  }
}

/// A date and time the user can change, such as "Thu 19 Nov, 01:00". It
/// looks like a text field (outline and label).
///
/// The usual change is the time, so tapping the field opens the clock
/// picker straight away, and [momentFor] works out the date (a bedtime of
/// 01:00 is on the next calendar day). The calendar button changes the
/// date itself, for the rare case where that is wrong.
///
/// [value] null shows "Not set"; the pickers then open at [suggestion].
class DateTimeField extends StatelessWidget {
  /// Creates the field.
  const DateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.suggestion,
    required this.momentFor,
    required this.onChanged,
    this.isCompact = false,
  });

  /// One line instead of two: the time large and its date small after
  /// it, for a screen with several such fields one above another.
  final bool isCompact;

  /// What the moment is, for example `Fell asleep`.
  final String label;

  /// The chosen moment, or null if none yet.
  final DateTime? value;

  /// Where the pickers start when [value] is null.
  final DateTime suggestion;

  /// Turns a picked clock time into a moment, choosing its date.
  final DateTime Function(ClockTime time) momentFor;

  /// Called with the newly picked moment.
  final ValueChanged<DateTime> onChanged;

  Future<void> _pickTime(BuildContext context) async {
    final start = value ?? suggestion;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: start.hour, minute: start.minute),
      helpText: label,
    );
    if (picked != null) {
      onChanged(momentFor(ClockTime(picked.hour, picked.minute)));
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final start = value ?? suggestion;
    final picked = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(2000),
      lastDate: DateTime(start.year + 1),
      helpText: label,
    );
    if (picked != null) {
      onChanged(
        DateTime(
          picked.year,
          picked.month,
          picked.day,
          start.hour,
          start.minute,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: () => _pickTime(context),
      borderRadius: BorderRadius.zero,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: IconButton(
            tooltip: 'Change date',
            icon: const Icon(Icons.event),
            onPressed: () => _pickDate(context),
          ),
        ),
        // Two lines either way, so a field that is not set is as tall as
        // one that is, and side-by-side fields line up. Compact: one line
        // either way, the date after the time.
        child: isCompact
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  // Shrinks rather than overflow with very large text.
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _time(textTheme, muted),
                    ),
                  ),
                  if (value != null) ...[
                    const SizedBox(width: Spacing.small),
                    Flexible(
                      child: Text(
                        formatShortDate(value),
                        style: textTheme.bodyMedium?.copyWith(color: muted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value == null ? ' ' : formatShortDate(value),
                    style: textTheme.bodyMedium,
                  ),
                  _time(textTheme, muted),
                ],
              ),
      ),
    );
  }

  /// The time, large; or "Not set", smaller so it does not read as a
  /// time, but on a line of the same height.
  Widget _time(TextTheme textTheme, Color muted) {
    final value = this.value;
    return Text(
      value == null ? 'Not set' : showTimeOfDay(value),
      style: value == null
          ? textTheme.bodyLarge?.copyWith(color: muted)
          : textTheme.titleLarge,
      strutStyle: StrutStyle.fromTextStyle(
        textTheme.titleLarge!,
        forceStrutHeight: true,
      ),
    );
  }
}

/// Asks for a clock time with the time picker, opening at [start], and
/// turns it into a moment with [momentFor]; null if cancelled.
Future<DateTime?> pickMomentTime(
  BuildContext context, {
  required String label,
  required DateTime start,
  required DateTime Function(ClockTime time) momentFor,
}) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: start.hour, minute: start.minute),
    helpText: label,
  );
  return picked == null
      ? null
      : momentFor(ClockTime(picked.hour, picked.minute));
}

/// Asks for another date for [start] with the date picker, keeping its
/// clock time; null if cancelled.
Future<DateTime?> pickMomentDate(
  BuildContext context, {
  required String label,
  required DateTime start,
}) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: DateTime(2000),
    lastDate: DateTime(start.year + 1),
    helpText: label,
  );
  return picked == null
      ? null
      : DateTime(
          picked.year,
          picked.month,
          picked.day,
          start.hour,
          start.minute,
        );
}
