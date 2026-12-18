// SPDX-License-Identifier: GPL-3.0-or-later

/// The sleep module's main screen: the night before the day, from going
/// to bed to waking up, then the nights before it, then the day's naps.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/section_card.dart' show ProblemText;
import '../../../core/widgets/time_fields.dart';
import '../nap.dart';
import '../sleep_actions.dart';
import '../sleep_log.dart';
import '../sleep_moment.dart';
import '../sleep_times.dart';
import '../time_span_bar.dart';
import 'nap_form_screen.dart';
import 'night_bars.dart';

/// The wake-up time suggested until the first wake-up is logged.
const ClockTime _firstWakeGuess = ClockTime(7, 0);

/// The bedtime suggested until the first bedtime is logged.
const ClockTime _firstBedGuess = ClockTime(23, 0);

/// The Sleep tab, top to bottom: last night (the hours slept, large,
/// over the night drawn on a clock; then its three times, each a row
/// whose time is pressed to set it), the nights of the week before it
/// as a chart, and the day's naps.
///
/// The three times are usually filled in the morning, from a watch or
/// from memory. Going to bed and falling asleep belong to the day before
/// (a day runs from waking up to the night), waking up to the day shown.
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
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: true),
        header: ScreenHeader(
          title: 'Sleep',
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
              final wentToBed = log.wentToBedOf(dayBefore);
              final fellAsleep = log.fellAsleepOf(dayBefore);
              final wakeUp = log.wakeUpOn(date);
              final average = log.averageSleepBefore(shownDay);
              return ListView(
                // Pull to refresh works even when the content is short.
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  if (log.invalidCount > 0)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: ProblemText(
                        '${log.invalidCount} entries in the data could not '
                        'be read and are not shown.',
                      ),
                    ),
                  _NightCard(
                    // A new card whenever the day or its saved times
                    // change, so the rows start from what is saved.
                    key: ValueKey(
                      '$date ${wentToBed?.id} ${wentToBed?.at} '
                      '${fellAsleep?.id} ${fellAsleep?.at} '
                      '${wakeUp?.id} ${wakeUp?.at}',
                    ),
                    appState: widget.appState,
                    log: log,
                    day: shownDay,
                    isToday: showsToday,
                    saved: {
                      MomentKind.wentToBed: ?wentToBed,
                      MomentKind.fellAsleep: ?fellAsleep,
                      MomentKind.wokeUp: ?wakeUp,
                    },
                  ),
                  // The week behind last night, so it is seen against
                  // the others.
                  Section(
                    label: 'Hours slept',
                    figure: average == null
                        ? null
                        : 'avg ${(average.inMinutes / 60).toStringAsFixed(1)} h',
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: NightBars(log: log, day: shownDay),
                      ),
                    ],
                  ),
                  // The day's naps; adding one is always the last row.
                  Section(
                    label: 'Naps',
                    children: [
                      for (final nap in log.napsOn(date))
                        ListRow(
                          icon: Icons.airline_seat_flat_outlined,
                          name:
                              '${nap.startClock.shown} – ${nap.endClock.shown}',
                          trailing: Figure.parts(
                            parts: durationParts(nap.duration),
                          ),
                          onTap: () => _editNap(nap),
                        ),
                      ListRow.action(
                        name: 'Add nap',
                        onTap: () => _open(
                          NapFormScreen.addNap(
                            appState: widget.appState,
                            day: shownDay,
                          ),
                        ),
                      ),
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

  void _editNap(Nap nap) {
    _open(NapFormScreen.editNap(appState: widget.appState, nap: nap));
  }
}

/// A duration as a figure's parts: hours and minutes, `6` h `32` min;
/// minutes alone under an hour.
List<(String, String)> durationParts(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  return [
    if (hours > 0) ('$hours', 'h'),
    (hours > 0 ? minutes.toString().padLeft(2, '0') : '$minutes', 'min'),
  ];
}

/// The night before [day]: the hours slept, large, in the header; the
/// night as a bar from falling asleep to waking up; the night's three
/// times, in order (went to bed, fell asleep, woke up), each a field that
/// saves as soon as a time is picked. The week's nights are a card of
/// their own, above it.
///
/// All three are usually filled in the morning. Going to bed and falling
/// asleep belong to the day before (a day runs from waking up to the
/// night), waking up to [day].
class _NightCard extends StatefulWidget {
  const _NightCard({
    super.key,
    required this.appState,
    required this.log,
    required this.day,
    required this.isToday,
    required this.saved,
  });

  final AppState appState;
  final SleepLog log;

  /// The day whose night before is shown.
  final DateTime day;
  final bool isToday;

  /// The night's saved moments, by kind; a kind not saved is missing.
  final Map<MomentKind, SleepMoment> saved;

  @override
  State<_NightCard> createState() => _NightCardState();
}

/// The night's times, top to bottom, in the order they happen, each
/// with its own icon.
const List<(MomentKind, IconData)> _nightFields = [
  (MomentKind.wentToBed, Icons.bed_outlined),
  (MomentKind.fellAsleep, Icons.bedtime_outlined),
  (MomentKind.wokeUp, Icons.wb_sunny_outlined),
];

class _NightCardState extends State<_NightCard> {
  // Nothing is shown before it is saved: the fields say "Not set", and
  // their pickers open at the usual times.
  late final Map<MomentKind, DateTime> _values = {
    for (final entry in widget.saved.entries)
      entry.key: localDateTimeOf(entry.value.at),
  };
  DateTime get _dayBefore => addDays(widget.day, -1);

  static DateTime? _localOf(SleepMoment? moment) =>
      moment == null ? null : localDateTimeOf(moment.at);

  /// The wake-up clock time, or the usual one before it is set: it
  /// tells whether going to bed or falling asleep is before or after
  /// midnight.
  ClockTime get _wakeClock {
    final wokeUp = _values[MomentKind.wokeUp];
    if (wokeUp != null) {
      return ClockTime(wokeUp.hour, wokeUp.minute);
    }
    return widget.log.latest(MomentKind.wokeUp)?.clock ?? _firstWakeGuess;
  }

  /// The moment of [kind] at [time] in this night. Waking up is on
  /// [day]; going to bed and falling asleep are in the evening of the
  /// day before, or after midnight if earlier on the clock than waking
  /// up (asleep at 00:30, up at 07:30).
  DateTime _momentAt(MomentKind kind, ClockTime time) {
    if (kind == MomentKind.wokeUp) {
      return wakeUpMoment(widget.day, time);
    }
    return fellAsleepMoment(_dayBefore, time, _wakeClock);
  }

  /// Where [kind]'s picker opens when nothing is saved: the last time
  /// logged of that kind, or a usual one.
  DateTime _suggestion(MomentKind kind) {
    final usual = widget.log.latest(kind)?.clock;
    return switch (kind) {
      MomentKind.wokeUp => _momentAt(kind, _wakeClock),
      MomentKind.wentToBed => _momentAt(kind, usual ?? _firstBedGuess),
      MomentKind.fellAsleep => _momentAt(
        kind,
        usual ??
            widget.log.latest(MomentKind.wentToBed)?.clock ??
            _firstBedGuess,
      ),
    };
  }

  /// What is wrong with the night if [kind] is set to [moment], or null:
  /// the three must come in order (falling asleep may be the moment of
  /// going to bed), within a day. Going to bed is checked against the
  /// day before's wake-up too, and the wake-up against the day's own
  /// night.
  String? _check(MomentKind kind, DateTime moment) {
    final values = {..._values, kind: moment};
    final wentToBed = values[MomentKind.wentToBed];
    final fellAsleep = values[MomentKind.fellAsleep];
    final wokeUp = values[MomentKind.wokeUp];
    final log = widget.log;
    final wakeBefore = _localOf(log.wakeUpOn(formatDate(_dayBefore)));
    final date = formatDate(widget.day);
    final nightAfter =
        _localOf(log.wentToBedOf(date)) ?? _localOf(log.fellAsleepOf(date));
    return checkInBedTimes(wentToBed, fellAsleep) ??
        checkNightTimes(fellAsleep ?? wentToBed, wokeUp) ??
        checkDayTimes(wakeBefore, wentToBed ?? fellAsleep) ??
        checkDayTimes(wokeUp, nightAfter);
  }

  /// Saves a time as soon as it is picked: the one way a logged value
  /// is saved on a tab. Checked against the night's other times first.
  ///
  /// A time that does not fit is not taken: the field keeps what it
  /// had, and a message at the foot of the screen says why (not a line
  /// in the card, which would push the page down).
  Future<void> _pick(MomentKind kind, DateTime moment) async {
    final problem = _check(kind, moment);
    if (problem != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _values[kind] = moment);
    HapticFeedback.selectionClick();
    final saved = widget.saved[kind];
    final actions = SleepActions(widget.appState);
    await saveOrShowError(context, () async {
      if (saved == null) {
        await actions.recordMoment(
          kind: kind,
          day: kind == MomentKind.wokeUp ? widget.day : _dayBefore,
          at: moment,
        );
      } else if (localDateTimeOf(saved.at) != moment) {
        await actions.changeMoment(saved, moment);
      }
    });
  }

  /// Deletes the night's saved times, with Undo.
  Future<void> _clearNight() async {
    final saved = widget.saved.values.toList();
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

  @override
  Widget build(BuildContext context) {
    final fellAsleep = widget.saved[MomentKind.fellAsleep];
    final wakeUp = widget.saved[MomentKind.wokeUp];
    final palette = Palette.of(context);
    final slept = widget.log.sleepBefore(formatDate(widget.day));
    return Section(
      label: widget.isToday ? 'Last night' : 'The night before',
      isFirst: true,
      children: [
        // The night's figure and its bar. The empty bar holds its place
        // until both ends are known, so setting a time never moves the
        // page.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Figure.parts(
                          parts: slept == null ? null : durationParts(slept),
                          isHero: true,
                        ),
                      ),
                    ),
                  ),
                  // Clearing the night, once anything is saved: quiet,
                  // in a place kept for it either way.
                  SizedBox(
                    width: 48,
                    child: widget.saved.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear this night',
                            color: palette.text3,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: _clearNight,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: fellAsleep != null && wakeUp != null
                    ? TimeSpanBar(
                        start: fellAsleep.clock,
                        end: wakeUp.clock,
                        trackStartHour: TimeSpanBar.nightStartHour,
                        trackHours: TimeSpanBar.nightHours,
                        startLabel: fellAsleep.clock.shown,
                        endLabel: wakeUp.clock.shown,
                        description:
                            'Asleep at ${fellAsleep.clock.shown}, woke at '
                            '${wakeUp.clock.shown}',
                      )
                    : const TimeSpanBar.empty(
                        trackStartHour: TimeSpanBar.nightStartHour,
                        trackHours: TimeSpanBar.nightHours,
                        description: 'Not logged yet',
                        emptyLabel: 'Not logged yet',
                      ),
              ),
            ],
          ),
        ),
        // The three times, one row each, in the order they happen,
        // told apart by their icons: a bed, a moon, a sun.
        for (final (kind, icon) in _nightFields) _momentRow(kind, icon),
      ],
    );
  }

  /// One time of the night: its name, its date under it (the one it
  /// will have, quiet, until it is set), and the time at the right.
  /// Pressed, the time picker; pressed and held, the date picker, for
  /// a night that crossed into another day than usual.
  Widget _momentRow(MomentKind kind, IconData icon) {
    final value = _values[kind];
    final start = value ?? _suggestion(kind);
    Future<void> pickTime() async {
      final picked = await pickMomentTime(
        context,
        label: kind.label,
        start: start,
        momentFor: (time) => _momentAt(kind, time),
      );
      if (picked != null) {
        await _pick(kind, picked);
      }
    }

    Future<void> pickDate() async {
      final picked = await pickMomentDate(
        context,
        label: kind.label,
        start: start,
      );
      if (picked != null) {
        await _pick(kind, picked);
      }
    }

    return ListRow(
      icon: icon,
      name: kind.label,
      detail: formatShortDate(start),
      onTap: pickTime,
      onLongPress: pickDate,
      trailing: EntryValue(
        text: value == null ? '--:--' : showTimeOfDay(value),
        isEmpty: value == null,
        onTap: pickTime,
        semanticLabel:
            '${kind.label}, '
            '${value == null ? 'not set' : showTimeOfDay(value)}',
      ),
    );
  }
}
