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
              final wentToBed = log.wentToBedOf(dayBefore);
              final fellAsleep = log.fellAsleepOf(dayBefore);
              final wakeUp = log.wakeUpOn(date);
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
/// night as a bar from falling asleep to waking up; the night's three
/// times, in order (went to bed, fell asleep, woke up), each a field that
/// saves as soon as a time is picked; and the nights of the week before.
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

/// The night's fields, top to bottom, in the order they happen, each
/// with its own large mark (see [_MomentMark]).
const List<(MomentKind, IconData)> _nightFields = [
  (MomentKind.wentToBed, Icons.bed),
  (MomentKind.fellAsleep, Icons.bedtime),
  (MomentKind.wokeUp, Icons.wb_sunny),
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

  /// The header's right side: "Woke up now" this morning until the
  /// wake-up is saved (not in the small hours: the night is not over),
  /// else the hours slept, large, with a quiet Clear after them when
  /// anything is saved.
  Widget? _headerAction(BuildContext context) {
    if (widget.isToday &&
        widget.saved[MomentKind.wokeUp] == null &&
        DateTime.now().hour >= nightEndHour) {
      return ActionButton(
        icon: Icons.alarm,
        label: 'Woke up now',
        onPressed: _wokeUpNow,
      );
    }
    if (widget.saved.isEmpty) {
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
    final fellAsleep = widget.saved[MomentKind.fellAsleep];
    final wakeUp = widget.saved[MomentKind.wokeUp];
    return SectionCard(
      children: [
        CardHeader(
          icon: Icons.nights_stay_outlined,
          title: widget.isToday ? 'Last night' : 'The night before',
          action: _headerAction(context),
        ),
        // The sleep as a bar, once both its ends are known; until then
        // the empty bar holds its place, so filling in a time never
        // pushes the page down.
        const SizedBox(height: Spacing.small),
        if (fellAsleep != null && wakeUp != null)
          TimeSpanBar(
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
        else
          const TimeSpanBar.empty(
            trackStartHour: TimeSpanBar.nightStartHour,
            trackHours: TimeSpanBar.nightHours,
            description: 'Not logged yet',
          ),
        // Each with a large mark of its own at the left, so the three
        // are told apart at a glance, not by reading their labels.
        for (final (kind, icon) in _nightFields) ...[
          const SizedBox(height: Spacing.medium),
          Row(
            children: [
              _MomentMark(kind: kind, icon: icon),
              const SizedBox(width: Spacing.medium),
              Expanded(
                child: DateTimeField(
                  label: kind.label,
                  value: _values[kind],
                  suggestion: _suggestion(kind),
                  momentFor: (time) => _momentAt(kind, time),
                  onChanged: (moment) => _pick(kind, moment),
                ),
              ),
            ],
          ),
        ],
        // The week behind it, so one night is seen against the others.
        const SizedBox(height: Spacing.screen),
        NightBars(log: widget.log, day: widget.day),
      ],
    );
  }
}

/// A night's moment as a large square mark, each kind in its own shape
/// and shade of the accent, darkening into the night and lightening at
/// the end: going to bed a bed on a light wash, falling asleep a moon on
/// the solid accent, waking up a sun in an accent outline.
class _MomentMark extends StatelessWidget {
  const _MomentMark({required this.kind, required this.icon});

  final MomentKind kind;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground, border) = switch (kind) {
      MomentKind.wentToBed => (
        colors.primary.withValues(alpha: 0.18),
        colors.primary,
        null,
      ),
      MomentKind.fellAsleep => (colors.primary, colors.onPrimary, null),
      MomentKind.wokeUp => (
        Colors.transparent,
        colors.primary,
        Border.all(color: colors.primary, width: 2),
      ),
    };
    return ExcludeSemantics(
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: background, border: border),
        alignment: Alignment.center,
        child: Icon(icon, size: 30, color: foreground),
      ),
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
