// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep goal's fields on the Day goals screen.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/clock_time.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/time_fields.dart';
import '../sleep_actions.dart';
import '../sleep_log.dart';

/// "Asleep by" and "Up by", side by side, each clearable from inside
/// the field. A change saves at once, from today on.
class SleepGoalFields extends StatelessWidget {
  /// Creates the fields.
  const SleepGoalFields({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final todayDate = formatDate(today());
    final goal = SleepLog.of(appState).goalOn(todayDate);
    final asleepBy = goal?.asleepBy;
    final upBy = goal?.upBy;
    Future<void> save(ClockTime? newAsleepBy, ClockTime? newUpBy) =>
        saveOrShowError(
          context,
          () => SleepActions(appState)
              .setGoal(date: todayDate, asleepBy: newAsleepBy, upBy: newUpBy),
        );
    return Row(
      children: [
        Expanded(
          child: _ClearableTime(
            label: 'Asleep by',
            time: asleepBy,
            suggestion: const ClockTime(23, 0),
            onChanged: (time) => save(time, upBy),
          ),
        ),
        const SizedBox(width: Spacing.small),
        Expanded(
          child: _ClearableTime(
            label: 'Up by',
            time: upBy,
            suggestion: const ClockTime(7, 0),
            onChanged: (time) => save(asleepBy, time),
          ),
        ),
      ],
    );
  }
}

/// A [TimeField] that can be cleared, with the small clear button inside
/// it, shown while it is set.
class _ClearableTime extends StatelessWidget {
  const _ClearableTime({
    required this.label,
    required this.time,
    required this.suggestion,
    required this.onChanged,
  });

  final String label;
  final ClockTime? time;
  final ClockTime suggestion;

  /// Called with the new time, or null when cleared.
  final ValueChanged<ClockTime?> onChanged;

  @override
  Widget build(BuildContext context) {
    return TimeField(
      label: label,
      time: time,
      suggestion: suggestion,
      onChanged: onChanged,
      onCleared: () => onChanged(null),
    );
  }
}
