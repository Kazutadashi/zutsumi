// SPDX-License-Identifier: GPL-3.0-or-later

/// The home tab: the day at a glance.
///
/// A greeting and the date, then one row per module with the day's
/// figure and its goal marks, then the week as a table. The bar at the
/// bottom leads to each module; the header's buttons open Charts and
/// Settings.
library;

import 'package:material_ui/material_ui.dart';

import '../modules/all_modules.dart';
import 'app_state.dart';
import 'dates.dart';
import 'day_goals_screen.dart';
import 'events/event_log.dart';
import 'module.dart';
import 'ui/screen_header.dart';
import 'ui/section.dart';
import 'ui/tokens.dart';
import 'widgets/follows_today.dart';
import 'widgets/week_grid.dart';

/// The home tab.
class TodayScreen extends StatefulWidget {
  /// Creates the home tab.
  const TodayScreen({
    super.key,
    required this.appState,
    required this.onOpenSettings,
    required this.onOpenCharts,
    required this.onOpenModule,
  });

  /// The app-wide state.
  final AppState appState;

  /// Opens the settings screen.
  final VoidCallback onOpenSettings;

  /// Opens the charts screen.
  final VoidCallback onOpenCharts;

  /// Opens the tab of the module at this place in `allModules`, when its
  /// row is pressed.
  final ValueChanged<int> onOpenModule;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

// FollowsToday redraws the page every minute and moves on at midnight.
class _TodayScreenState extends State<TodayScreen> with FollowsToday {
  @override
  AppState get dayState => widget.appState;

  // The last of the seven days in the week table, or null for today. It
  // stays put while the day shown is among the seven (pressing a day in
  // the table moves only the highlight), and moves when it is not.
  DateTime? _gridEnd;

  /// The last day of the week table for showing [day]: the table's
  /// current seven days if [day] is one of them, else the seven ending
  /// on [day].
  DateTime _gridEndFor(DateTime day) {
    final end = _gridEnd ?? today();
    final isInGrid = !day.isAfter(end) && !day.isBefore(addDays(end, -6));
    final newEnd = isInGrid ? end : day;
    // Remembered without a redraw: it only changes along with the day,
    // which already redraws.
    _gridEnd = newEnd == today() ? null : newEnd;
    return newEnd;
  }

  void _openDayGoals(DateTime day) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            DayGoalsScreen(appState: widget.appState, day: day),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final now = DateTime.now();
    final day = shownDay;
    final gridEnd = _gridEndFor(day);
    final weekRows = <WeekGridRow>[
      for (final module in allModules)
        for (final row in module.weekRows(appState, gridEnd))
          (title: module.title, icon: module.icon, row: row),
    ];
    // Each module's goals that count on the day, for its marks.
    final goals = [
      for (final module in allModules)
        module.dayGoals(appState, day).where((goal) => goal.counts).toList(),
    ];
    final allGoals = goals.expand((list) => list).toList();
    final metCount = allGoals.where((goal) => goal.isMet).length;
    return Scaffold(
      body: LandscapePage(
        headerHeight: _HomeHeader.heightFor(context),
        header: _HomeHeader(
          heading: showsToday ? greetingFor(now) : 'Looking back',
          day: day,
          showsToday: showsToday,
          onDayChanged: showDay,
          staleDevice: _staleDevice(appState, now),
          onExplainStale: (stale) =>
              _explainStaleDevice(context, appState, stale),
          onOpenCharts: widget.onOpenCharts,
          onOpenSettings: widget.onOpenSettings,
        ),
        body: RefreshIndicator(
          // Pull down to read the data folder again, for example after a
          // sync.
          onRefresh: appState.reloadEvents,
          child: ListView(
            // Pull to refresh works even when the content is short.
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: Space.x32),
            children: [
              Section(
                label: showsToday ? 'Today' : formatShortDate(day),
                isFirst: true,
                children: [
                  for (final (index, module) in allModules.indexed)
                    _ModuleRow(
                      module: module,
                      row: module.homeRow(appState, day, now),
                      goals: goals[index],
                      onTap: () => widget.onOpenModule(index),
                    ),
                  // The day's goals, all together: how many are met, and
                  // the screen to set them.
                  ListRow(
                    icon: Icons.flag_outlined,
                    name: 'Day goals',
                    opens: true,
                    // Its number ends where the modules' numbers end: the
                    // unit's and marks' room, less the chevron's.
                    trailing: allGoals.isEmpty
                        ? null
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Figure(number: '$metCount / ${allGoals.length}'),
                              SizedBox(
                                width:
                                    MediaQuery.textScalerOf(context)
                                        .clamp(maxScaleFactor: 1.5)
                                        .scale(_unitWidth) +
                                    _marksWidth -
                                    _chevronWidth,
                              ),
                            ],
                          ),
                    onTap: () => _openDayGoals(day),
                  ),
                ],
              ),
              if (weekRows.isNotEmpty)
                Section(
                  label: 'Week',
                  children: [
                    WeekGrid(
                      end: gridEnd,
                      day: day,
                      rows: weekRows,
                      onDaySelected: showDay,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The goal marks' column: one mark wide, with a gap before it. The
/// marks stand one above the other, so every row's column is as wide,
/// however many goals it has.
const double _marksWidth = 20;

/// The side of a goal mark.
const double _markSize = 8;

/// The room for a unit after its number (`kcal`, `sets`, `h`), at the
/// normal text size: the same on every row, so the numbers end at the
/// same place, digit under digit.
const double _unitWidth = 34;

/// The room a row's chevron takes (see [ListRow.opens]): its gap and
/// the icon.
const double _chevronWidth = Space.x4 + 20;

/// One module's row on Home: its icon and name with its [row]'s detail
/// line, then its figure and unit, then a mark per goal that counts on the
/// day, one above the other:
/// filled when met, an outline when not. Pressed, it opens the module.
class _ModuleRow extends StatelessWidget {
  const _ModuleRow({
    required this.module,
    required this.row,
    required this.goals,
    required this.onTap,
  });

  final ZutsumiModule module;
  final HomeRow row;

  /// The module's goals that count on the day.
  final List<DayGoal> goals;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = row.detail;
    final met = goals.where((goal) => goal.isMet).length;
    return Semantics(
      label: goals.isEmpty ? null : '$met of ${goals.length} goals met',
      child: ListRow(
        icon: module.icon,
        name: module.title,
        detail: detail == null || detail.isEmpty ? null : detail,
        onTap: onTap,
        // The number, its unit in a slot of its own, then the marks:
        // every column as wide on every row, so the numbers' last
        // digits stand one under the other.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Figure(number: row.number),
            SizedBox(
              width: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.5)
                  .scale(_unitWidth),
              child: Padding(
                padding: const EdgeInsets.only(left: Space.x4),
                child: Text(
                  row.number == null ? '' : row.unit ?? '',
                  style: TypeScale.of(context).small,
                  maxLines: 1,
                ),
              ),
            ),
            SizedBox(
              width: _marksWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (index, goal) in goals.indexed) ...[
                    if (index > 0) const SizedBox(height: Space.x4),
                    Container(
                      width: _markSize,
                      height: _markSize,
                      decoration: BoxDecoration(
                        color: goal.isMet ? palette.accent : null,
                        border: Border.all(
                          color: goal.isMet ? palette.accent : palette.text3,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Home's header on the landscape: the greeting (or "Looking back") and
/// the date under it, which opens the calendar; looking back, a Today
/// button. At the right: a warning when another device is behind, then
/// Charts and Settings.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.heading,
    required this.day,
    required this.showsToday,
    required this.onDayChanged,
    required this.staleDevice,
    required this.onExplainStale,
    required this.onOpenCharts,
    required this.onOpenSettings,
  });

  /// The header's height: the greeting's line and the date's, both
  /// growing with the text size, under a small margin.
  static double heightFor(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final dateLine = scaler.scale(21);
    return Space.x8 +
        scaler.scale(34) +
        (dateLine > Space.row ? dateLine : Space.row);
  }

  final String heading;
  final DateTime day;
  final bool showsToday;
  final ValueChanged<DateTime> onDayChanged;
  final ({DeviceLastSeen device, int days})? staleDevice;
  final ValueChanged<({DeviceLastSeen device, int days})> onExplainStale;
  final VoidCallback onOpenCharts;
  final VoidCallback onOpenSettings;

  Future<void> _pickDay(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      // Only days that have been: there is no data ahead.
      lastDate: today(),
    );
    if (picked != null) {
      onDayChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final stale = staleDevice;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.x16, Space.x8, Space.x4, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heading,
                  style: type.title.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w300,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Flexible(
                      child: Semantics(
                        button: true,
                        label: 'Pick a day, ${describeToday(day)} shown',
                        excludeSemantics: true,
                        child: InkWell(
                          onTap: () => _pickDay(context),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: Space.row,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: 1,
                              child: Text(
                                describeToday(day),
                                style: type.body.copyWith(color: palette.text2),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (!showsToday)
                      TextButton(
                        onPressed: () => onDayChanged(today()),
                        child: const Text('Today'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Only when another device has not been heard from in a while,
          // so missing entries are not a surprise.
          if (stale != null)
            HeaderAction(
              icon: Icons.sync_problem,
              tooltip:
                  '${stale.device.deviceName} is ${stale.days} days behind',
              onPressed: () => onExplainStale(stale),
            ),
          HeaderAction(
            icon: Icons.insights,
            tooltip: 'Charts',
            onPressed: onOpenCharts,
          ),
          HeaderAction(
            icon: Icons.settings_outlined,
            tooltip: 'Settings',
            onPressed: onOpenSettings,
          ),
        ],
      ),
    );
  }
}

/// How long another device can be quiet before Home mentions it: a few
/// days, so a device used now and then does not warn all the time.
const Duration _staleAfter = Duration(days: 3);

/// Another device that has not been heard from in a while: the one
/// heard from longest ago, if that is more than [_staleAfter], and the
/// user has not said it is no longer in use. Null when there is none.
({DeviceLastSeen device, int days})? _staleDevice(
  AppState appState,
  DateTime now,
) {
  final eventLog = appState.eventLog;
  final settings = appState.settings;
  if (eventLog == null || settings == null) {
    return null;
  }
  DeviceLastSeen? oldest;
  for (final device in eventLog.lastSeenByDevice.values) {
    if (device.deviceId == settings.deviceId ||
        settings.unusedDeviceIds.contains(device.deviceId)) {
      continue;
    }
    if (oldest == null ||
        device.latestRecordedAtUtc.isBefore(oldest.latestRecordedAtUtc)) {
      oldest = device;
    }
  }
  if (oldest == null) {
    return null;
  }
  final quiet = now.toUtc().difference(oldest.latestRecordedAtUtc);
  if (quiet < _staleAfter) {
    return null;
  }
  return (device: oldest, days: quiet.inDays);
}

/// Says what the warning means and what to do: open Zutsumi on that device
/// so it catches up, or, if it is no longer used, stop the warning.
Future<void> _explainStaleDevice(
  BuildContext context,
  AppState appState,
  ({DeviceLastSeen device, int days}) stale,
) async {
  final name = stale.device.deviceName;
  final isUnused = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.sync_problem),
      title: Text('$name is ${stale.days} days behind'),
      content: Text(
        'Nothing new from $name has reached this device since '
        '${formatDateAndTime(stale.device.latestRecordedAtUtc)}. If you '
        'still use it, open Zutsumi there with your sync app running, and '
        'its entries will arrive here. If you no longer use it, this '
        'warning can stop; its data stays.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('No longer in use'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  if (isUnused == true) {
    await appState.setDeviceUnused(stale.device.deviceId, isUnused: true);
  }
}

/// A greeting for the time of day: `Good morning` from 05:00, `Good
/// afternoon` from noon and `Good evening` from 18:00 through the small
/// hours (nobody says good morning at 01:00).
String greetingFor(DateTime moment) {
  final hour = moment.hour;
  if (hour >= 5 && hour < 12) {
    return 'Good morning';
  }
  if (hour >= 12 && hour < 18) {
    return 'Good afternoon';
  }
  return 'Good evening';
}
