// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep module's main screen: the night before the day, from going
/// to bed to waking up, and the day's naps.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/section_card.dart';
import '../sleep_actions.dart';
import '../nap.dart';
import '../sleep_goal.dart';
import '../sleep_log.dart';
import '../sleep_moment.dart';
import '../sleep_times.dart';
import 'nap_form_screen.dart';
import '../../../core/widgets/time_fields.dart';
import '../../../core/widgets/value_text.dart';
import '../../../core/widgets/tab_app_bar.dart';
import '../time_span_bar.dart';
import 'night_bars.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/iso_void.dart';

/// The wake-up time suggested until the first wake-up is logged.
const ClockTime _firstWakeGuess = ClockTime(7, 0);

/// The bedtime suggested until the first bedtime is logged.
const ClockTime _firstBedGuess = ClockTime(23, 0);

/// Shows one day's night, as a sleep tracker does: the night before the
/// day drawn as a bar, with the bedtime under its left end and the
/// wake-up under its right; then the day's naps.
///
/// Both times are usually typed in the morning, from a watch or from
/// memory, so the night is one card: its bedtime belongs to the day
/// before (a day runs from waking up to going to bed), its wake-up to
/// the day shown.
class SleepScreen extends StatefulWidget {
  /// Creates the screen.
  const SleepScreen({super.key, required this.appState});

  /// The app-wide state, with the event log.
  final AppState appState;

  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> with FollowsToday {
  @override
  AppState get dayState => widget.appState;

  void _open(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return IsoBackdrop(
      // The tab in Home's world: its sky behind the title, its land
      // under the page (see iso_void.dart).
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: tabAppBar(
          context,
          title: const Text('Sleep'),
          day: shownDay,
          onDayChanged: showDay,
        ),
        body: RefreshIndicator(
          // Pull down to read the data folder again, for example after a
          // sync.
          onRefresh: widget.appState.reloadEvents,
          child: ListenableBuilder(
            listenable: widget.appState,
            builder: (context, _) {
              final log = SleepLog.of(widget.appState);
              final date = formatDate(shownDay);
              final dayBefore = formatDate(addDays(shownDay, -1));
              final wakeUp = log.wakeUpOn(date);
              final bedtime = log.fellAsleepOf(dayBefore);
              return ListView(
                // Pull to refresh works even when the content is short.
                physics: const AlwaysScrollableScrollPhysics(),

                padding: pagePadding,
                children: [
                  if (log.invalidCount > 0)
                    ProblemText(
                      '${log.invalidCount} entries in the data could not be '
                      'read and are not shown.',
                    ),
                  _NightCard(
                    // A new card whenever the day or its saved times
                    // change, so the fields start from what is saved.
                    key: ValueKey(
                      '$date ${wakeUp?.id} ${wakeUp?.at} '
                      '${bedtime?.id} ${bedtime?.at}',
                    ),
                    appState: widget.appState,
                    log: log,
                    day: shownDay,
                    isToday: showsToday,
                    bedtime: bedtime,
                    wakeUp: wakeUp,
                  ),
                  // The day's naps, with Add in the header like every list.
                  SectionCard(
                    children: [
                      CardHeader(
                        icon: Icons.airline_seat_flat_outlined,
                        title: 'Naps',
                        action: ActionButton(
                          icon: Icons.add,
                          label: 'Add',
                          onPressed: () => _open(
                            NapFormScreen.addNap(
                              appState: widget.appState,
                              day: shownDay,
                            ),
                          ),
                        ),
                      ),
                      // No naps: the header alone says so, with Add; a line
                      // saying "none" would only push the page down.
                      if (log.napsOn(date).isNotEmpty) ...[
                        const SizedBox(height: 4),
                        ..._buildNaps(log.napsOn(date)),
                      ],
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _buildNaps(List<Nap> naps) {
    return [
      for (final nap in naps)
        ListTile(
          contentPadding: EdgeInsets.zero,
          // The nap's length first and large, with an icon; when it was,
          // under it.
          leading: _NapIcon(),
          title: Text(
            formatDuration(nap.duration),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          subtitle: Text('${nap.startClock.shown} – ${nap.endClock.shown}'),
          trailing: IconButton(
            tooltip: 'Edit nap',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editNap(nap),
          ),
          onTap: () => _editNap(nap),
        ),
    ];
  }

  void _editNap(Nap nap) {
    _open(NapFormScreen.editNap(appState: widget.appState, nap: nap));
  }
}

/// The night before [day]: the hours slept, large, in the header; the
/// night as a bar from bedtime to waking up; under its two ends the two
/// times, each a field that saves as soon as a time is picked; and the
/// nights of the week before.
class _NightCard extends StatefulWidget {
  const _NightCard({
    super.key,
    required this.appState,
    required this.log,
    required this.day,
    required this.isToday,
    required this.bedtime,
    required this.wakeUp,
  });

  final AppState appState;
  final SleepLog log;

  /// The day whose night before is shown: the wake-up belongs to it, the
  /// bedtime to the day before.
  final DateTime day;
  final bool isToday;

  /// The bedtime saved for the day before, if any.
  final SleepMoment? bedtime;

  /// The wake-up saved for [day], if any.
  final SleepMoment? wakeUp;

  @override
  State<_NightCard> createState() => _NightCardState();
}

class _NightCardState extends State<_NightCard> {
  // Nothing is shown before it is saved: both fields say "Not set", and
  // their pickers open at the usual times.
  late DateTime? _fellAsleep = _localOf(widget.bedtime);
  late DateTime? _wokeUp = _localOf(widget.wakeUp);
  String? _problem;

  DateTime get _dayBefore => addDays(widget.day, -1);

  static DateTime? _localOf(SleepMoment? moment) =>
      moment == null ? null : localDateTimeOf(moment.at);

  /// The wake-up clock time, or the usual one before it is set: it
  /// tells whether a bedtime is before or after midnight.
  ClockTime get _wakeClock {
    final wokeUp = _wokeUp;
    if (wokeUp != null) {
      return ClockTime(wokeUp.hour, wokeUp.minute);
    }
    return widget.log.latest(MomentKind.wokeUp)?.clock ?? _firstWakeGuess;
  }

  /// The moment of a bedtime at [time] in this night: the evening of
  /// the day before, or after midnight if it is earlier on the clock
  /// than waking up (bed at 00:30, up at 07:30).
  DateTime _bedtimeAt(ClockTime time) =>
      fellAsleepMoment(_dayBefore, time, _wakeClock);

  /// What is wrong with the night if [kind] is set to [moment], or null.
  /// The bedtime is checked against the day before's wake-up too, and
  /// the wake-up against the day's own bedtime.
  String? _check(MomentKind kind, DateTime moment) {
    final log = widget.log;
    if (kind == MomentKind.fellAsleep) {
      final wakeBefore = log.wakeUpOn(formatDate(_dayBefore));
      return checkNightTimes(moment, _localOf(widget.wakeUp)) ??
          checkDayTimes(_localOf(wakeBefore), moment);
    }
    final bedAfter = log.fellAsleepOf(formatDate(widget.day));
    return checkNightTimes(_localOf(widget.bedtime), moment) ??
        checkDayTimes(moment, _localOf(bedAfter));
  }

  /// Saves a time as soon as it is picked: the one way a logged value
  /// is saved on a tab. Checked against the saved times first.
  Future<void> _pick(MomentKind kind, DateTime moment) async {
    final isWake = kind == MomentKind.wokeUp;
    final problem = _check(kind, moment);
    setState(() {
      if (isWake) {
        _wokeUp = moment;
      } else {
        _fellAsleep = moment;
      }
      _problem = problem;
    });
    if (problem != null) {
      return;
    }
    HapticFeedback.selectionClick();
    final saved = isWake ? widget.wakeUp : widget.bedtime;
    final actions = SleepActions(widget.appState);
    await saveOrShowError(context, () async {
      if (saved == null) {
        await actions.recordMoment(
          kind: kind,
          day: isWake ? widget.day : _dayBefore,
          at: moment,
        );
      } else if (localDateTimeOf(saved.at) != moment) {
        await actions.changeMoment(saved, moment);
      }
    });
  }

  /// Saves waking up now, to the minute, in one tap: no time to pick.
  Future<void> _wokeUpNow() async {
    final now = DateTime.now();
    final moment = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    HapticFeedback.selectionClick();
    await saveOrShowError(
      context,
      () => SleepActions(widget.appState)
          .recordMoment(kind: MomentKind.wokeUp, day: widget.day, at: moment),
    );
  }

  /// Deletes the night's saved times, with Undo.
  Future<void> _clearNight() async {
    final saved = [?widget.bedtime, ?widget.wakeUp];
    final actions = SleepActions(widget.appState);
    final messenger = ScaffoldMessenger.of(context);
    final cleared = await saveOrShowError(context, () async {
      for (final moment in saved) {
        await actions.deleteMoment(moment);
      }
    });
    if (!cleared) {
      return;
    }
    showUndoMessage(
      messenger,
      message: 'Cleared this night\'s times.',
      onUndo: () async {
        for (final moment in saved) {
          await actions.restoreMoment(moment);
        }
      },
    );
  }

  /// The header's right side: "Woke up now" this morning until the
  /// wake-up is saved (not in the small hours: the night is not over),
  /// else the hours slept, large, with a quiet Clear after them when
  /// anything is saved.
  Widget? _headerAction(BuildContext context) {
    final bedtime = widget.bedtime;
    final wakeUp = widget.wakeUp;
    if (widget.isToday &&
        wakeUp == null &&
        DateTime.now().hour >= nightEndHour) {
      return ActionButton(
        icon: Icons.alarm,
        label: 'Woke up now',
        onPressed: _wokeUpNow,
      );
    }
    if (bedtime == null && wakeUp == null) {
      return null;
    }
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final slept = widget.log.sleepBefore(formatDate(widget.day));
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Smaller rather than cut off, on a narrow screen or with
        // large text.
        if (slept != null)
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ValueText(
                formatDuration(slept),
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                unitStyle: textTheme.titleSmall?.copyWith(color: muted),
              ),
            ),
          ),
        IconButton(
          tooltip: 'Clear this night',
          color: muted,
          icon: const Icon(Icons.delete_outline),
          onPressed: _clearNight,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bedtime = widget.bedtime;
    final wakeUp = widget.wakeUp;
    final usualBed =
        widget.log.latest(MomentKind.fellAsleep)?.clock ?? _firstBedGuess;
    return SectionCard(
      children: [
        CardHeader(
          icon: Icons.nights_stay_outlined,
          title: widget.isToday ? 'Last night' : 'The night before',
          action: _headerAction(context),
        ),
        // The night as a bar, once both ends are known.
        if (bedtime != null && wakeUp != null) ...[
          const SizedBox(height: Spacing.small),
          TimeSpanBar(
            start: bedtime.clock,
            end: wakeUp.clock,
            trackStartHour: TimeSpanBar.nightStartHour,
            trackHours: TimeSpanBar.nightHours,
            startLabel: bedtime.clock.shown,
            endLabel: wakeUp.clock.shown,
            description:
                'Asleep at ${bedtime.clock.shown}, woke at '
                '${wakeUp.clock.shown}',
          ),
        ],
        const SizedBox(height: Spacing.medium),
        // Under the bar's ends, in the same order: going to bed at the
        // left, waking up at the right.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DateTimeField(
                label: MomentKind.fellAsleep.label,
                icon: Icons.bedtime_outlined,
                value: _fellAsleep,
                suggestion: _bedtimeAt(usualBed),
                momentFor: _bedtimeAt,
                onChanged: (moment) => _pick(MomentKind.fellAsleep, moment),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DateTimeField(
                label: MomentKind.wokeUp.label,
                icon: Icons.alarm,
                value: _wokeUp,
                suggestion: wakeUpMoment(widget.day, _wakeClock),
                momentFor: (time) => wakeUpMoment(widget.day, time),
                onChanged: (moment) => _pick(MomentKind.wokeUp, moment),
              ),
            ),
          ],
        ),
        if (_problem != null) ...[
          const SizedBox(height: 8),
          ProblemText(_problem!),
        ],
        // The week behind it, so one night is seen against the others.
        const SizedBox(height: Spacing.screen),
        NightBars(log: widget.log, day: widget.day),
      ],
    );
  }
}

/// A nap's icon: a lying figure on a soft circle in the accent color.
class _NapIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.15),
        shape: BoxShape.rectangle,
      ),
      child: Icon(Icons.airline_seat_flat, color: colors.primary, size: 22),
    );
  }
}
