// SPDX-License-Identifier: GPL-3.0-or-later

/// Adding a habit, or renaming or deleting one.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/theme.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/color_circles.dart';
import '../../../core/widgets/color_wheel.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../habit.dart';
import '../habit_actions.dart';
import '../habit_frequency.dart';
import '../habit_log.dart';
import '../habit_marks.dart';

/// The form for a habit: its name, how often, and its color, with a
/// preview of how it will look in the grid.
class HabitFormScreen extends StatefulWidget {
  /// Creates the form for a new habit, or for changing [habit].
  const HabitFormScreen({super.key, required this.appState, this.habit});

  /// The app-wide state.
  final AppState appState;

  /// The habit being changed, or null for a new one.
  final Habit? habit;

  @override
  State<HabitFormScreen> createState() => _HabitFormScreenState();
}

class _HabitFormScreenState extends State<HabitFormScreen> {
  late final TextEditingController _nameField = TextEditingController(
    text: widget.habit?.name ?? '',
  );
  String? _nameProblem;

  late final TextEditingController _descriptionField = TextEditingController(
    text: widget.habit?.description ?? '',
  );

  /// The picked color, or null for the accent color.
  late Color? _color = widget.habit?.color;

  /// How often, when one of the presets is chosen; null when "Other" is.
  late HabitFrequency? _preset = _startingPreset;

  /// "Other": how many times, and in how many days.
  late final TextEditingController _timesField = TextEditingController(
    text: '${widget.habit?.frequency.times ?? 1}',
  );
  late final TextEditingController _daysField = TextEditingController(
    text: '${widget.habit?.frequency.perDays ?? 1}',
  );
  String? _frequencyProblem;

  /// The habit's frequency if it is a preset (every day for a new one),
  /// else null, which opens "Other".
  HabitFrequency? get _startingPreset {
    final frequency = widget.habit?.frequency ?? HabitFrequency.everyDay;
    return HabitFrequency.presets.contains(frequency) ? frequency : null;
  }

  /// The frequency chosen: a preset, or what is typed under "Other";
  /// null if what is typed is not a frequency.
  HabitFrequency? get _frequency {
    final preset = _preset;
    if (preset != null) {
      return preset;
    }
    final times = int.tryParse(_timesField.text.trim());
    final days = int.tryParse(_daysField.text.trim());
    if (times == null || days == null) {
      return null;
    }
    if (times < 1 || days < 1 || times > days || days > 365) {
      return null;
    }
    return HabitFrequency(times, days);
  }

  @override
  void dispose() {
    _nameField.dispose();
    _descriptionField.dispose();
    _timesField.dispose();
    _daysField.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = checkHabitName(_nameField.text);
    final frequency = _frequency;
    setState(() {
      _nameProblem = problem;
      _frequencyProblem = frequency == null
          ? 'Enter how many times (at least 1) in how many days (up to '
                '365, and at least as many as the times).'
          : null;
    });
    if (problem != null || frequency == null) {
      return;
    }
    final actions = HabitActions(widget.appState);
    final habit = widget.habit;
    final saved = await saveOrShowError(context, () {
      if (habit == null) {
        return actions.createHabit(
          _nameField.text,
          color: _color,
          frequency: frequency,
          description: _descriptionField.text,
        );
      }
      return actions.changeHabit(
        habit,
        _nameField.text,
        _color,
        newFrequency: frequency,
        newDescription: _descriptionField.text,
      );
    });
    if (saved && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete() async {
    final habit = widget.habit!;
    final actions = HabitActions(widget.appState);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await saveOrShowError(
      context,
      () => actions.deleteHabit(habit.id),
    );
    if (!deleted || !mounted) {
      return;
    }
    Navigator.of(context).pop();
    showUndoMessage(
      messenger,
      message: 'Deleted ${habit.name}. Its past days are kept.',
      onUndo: () => actions.restoreHabit(habit.id),
    );
  }

  /// "Default" (the accent color) first, then the same colors as the
  /// accent colors in Settings, then any color from a wheel.
  List<Widget> _colorCircles(BuildContext context) {
    final picked = _color?.toARGB32();
    return [
      ColorCircle(
        choice: AccentChoice('Default', Theme.of(context).colorScheme.primary),
        purpose: 'habit color, the same as the accent color',
        icon: Icons.auto_awesome,
        isSelected: picked == null,
        onTap: () => setState(() => _color = null),
      ),
      // Each color as it will show on the cards, not the raw color.
      for (final choice in accentChoices)
        ColorCircle(
          choice: AccentChoice(
            choice.name,
            habitColorAsShown(choice.color, Theme.of(context)),
          ),
          purpose: 'habit color',
          isSelected: picked == choice.color.toARGB32(),
          onTap: () => setState(() => _color = choice.color),
        ),
      // Any other color, from a wheel.
      CustomColorCircle(
        color: _color == null || isPresetColor(_color!) ? null : _color,
        purpose: 'habit color',
        onPicked: (color) => setState(() => _color = color),
        asShown: (color) => habitColorAsShown(color, Theme.of(context)),
      ),
    ];
  }

  /// Everything the user can change here, for the discard guard.
  String _snapshot() => [
    _nameField.text,
    _descriptionField.text,
    _color?.toARGB32(),
    _preset?.toJson(),
    _timesField.text,
    _daysField.text,
  ].join('\n');

  /// Chooses [preset], or "Other" when null.
  void _choose(HabitFrequency? preset) {
    setState(() {
      // From "Every day", "Other" starts at a frequency that is not one
      // already offered above it.
      if (preset == null && _frequency == HabitFrequency.everyDay) {
        _timesField.text = '2';
        _daysField.text = '10';
      }
      _preset = preset;
      _frequencyProblem = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final habit = widget.habit;
    final hasName = _nameField.text.trim().isNotEmpty;
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        body: LandscapePage(
          headerHeight: ScreenHeader.heightFor(hasDay: false),
          header: ScreenHeader(
            title: habit?.name ?? 'New habit',
            hasBack: true,
            action: HeaderSaveButton(onPressed: hasName ? _save : null),
          ),
          body: ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              Section(
                label: 'Habit',
                isFirst: true,
                children: [
                  TextEntryRow(
                    name: 'Name',
                    controller: _nameField,
                    hint: 'Read 10 pages',
                    autofocus: habit == null,
                    problem: _nameProblem,
                    // The preview and Save follow the name as it is typed.
                    onChanged: (_) => setState(() {}),
                  ),
                  // What a short name means, for when the name alone is
                  // not enough.
                  TextEntryRow(
                    name: 'Means',
                    controller: _descriptionField,
                    hint: 'Read at least 10 pages of a book',
                    maxLines: 3,
                  ),
                ],
              ),
              // Not every habit is for every day: a waiting day between
              // turns is never counted as missed.
              Section(
                label: 'How often',
                children: [
                  for (final preset in HabitFrequency.presets)
                    _FrequencyRow(
                      name: preset.describe(),
                      isChosen: _preset == preset,
                      onTap: () => _choose(preset),
                    ),
                  _FrequencyRow(
                    name: 'Other',
                    isChosen: _preset == null,
                    onTap: () => _choose(null),
                  ),
                  if (_preset == null) ...[
                    // Reads down as "2 times, every 10 days".
                    NumberEntryRow(
                      name: 'Times',
                      controller: _timesField,
                      unit: 'times',
                      allowsDecimals: false,
                      onChanged: (_) => setState(() {}),
                    ),
                    NumberEntryRow(
                      name: 'Every',
                      controller: _daysField,
                      unit: 'days',
                      allowsDecimals: false,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                  if (_frequencyProblem != null) ProblemRow(_frequencyProblem!),
                ],
              ),
              Section(
                label: 'Color',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.x16,
                      Space.x12,
                      Space.x16,
                      Space.x12,
                    ),
                    child: ColorCircleGrid(circles: _colorCircles(context)),
                  ),
                ],
              ),
              // The habit as its row will look on the Habits tab.
              Section(
                label: 'Preview',
                children: [
                  _HabitPreview(
                    name: _nameField.text.trim(),
                    color: _color,
                    frequency: _frequency,
                  ),
                ],
              ),
              if (habit != null)
                Section(
                  label: 'This habit',
                  children: [
                    ListRow(
                      icon: Icons.delete_outline,
                      name: 'Delete habit',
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
}

/// One choice of how often: its words, and a check mark in the accent
/// when it is the one chosen.
class _FrequencyRow extends StatelessWidget {
  const _FrequencyRow({
    required this.name,
    required this.isChosen,
    required this.onTap,
  });

  final String name;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isChosen,
      inMutuallyExclusiveGroup: true,
      child: ListRow(
        name: name,
        onTap: onTap,
        trailing: isChosen
            ? Icon(Icons.check, color: Palette.of(context).accent)
            : null,
      ),
    );
  }
}

/// The habit as it will look in the grid: its name in its color, how
/// often under it, and four days to tap through ✓, ✗ and nothing, as in
/// the grid. Only a preview: nothing here is saved.
class _HabitPreview extends StatefulWidget {
  const _HabitPreview({
    required this.name,
    required this.color,
    required this.frequency,
  });

  /// The name typed so far; empty shows the example name.
  final String name;

  /// The picked color, or null for the accent.
  final Color? color;

  /// How often, or null while "Other" holds no valid frequency.
  final HabitFrequency? frequency;

  @override
  State<_HabitPreview> createState() => _HabitPreviewState();
}

class _HabitPreviewState extends State<_HabitPreview> {
  /// The marks shown, today first: today waiting, then three days done.
  final List<DayMark> _marks = [
    DayMark.none,
    DayMark.done,
    DayMark.done,
    DayMark.done,
  ];

  /// Moves day [index] on, as a tap in the grid does: nothing → ✓ → ✗ →
  /// nothing, and a covered day (a dot) straight to ✓.
  void _cycle(int index) {
    HapticFeedback.selectionClick();
    final isCovered = _marks[index] != DayMark.done && _isCovered(index);
    setState(() {
      _marks[index] = switch (_marks[index]) {
        _ when isCovered => DayMark.done,
        DayMark.none => DayMark.done,
        DayMark.done => DayMark.notDone,
        DayMark.notDone => DayMark.none,
      };
    });
  }

  /// Whether day [index] (0 is today) is covered by the frequency
  /// chosen, as in the grid (see [HabitFrequency.coversDay]). The
  /// oldest day shown counts as the first one marked; days after today
  /// are not done yet.
  bool _isCovered(int index) {
    final frequency = widget.frequency;
    if (frequency == null) {
      return false;
    }
    return frequency.coversDay((offset) {
      // A day later is one place to the left, nearer today.
      final shown = index - offset;
      return shown >= 0 &&
          shown < _marks.length &&
          _marks[shown] == DayMark.done;
    }, firstOffset: index - (_marks.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // A habit that is never saved, only to get its colors.
    final habit = Habit(
      id: '',
      name: widget.name.isEmpty ? 'Read 10 pages' : widget.name,
      valueType: 'yes_no',
      color: widget.color,
      isArchived: false,
      isDeleted: false,
    );
    final frequency = widget.frequency;
    return Padding(
      padding: const EdgeInsets.only(left: Space.x16, right: Space.x4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  habit.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: habit.textColor(theme),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (frequency != null)
                  Text(
                    frequency.describe(),
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
              ],
            ),
          ),
          for (var index = 0; index < _marks.length; index++)
            _PreviewDay(
              mark: _marks[index],
              isToday: index == 0,
              isCovered: _marks[index] != DayMark.done && _isCovered(index),
              color: habit.displayColor(theme),
              onTap: () => _cycle(index),
            ),
        ],
      ),
    );
  }
}

/// One day in the preview: its mark drawn as the grid draws it, in a
/// 48 × 48 tap area.
class _PreviewDay extends StatelessWidget {
  const _PreviewDay({
    required this.mark,
    required this.isToday,
    required this.isCovered,
    required this.color,
    required this.onTap,
  });

  final DayMark mark;
  final bool isToday;

  /// Whether the habit's frequency covers this day (not done, but the
  /// chain held around it), so it shows as fine.
  final bool isCovered;

  /// The habit's color.
  final Color color;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final Widget icon;
    final String meaning;
    switch (mark) {
      case _ when isCovered:
        icon = CoveredMark(size: 18, color: color);
        meaning = 'covered';
      case DayMark.done:
        icon = DoneMark(size: 14, color: color);
        meaning = 'done';
      case DayMark.notDone:
        icon = Icon(
          Icons.close,
          size: 18,
          color: muted.withValues(alpha: 0.45),
        );
        meaning = 'not done';
      case DayMark.none:
        icon = isToday
            ? Icon(
                Icons.check_box_outline_blank,
                size: 15,
                color: color.withValues(alpha: 0.7),
              )
            : Icon(
                Icons.square,
                size: 5,
                color: Theme.of(context).colorScheme.outlineVariant,
              );
        meaning = 'not recorded';
    }
    return Semantics(
      button: true,
      label: 'Preview, ${isToday ? 'today' : 'a past day'}: $meaning',
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: SizedBox.square(
          dimension: 48,
          // The new mark grows in, as in the grid.
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: Center(key: ValueKey('$mark $isCovered'), child: icon),
          ),
        ),
      ),
    );
  }
}
