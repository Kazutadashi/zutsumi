// SPDX-License-Identifier: GPL-3.0-or-later

/// Adding, changing or deleting a nap.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/choice_tabs.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../nap.dart';
import '../sleep_actions.dart';
import '../sleep_times.dart';
import '../time_span_bar.dart';

/// The form for one nap: its start and end times.
class NapFormScreen extends StatefulWidget {
  /// Creates the form for a new nap on [day].
  const NapFormScreen.addNap({
    super.key,
    required this.appState,
    required DateTime this.day,
  }) : nap = null;

  /// Creates the form for changing the nap [nap].
  const NapFormScreen.editNap({
    super.key,
    required this.appState,
    required Nap this.nap,
  }) : day = null;

  /// The app-wide state.
  final AppState appState;

  /// The day of the new nap, when adding.
  final DateTime? day;

  /// The nap being changed, when editing.
  final Nap? nap;

  @override
  State<NapFormScreen> createState() => _NapFormScreenState();
}

/// The nap lengths offered as one-tap choices, in minutes: two rows of
/// three.
const List<int> _napLengths = [15, 20, 30, 45, 60, 90];

/// The track a nap is drawn on: the waking day, 06:00 to midnight.
const int _dayTrackStartHour = 6;

/// How many hours that track spans.
const int _dayTrackHours = 18;

class _NapFormScreenState extends State<NapFormScreen> {
  /// The nap's day: the day shown when adding, the nap's own when
  /// changing it. It can be changed, to move a nap logged on the wrong
  /// day.
  late DateTime _day = widget.day ?? parseDate(widget.nap!.date)!;

  late ClockTime _start = widget.nap?.startClock ?? _napStartGuess();
  late ClockTime _end = widget.nap?.endClock ?? _napEndGuess();

  /// A new nap starts an hour ago and ends now: often about right.
  static ClockTime _napStartGuess() {
    final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
    return ClockTime(hourAgo.hour, hourAgo.minute);
  }

  static ClockTime _napEndGuess() {
    final now = DateTime.now();
    return ClockTime(now.hour, now.minute);
  }

  /// Sets the start [minutes] before the end, which stays: a nap is
  /// mostly logged just after waking, when only its length is unknown.
  void _setLength(int minutes) {
    final end = DateTime(2000, 1, 1, _end.hour, _end.minute);
    final start = end.subtract(Duration(minutes: minutes));
    setState(() => _start = ClockTime(start.hour, start.minute));
  }

  SleepPeriod _period() {
    return napPeriod(_day, _start, _end);
  }

  Future<void> _save() async {
    final period = _period();
    if (checkSleepPeriod(period) != null) {
      return;
    }
    final actions = SleepActions(widget.appState);
    final nap = widget.nap;
    final saved = await saveOrShowError(context, () {
      if (nap == null) {
        return actions.recordNap(day: _day, period: period);
      }
      return actions.changeNap(
        nap.id,
        period,
        date: formatDate(_day) == nap.date ? null : _day,
      );
    });
    if (saved && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete() async {
    final nap = widget.nap!;
    final actions = SleepActions(widget.appState);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await saveOrShowError(
      context,
      () => actions.deleteNap(nap.id),
    );
    if (!deleted || !mounted) {
      return;
    }
    Navigator.of(context).pop();
    showUndoMessage(
      messenger,
      message: 'Nap deleted.',
      onUndo: () => actions.restoreNap(nap.id),
    );
  }

  /// Everything the user can change here, for the discard guard.
  String _snapshot() => '$_day $_start $_end';

  /// Opens the clock at [time], under [label]; returns the time picked,
  /// or null if none was.
  Future<ClockTime?> _pickTime(String label, ClockTime time) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: time.hour, minute: time.minute),
      helpText: label,
    );
    return picked == null ? null : ClockTime(picked.hour, picked.minute);
  }

  /// Opens the calendar at the nap's day; no day after today.
  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: today(),
      helpText: 'Day',
    );
    if (picked != null) {
      setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final period = _period();
    final problem = checkSleepPeriod(period);
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        body: LandscapePage(
          headerHeight: ScreenHeader.heightFor(hasDay: false),
          // The back arrow goes through the discard guard, like the
          // system's back.
          header: ScreenHeader(
            title: widget.nap == null ? 'New nap' : 'Edit nap',
            hasBack: true,
            action: _SaveButton(onPressed: problem == null ? _save : null),
          ),
          body: ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              // When: the day, then the start and the end, each a value
              // to press, like the night's times on Sleep.
              Section(
                label: 'When',
                isFirst: true,
                children: [
                  ListRow(
                    icon: Icons.event,
                    name: 'Day',
                    onTap: _pickDay,
                    trailing: EntryValue(
                      text: formatShortDate(_day),
                      onTap: _pickDay,
                      semanticLabel: 'Day, ${formatShortDate(_day)}',
                    ),
                  ),
                  _timeRow('Start', Icons.bedtime_outlined, _start, (time) {
                    setState(() => _start = time);
                  }),
                  _timeRow('End', Icons.wb_sunny_outlined, _end, (time) {
                    setState(() => _end = time);
                  }),
                ],
              ),
              // How long: the length large, the nap on the day's clock,
              // and the usual lengths as one-tap words.
              Section(
                label: 'Length',
                children: [
                  if (problem == null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Figure.parts(
                              parts: durationParts(period.duration),
                              isHero: true,
                            ),
                          ),
                          const SizedBox(height: Space.x8),
                          TimeSpanBar(
                            start: _start,
                            end: _end,
                            trackStartHour: _dayTrackStartHour,
                            trackHours: _dayTrackHours,
                            startLabel: _start.shown,
                            endLabel: _end.shown,
                            description:
                                'Nap from ${_start.shown} to ${_end.shown}',
                          ),
                        ],
                      ),
                    )
                  else
                    ProblemRow(problem),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.x8),
                    child: ChoiceTabs<int?>(
                      choices: [
                        // All in minutes ("90 min", not "1 h 30 min"):
                        // short, and easy to compare at a glance.
                        for (final minutes in _napLengths)
                          (minutes, '$minutes min'),
                      ],
                      selected: problem == null
                          ? period.duration.inMinutes
                          : null,
                      onChanged: (minutes) => _setLength(minutes!),
                    ),
                  ),
                ],
              ),
              if (widget.nap != null)
                Section(
                  label: 'This nap',
                  children: [
                    ListRow(
                      icon: Icons.delete_outline,
                      name: 'Delete this nap',
                      isDestructive: true,
                      onTap: _delete,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// One end of the nap: its [name] and [icon], and the [time] at the
  /// right; pressed, the clock, and the picked time goes to [onPicked].
  Widget _timeRow(
    String name,
    IconData icon,
    ClockTime time,
    ValueChanged<ClockTime> onPicked,
  ) {
    Future<void> pick() async {
      final picked = await _pickTime(name, time);
      if (picked != null) {
        onPicked(picked);
      }
    }

    return ListRow(
      icon: icon,
      name: name,
      onTap: pick,
      trailing: EntryValue(
        text: time.shown,
        onTap: pick,
        semanticLabel: '$name, ${time.shown}',
      ),
    );
  }
}

/// Save, at the right of the header: the accent's word, like the
/// action rows; quiet when there is nothing valid to save.
class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final type = TypeScale.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: palette.accent,
        disabledForegroundColor: palette.text3,
        textStyle: type.body.copyWith(fontWeight: FontWeight.w600),
        shape: const RoundedRectangleBorder(),
      ),
      child: const Text('Save'),
    );
  }
}
