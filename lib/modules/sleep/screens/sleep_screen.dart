// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep module's main screen: one day, from waking up to going to
/// bed, and that day's naps.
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

/// Shows one day: when you woke up (left) and went to bed (right), how
/// long you slept the night before, and naps.
///
/// The day starts at midnight, as on every tab, but a night runs on
/// until 05:00 ([nightEndHour]): going to bed at 01:00 still ends the
/// day before, and "Bedtime now" says so.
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
              final wakeUp = log.wakeUpOn(date);
              final bedtime = log.bedtimeOf(date);
              final sleptBefore = log.sleepBefore(date);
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
                  // The night before the day, large: the number that
                  // matters most here.
                  _LastNightCard(
                    slept: sleptBefore,
                    bedtime: log.bedtimeOf(formatDate(addDays(shownDay, -1))),
                    wakeUp: wakeUp,
                    log: log,
                    day: shownDay,
                    isToday: showsToday,
                  ),
                  SectionCard(
                    children: [
                      CardHeader(
                        icon: Icons.schedule,
                        title: showsToday ? 'Today' : 'This day',
                        // One action at a time: the one-tap "now" button
                        // when there is one (the usual case, morning and
                        // night), else clearing, quiet: it is rare, and
                        // can be undone right after.
                        action: _headerAction(log, shownDay, wakeUp, bedtime),
                      ),
                      const SizedBox(height: 8),
                      _DayEntry(
                        // A new key whenever the day or its saved times
                        // change, so the fields start from what is saved.
                        key: ValueKey(
                          '$date ${wakeUp?.id} ${wakeUp?.at} '
                          '${bedtime?.id} ${bedtime?.at}',
                        ),
                        appState: widget.appState,
                        day: shownDay,
                        wakeUp: wakeUp,
                        bedtime: bedtime,
                        wakeGuess:
                            log.latest(MomentKind.wokeUp)?.clock ??
                            _firstWakeGuess,
                        bedGuess:
                            log.latest(MomentKind.wentToBed)?.clock ??
                            _firstBedGuess,
                      ),
                    ],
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

  /// The Today card's one action: "Woke up now" or "Bedtime now"
  /// when it is time for it, else a quiet Clear if anything is saved.
  Widget? _headerAction(
    SleepLog log,
    DateTime day,
    SleepMoment? wakeUp,
    SleepMoment? bedtime,
  ) {
    final now = _nowAction(log, day, wakeUp, bedtime);
    if (now != null) {
      final isWake = now.kind == MomentKind.wokeUp;
      return ActionButton(
        icon: isWake ? Icons.wb_sunny_outlined : Icons.bedtime_outlined,
        label: isWake ? 'Woke up now' : 'Bedtime now',
        onPressed: () => _saveNow(now.kind, now.day),
      );
    }
    if (wakeUp == null && bedtime == null) {
      return null;
    }
    return IconButton(
      tooltip: 'Clear this day',
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      icon: const Icon(Icons.delete_outline),
      onPressed: () => _clearDay([?wakeUp, ?bedtime]),
    );
  }

  /// The one-tap button for right now, if there is one, and the day it
  /// is for. Only on today: other days are logged after the fact.
  ///
  /// - In the small hours (before [nightEndHour]), "Bedtime now"
  ///   for the day before, until its bedtime is saved: you have not
  ///   slept yet, so it ends that day.
  /// - Then "Woke up now", until the wake-up is saved.
  /// - From [_eveningHour] on, "Bedtime now", until the bedtime is.
  ({MomentKind kind, DateTime day})? _nowAction(
    SleepLog log,
    DateTime day,
    SleepMoment? wakeUp,
    SleepMoment? bedtime,
  ) {
    if (day != today()) {
      return null;
    }
    final hour = DateTime.now().hour;
    final dayBefore = addDays(day, -1);
    if (hour < nightEndHour && log.bedtimeOf(formatDate(dayBefore)) == null) {
      return (kind: MomentKind.wentToBed, day: dayBefore);
    }
    if (wakeUp == null) {
      return (kind: MomentKind.wokeUp, day: day);
    }
    if (bedtime == null && hour >= _eveningHour) {
      return (kind: MomentKind.wentToBed, day: day);
    }
    return null;
  }

  /// Saves [kind] as happening now, to the minute, in one tap: no time
  /// to pick, which is the common case in the morning and at night.
  Future<void> _saveNow(MomentKind kind, DateTime day) async {
    final now = DateTime.now();
    final moment = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    HapticFeedback.selectionClick();
    await saveOrShowError(
      context,
      () =>
          SleepActions(widget.appState)
              .recordMoment(kind: kind, day: day, at: moment),
    );
  }

  /// Deletes the day's saved times ([saved]), with Undo.
  Future<void> _clearDay(List<SleepMoment> saved) async {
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
      message: 'Cleared this day\'s times.',
      onUndo: () async {
        for (final moment in saved) {
          await actions.restoreMoment(moment);
        }
      },
    );
  }

  void _editNap(Nap nap) {
    _open(NapFormScreen.editNap(appState: widget.appState, nap: nap));
  }
}

/// The day's two moments, each a date-and-time field, and one Save.
///
/// Woke up starts at what is saved, or the usual wake-up time. Went to
/// bed starts at what is saved, or "Not set", so saving in the morning
/// never records a bedtime that has not happened.
/// From this hour on, the day entry offers "Bedtime now".
const int _eveningHour = 18;

class _DayEntry extends StatefulWidget {
  const _DayEntry({
    super.key,
    required this.appState,
    required this.day,
    required this.wakeUp,
    required this.bedtime,
    required this.wakeGuess,
    required this.bedGuess,
  });

  final AppState appState;
  final DateTime day;
  final SleepMoment? wakeUp;
  final SleepMoment? bedtime;
  final ClockTime wakeGuess;
  final ClockTime bedGuess;

  @override
  State<_DayEntry> createState() => _DayEntryState();
}

class _DayEntryState extends State<_DayEntry> {
  // Nothing is shown before it is saved: both fields say "Not set", and
  // their pickers open at the usual times.
  late DateTime? _wokeUp = widget.wakeUp == null
      ? null
      : localDateTimeOf(widget.wakeUp!.at);
  late DateTime? _wentToBed = widget.bedtime == null
      ? null
      : localDateTimeOf(widget.bedtime!.at);
  String? _problem;

  /// Where the bedtime pickers start: the usual bedtime, after midnight
  /// if it is earlier on the clock than waking up.
  DateTime get _bedSuggestion {
    return bedtimeMoment(widget.day, widget.bedGuess, _wakeClockOrUsual);
  }

  /// The wake-up clock time, for working out the bedtime's date.
  ClockTime? get _wokeClock {
    final wokeUp = _wokeUp;
    return wokeUp == null ? null : ClockTime(wokeUp.hour, wokeUp.minute);
  }

  /// The wake-up clock time, or the usual one before it is set.
  ClockTime get _wakeClockOrUsual => _wokeClock ?? widget.wakeGuess;

  /// Saves a time as soon as it is picked: the one way a logged value
  /// is saved on a tab. Checked against the other time first (only a
  /// saved wake-up counts).
  Future<void> _pick(MomentKind kind, DateTime moment) async {
    final isWake = kind == MomentKind.wokeUp;
    final savedWake = widget.wakeUp == null
        ? null
        : localDateTimeOf(widget.wakeUp!.at);
    final problem = isWake
        ? checkDayTimes(moment, _wentToBed)
        : checkDayTimes(savedWake, moment);
    setState(() {
      if (isWake) {
        _wokeUp = moment;
      } else {
        _wentToBed = moment;
      }
      _problem = problem;
    });
    if (problem != null) {
      return;
    }
    HapticFeedback.selectionClick();
    await saveOrShowError(
      context,
      () => _saveOne(
        SleepActions(widget.appState),
        kind,
        isWake ? widget.wakeUp : widget.bedtime,
        moment,
      ),
    );
  }

  /// Records [value], or changes [saved] to it. Does nothing if there is
  /// no value, or it is the same as what is saved.
  Future<void> _saveOne(
    SleepActions actions,
    MomentKind kind,
    SleepMoment? saved,
    DateTime? value,
  ) async {
    if (value == null) {
      return;
    }
    if (saved == null) {
      await actions.recordMoment(kind: kind, day: widget.day, at: value);
      return;
    }
    if (localDateTimeOf(saved.at) != value) {
      await actions.changeMoment(saved, value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DateTimeField(
                label: MomentKind.wokeUp.label,
                value: _wokeUp,
                suggestion: wakeUpMoment(widget.day, widget.wakeGuess),
                momentFor: (time) => wakeUpMoment(widget.day, time),
                onChanged: (moment) => _pick(MomentKind.wokeUp, moment),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DateTimeField(
                label: MomentKind.wentToBed.label,
                value: _wentToBed,
                suggestion: _bedSuggestion,
                momentFor: (time) =>
                    bedtimeMoment(widget.day, time, _wakeClockOrUsual),
                onChanged: (moment) => _pick(MomentKind.wentToBed, moment),
              ),
            ),
          ],
        ),
        if (_problem != null) ...[
          const SizedBox(height: 8),
          ProblemText(_problem!),
        ],
      ],
    );
  }
}

/// Last night, large: the hours slept with a moon, the night as a bar
/// from bedtime to waking up, and the nightly average under it.
class _LastNightCard extends StatelessWidget {
  const _LastNightCard({
    required this.slept,
    required this.bedtime,
    required this.wakeUp,
    required this.log,
    required this.day,
    required this.isToday,
  });

  final Duration? slept;
  final SleepMoment? bedtime;
  final SleepMoment? wakeUp;
  final SleepLog log;
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurfaceVariant;
    final slept = this.slept;
    final bedtime = this.bedtime;
    final wakeUp = this.wakeUp;
    return SectionCard(
      children: [
        CardHeader(
          icon: Icons.nights_stay_outlined,
          title: isToday ? 'Last night' : 'The night before',
          // The hours slept, large, at the header's right: the number
          // that matters most here, on the card's first line.
          action: slept == null
              ? null
              : ValueText(
                  formatDuration(slept),
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  unitStyle: textTheme.titleSmall?.copyWith(color: muted),
                ),
        ),
        if (slept == null)
          const NoteText('Not logged yet.')
        else ...[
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
                  'Bed at ${bedtime.clock.shown}, woke at '
                  '${wakeUp.clock.shown}',
            ),
          ],
        ],
        // The week behind it, so one night is seen against the others.
        const SizedBox(height: Spacing.screen),
        NightBars(log: log, day: day),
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
