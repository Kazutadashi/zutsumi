// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep goal's fields on the Day goals screen.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/clock_time.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/when_rows.dart';
import '../sleep_actions.dart';
import '../sleep_log.dart';

/// "Asleep by" and "Up by", one row each, each clearable. A change
/// saves at once, from today on.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TimeRow(
          name: 'Asleep by',
          icon: Icons.bedtime_outlined,
          time: asleepBy,
          suggestion: const ClockTime(23, 0),
          onChanged: (time) => save(time, upBy),
          onCleared: () => save(null, upBy),
        ),
        const RowDivider(),
        TimeRow(
          name: 'Up by',
          icon: Icons.wb_sunny_outlined,
          time: upBy,
          suggestion: const ClockTime(7, 0),
          onChanged: (time) => save(asleepBy, time),
          onCleared: () => save(asleepBy, null),
        ),
      ],
    );
  }
}
