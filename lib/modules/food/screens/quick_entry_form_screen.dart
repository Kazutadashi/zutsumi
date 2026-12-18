// SPDX-License-Identifier: GPL-3.0-or-later

/// Logging a quick entry (a name and calories typed in directly), or
/// changing one.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/clock_time.dart';
import '../../../core/dates.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/ui/when_rows.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../food.dart';
import '../food_actions.dart';
import '../food_entry.dart';
import '../nutrients.dart';
import 'food_entry_form_screen.dart';
import 'nutrition_fields.dart';

/// The nutrients a quick entry asks for. Energy is required.
/// The form for a quick entry. Closes with `true` when something was
/// saved or deleted.
class QuickEntryFormScreen extends StatefulWidget {
  /// Creates the form for a new quick entry on [date].
  const QuickEntryFormScreen.add({
    super.key,
    required this.appState,
    required String this.date,
    required this.isToday,
  }) : entry = null;

  /// Creates the form for changing [entry].
  const QuickEntryFormScreen.edit({
    super.key,
    required this.appState,
    required FoodEntry this.entry,
  }) : date = null,
       isToday = false;

  /// The app-wide state.
  final AppState appState;

  /// The day to log on (`YYYY-MM-DD`), when adding.
  final String? date;

  /// Whether [date] is today, so the time starts at now.
  final bool isToday;

  /// The entry to change, when editing.
  final FoodEntry? entry;

  @override
  State<QuickEntryFormScreen> createState() => _QuickEntryFormScreenState();
}

class _QuickEntryFormScreenState extends State<QuickEntryFormScreen> {
  late final TextEditingController _nameField = TextEditingController(
    text: widget.entry?.name ?? '',
  );
  late final Map<String, TextEditingController> _nutrientFields = {
    for (final key in allNutrientFieldKeys)
      key: TextEditingController(
        text: widget.entry?.nutrients.values[key] == null
            ? ''
            : formatAmount(widget.entry!.nutrients.values[key]!),
      ),
  };
  String? _nameProblem;
  String? _energyProblem;
  final Map<String, String?> _nutrientProblems = {};

  /// When it was eaten (see [startingEntryTime]).
  /// The day it counts for: the entry's own, or the day being shown.
  /// It can be changed, to move a meal logged on the wrong day.
  late DateTime _day = parseDate(
    widget.entry?.date ?? widget.date ?? formatDate(today()),
  )!;

  late ClockTime? _time = startingEntryTime(
    entryTime: widget.entry?.time,
    isNew: widget.entry == null,
    isToday: widget.isToday,
  );

  /// Whether the less common nutrients are shown: when any is filled in.
  late bool _isShowingMore = moreNutrientKeys.any(
    (key) => _nutrientFields[key]!.text.isNotEmpty,
  );

  @override
  void dispose() {
    _nameField.dispose();
    for (final field in _nutrientFields.values) {
      field.dispose();
    }
    super.dispose();
  }

  /// Reads the typed nutrients. Empty fields are left out: they are not
  /// known, which is different from zero. Returns null (and shows why)
  /// if energy is missing, or something typed is not a number.
  Nutrients? _readNutrients() {
    final values = <String, double>{};
    _nutrientProblems.clear();
    for (final key in allNutrientFieldKeys) {
      final text = _nutrientFields[key]!.text.trim();
      if (text.isEmpty) {
        continue;
      }
      final value = parseAmount(text);
      if (value == null) {
        _nutrientProblems[key] = 'Not a number';
      } else {
        values[key] = value;
      }
    }
    if (!values.containsKey(energyKey) &&
        _nutrientProblems[energyKey] == null) {
      _energyProblem = 'Please enter the energy.';
    }
    setState(() {});
    if (_energyProblem != null || _nutrientProblems.isNotEmpty) {
      return null;
    }
    return Nutrients(values);
  }

  Future<void> _save() async {
    final nameProblem = checkFoodName(_nameField.text);
    setState(() {
      _nameProblem = nameProblem;
      _energyProblem = null;
    });
    final nutrients = _readNutrients();
    if (nameProblem != null || nutrients == null) {
      return;
    }

    final actions = FoodActions(widget.appState);
    final entry = widget.entry;
    final saved = await saveOrShowError(context, () {
      if (entry == null) {
        return actions.recordQuickEntry(
          date: formatDate(_day),
          time: _time?.toString(),
          name: _nameField.text,
          nutrients: nutrients,
        );
      }
      return actions.changeQuickEntry(
        entry,
        name: _nameField.text,
        nutrients: nutrients,
        date: formatDate(_day),
        time: _time?.toString(),
      );
    });
    if (saved && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _delete() async {
    final entry = widget.entry!;
    final actions = FoodActions(widget.appState);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await saveOrShowError(
      context,
      () => actions.deleteEntry(entry.id),
    );
    if (!deleted || !mounted) {
      return;
    }
    Navigator.of(context).pop(true);
    showUndoMessage(
      messenger,
      message: 'Deleted ${entry.name}.',
      onUndo: () => actions.restoreEntry(entry.id),
    );
  }

  /// Everything the user can change here, for the discard guard.
  String _snapshot() => [
    _nameField.text,
    _day,
    _time,
    for (final field in _nutrientFields.values) field.text,
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        body: LandscapePage(
          headerHeight: ScreenHeader.heightFor(hasDay: false),
          header: ScreenHeader(
            title: 'Quick food',
            hasBack: true,
            action: HeaderSaveButton(onPressed: _save),
          ),
          // The same rows as "New food", so both read the same.
          body: ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              Section(
                label: 'Food',
                isFirst: true,
                children: [
                  TextEntryRow(
                    name: 'Name',
                    controller: _nameField,
                    hint: 'Restaurant lunch',
                    autofocus: widget.entry == null,
                    problem: _nameProblem,
                  ),
                ],
              ),
              Section(
                label: 'When',
                children: [
                  DayRow(
                    day: _day,
                    onChanged: (day) => setState(() => _day = day),
                  ),
                  TimeRow(
                    name: 'Eaten at',
                    time: _time,
                    onChanged: (time) => setState(() => _time = time),
                  ),
                ],
              ),
              Section(
                label: 'Nutrition',
                children: nutritionRows(
                  fields: _nutrientFields,
                  problems: {energyKey: _energyProblem, ..._nutrientProblems},
                  isShowingMore: _isShowingMore,
                  onShowMoreChanged: (show) =>
                      setState(() => _isShowingMore = show),
                ),
              ),
              if (widget.entry != null)
                Section(
                  label: 'This entry',
                  children: [
                    ListRow(
                      icon: Icons.delete_outline,
                      name: 'Delete this entry',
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
