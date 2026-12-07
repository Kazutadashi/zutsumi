// SPDX-License-Identifier: GPL-3.0-or-later

/// The home tab: a quick glance at the day so far.
///
/// Like a weather app, it is information: a greeting, the date, and a
/// grid of tiles from every module. The bar at the bottom leads to each
/// module; the gear opens Settings and the chart button the charts.
library;

import 'package:material_ui/material_ui.dart';

import '../modules/all_modules.dart';
import 'app_state.dart';
import 'dates.dart';
import 'day_goals_screen.dart';
import 'events/event_log.dart';
import 'module.dart';
import 'widgets/day_goals_bar.dart';
import 'widgets/follows_today.dart';
import 'widgets/info_tile.dart';
import 'widgets/section_card.dart';
import 'widgets/sky_header.dart';
import 'widgets/week_grid.dart';
import 'widgets/iso_void.dart';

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

  /// Opens the charts screen, from the chart button and the Lately card.
  final VoidCallback onOpenCharts;

  /// Opens the tab of the module at this place in `allModules`, when its
  /// tile is tapped.
  final ValueChanged<int> onOpenModule;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

// FollowsToday redraws the tiles every minute, so "25 min ago" and
// "Awake for" stay current while the screen is open.
class _TodayScreenState extends State<TodayScreen> with FollowsToday {
  @override
  AppState get dayState => widget.appState;

  // The last of the seven days in the week grid, or null for today. It
  // stays put while the day shown is among the seven (tapping a day in
  // the grid moves only the highlight), and moves when it is not.
  DateTime? _gridEnd;

  /// The page's scrolling, which the void's grid follows so it stays
  /// lined up with the landscape's.
  final ScrollController _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Everything under the landscape, measured after each layout to
  /// work out [_landscapeGrowth].
  final GlobalKey _belowLandscape = GlobalKey();

  /// How much taller than [_landscapeHeight] the landscape is drawn: on
  /// a tall phone, the room the page would otherwise leave empty at the
  /// bottom (up to [_mostGrowth]), so Home ends at the tab bar.
  double _landscapeGrowth = 0;

  /// After a layout: makes the landscape fill what the page leaves empty
  /// of the [viewport] height. The page's height does not depend on the
  /// landscape's, so this settles after one more frame.
  void _fitLandscape(double viewport, double topInset, double landscapeHeight) {
    final below = _belowLandscape.currentContext?.findRenderObject();
    if (!mounted || below is! RenderBox || !below.hasSize) {
      return;
    }
    final free = viewport - topInset - landscapeHeight - below.size.height;
    final growth = free.clamp(0.0, _mostGrowth);
    if ((growth - _landscapeGrowth).abs() > 0.5) {
      setState(() => _landscapeGrowth = growth);
    }
  }

  /// The last day of the week grid for showing [day]: the grid's current
  /// seven days if [day] is one of them, else the seven ending on [day].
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
    // One tile per module, the same shape each, in a grid.
    final tiles = [
      for (final (index, module) in allModules.indexed)
        _tileFor(module, appState, day, now, () => widget.onOpenModule(index)),
    ];
    // The modules' rows of the week grid, for those that have any.
    final gridEnd = _gridEndFor(day);
    final weekRows = <WeekGridRow>[
      for (final module in allModules)
        for (final row in module.weekRows(appState, gridEnd))
          (title: module.title, icon: module.icon, row: row),
    ];
    // Every module's goals for the day: the thin bar, and the gold
    // finish once all are met.
    final goals = [
      for (final module in allModules) ...module.dayGoals(appState, day),
    ];
    final isFull = isFullDay(goals);
    final staleDevice = _staleDevice(appState, now);
    final topInset = MediaQuery.paddingOf(context).top;
    // On a short screen (a phone on its side) a lower landscape, so the
    // tiles come into view.
    final landscapeHeight = _landscapeHeightFor(MediaQuery.sizeOf(context));
    return Scaffold(
      body: IsoVoid(
        scroll: _scroll,
        // Home draws its own land, under its sky.
        withLand: false,
        // The tab floats in the isometric void (see iso_void.dart).
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Measured after this frame, to fit the landscape to the screen.
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _fitLandscape(
                constraints.maxHeight,
                topInset,
                landscapeHeight,
              ),
            );
            return RefreshIndicator(
              // Pull down to read the data folder again, for example after a
              // sync.
              onRefresh: appState.reloadEvents,
              child: ListView(
                controller: _scroll,
                // Pull to refresh works even when the content is short.
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: [
                  // The landscape behind the whole page, at least a
                  // screen tall: it runs up behind the status bar, with
                  // the greeting and the gear on its sky, and on down
                  // under everything else, sinking into the page's grid.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: SkyHeader(
                            phase: SkyPhase.of(now),
                            skyHeight:
                                topInset + landscapeHeight + _landscapeGrowth,
                            clearTop: topInset + 64,
                            // New land each day, the same all day long.
                            seed: SkyHeader.seedFor(today()),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Stack(
                              children: [
                                SizedBox(
                                  height:
                                      topInset +
                                      landscapeHeight +
                                      _landscapeGrowth,
                                ),
                                // How much of the day's goals is done: a thin bar along
                                // the landscape's foot, where it fades into the page, so
                                // it takes no room of its own. It opens the Day goals.
                                // The same side margins as the table and tiles under
                                // it, so their edges line up.
                                Positioned(
                                  left: _pageMargin,
                                  right: _pageMargin,
                                  bottom: 0,
                                  child: DayGoalsBar(
                                    goals: goals,
                                    date: formatDate(day),
                                    onPressed: () => _openDayGoals(day),
                                  ),
                                ),
                                // Everything about the day sits on the sky: the
                                // greeting, the date (pressed, it picks another day),
                                // and the app's places, Charts and Settings.
                                Positioned(
                                  top: topInset + 2,
                                  left: Spacing.screen,
                                  right: Spacing.tight,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: DayHeading(
                                          heading: showsToday
                                              ? greetingFor(now)
                                              : 'Looking back',
                                          day: day,
                                          showsToday: showsToday,
                                          onDayChanged: showDay,
                                        ),
                                      ),
                                      // Only when another device has not been heard
                                      // from in a while, so missing entries are not a
                                      // surprise: a small warning that says what to do.
                                      if (staleDevice != null)
                                        IconButton(
                                          tooltip:
                                              '${staleDevice.device.deviceName} is '
                                              '${staleDevice.days} days behind',
                                          color: Colors.white,
                                          icon: const Icon(Icons.sync_problem),
                                          onPressed: () => _explainStaleDevice(
                                            context,
                                            appState,
                                            staleDevice,
                                          ),
                                        ),
                                      IconButton(
                                        tooltip: 'Charts',
                                        color: Colors.white,
                                        icon: const Icon(Icons.insights),
                                        onPressed: widget.onOpenCharts,
                                      ),
                                      IconButton(
                                        tooltip: 'Settings',
                                        color: Colors.white,
                                        icon: const Icon(
                                          Icons.settings_outlined,
                                        ),
                                        onPressed: widget.onOpenSettings,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // On a full day the page itself changes: every accent
                            // fades to gold and the cards get a gold edge.
                            AnimatedTheme(
                              duration: const Duration(milliseconds: 900),
                              data: isFull
                                  ? fullDayTheme(Theme.of(context))
                                  : Theme.of(context),
                              child: Column(
                                key: _belowLandscape,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.all(_pageMargin),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        // The week first, the wider view; then today, module by
                                        // module.
                                        if (weekRows.isNotEmpty) ...[
                                          WeekGrid(
                                            end: gridEnd,
                                            day: day,
                                            rows: weekRows,
                                            onDaySelected: showDay,
                                          ),
                                          const SizedBox(height: tileGap),
                                        ],
                                        _TileGrid(tiles: tiles),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The side margin of everything under the landscape and of the goals
/// card on it, so their edges line up.
const double _pageMargin = 12;

/// How tall the landscape is under the status bar: room for the greeting
/// and the date on its sky, and the mountains and the goals card below.
const double _landscapeHeight = 150;

/// A screen shorter than this (a phone on its side) gets
/// [_shortLandscapeHeight].
const double _shortScreen = 500;

/// The landscape on a short screen: the greeting's sky and a low ridge.
const double _shortLandscapeHeight = 76;

/// The landscape's height on a screen of [size].
double _landscapeHeightFor(Size size) =>
    size.height < _shortScreen ? _shortLandscapeHeight : _landscapeHeight;

/// The most the landscape grows on a tall phone; past this, a page that
/// is still short leaves the rest empty rather than show a sky too big.
const double _mostGrowth = 160;

/// A soft shadow under white text on the landscape, so it stays
/// readable on light snow or a pale sky.
const List<Shadow> _onLandscape = [
  Shadow(color: Colors.black38, blurRadius: 6),
];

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

/// Says what the warning means and what to do: open Ippo on that device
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
        'still use it, open Ippo there with your sync app running, and '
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

/// The tile of [module] for [day]; tapping it calls [onTap].
Widget _tileFor(
  IppoModule module,
  AppState appState,
  DateTime day,
  DateTime now,
  VoidCallback onTap,
) {
  final tile = module.homeTile(appState, day, now);
  return HomeTileCard(
    onTap: onTap,
    icon: module.buildIcon(),
    title: module.title,
    value: tile.value,
    valueNote: tile.valueNote,
    mark: tile.mark,
    note: tile.note,
    rows: tile.rows,
  );
}

/// Lays out the tiles in rows, with every tile in a row as tall as the
/// tallest: two per row on a phone, more on a wide screen, and one per
/// row when the user has chosen large text.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;
    return LayoutBuilder(
      builder: (context, constraints) {
        // About 180 dp per tile, at least two and at most four.
        final perRow = largeText
            ? 1
            : (constraints.maxWidth / 180).floor().clamp(2, 4);
        return Column(
          children: [
            for (var start = 0; start < tiles.length; start += perRow)
              Padding(
                padding: EdgeInsets.only(top: start == 0 ? 0 : tileGap),
                child: _row(tiles.skip(start).take(perRow).toList(), perRow),
              ),
          ],
        );
      },
    );
  }

  /// One row of [columns] equal places; empty places stay empty.
  Widget _row(List<Widget> row, int columns) {
    // IntrinsicHeight gives every tile in the row one height.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var column = 0; column < columns; column++) ...[
            if (column > 0) const SizedBox(width: tileGap),
            Expanded(
              child: column < row.length ? row[column] : const SizedBox(),
            ),
          ],
        ],
      ),
    );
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

/// The greeting (or "Looking back") and, under it, the date shown. The
/// date is a button with a small arrow: it opens the calendar to look
/// back at another day. Looking back, "Back to today" follows it.
class DayHeading extends StatelessWidget {
  /// Creates the heading.
  const DayHeading({
    super.key,
    required this.heading,
    required this.day,
    required this.showsToday,
    required this.onDayChanged,
  });

  /// The greeting, or "Looking back".
  final String heading;

  /// The day shown.
  final DateTime day;

  /// Whether [day] is today.
  final bool showsToday;

  /// Called with a day picked, or today.
  final ValueChanged<DateTime> onDayChanged;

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
    final textTheme = Theme.of(context).textTheme;
    final dateStyle = textTheme.bodyMedium?.copyWith(
      color: Colors.white,
      shadows: _onLandscape,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            heading,
            style: textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w500,
              shadows: _onLandscape,
            ),
          ),
        ),
        // A Wrap, so with very large text "Back to today" goes under the
        // date rather than off the screen.
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              button: true,
              label: 'Pick a day, ${describeToday(day)} shown',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.zero,
                onTap: () => _pickDay(context),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(describeToday(day), style: dateStyle),
                      ),
                      const Icon(
                        Icons.arrow_drop_down,
                        color: Colors.white,
                        shadows: _onLandscape,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!showsToday) ...[
              TextButton(
                onPressed: () => onDayChanged(today()),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                child: const Text('Back to today'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
