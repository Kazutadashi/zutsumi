// SPDX-License-Identifier: GPL-3.0-or-later

/// Logging a whole meal at once from pasted CSV: new foods are added to
/// the list, and every food gets an entry with the amount eaten.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/clock_time.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/number_input.dart' show formatThousands;
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/ui/when_rows.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../food.dart';
import '../food_actions.dart';
import '../food_serving.dart';
import '../food_diary.dart';
import '../label_csv.dart';
import '../meal_reading.dart';
import '../nutrients.dart';
import 'food_entry_form_screen.dart';

/// Paste a meal written as CSV (see `label_csv.dart`), check what was
/// read, and log it on a day and time. Closes with `true` once logged.
class MealPasteScreen extends StatefulWidget {
  /// Creates the screen for logging on [date] (`YYYY-MM-DD`); [isToday]
  /// decides whether the time starts at now.
  const MealPasteScreen({
    super.key,
    required this.appState,
    required this.date,
    required this.isToday,
  });

  /// The app-wide state.
  final AppState appState;

  /// The day the meal is logged on, unless changed here.
  final String date;

  /// Whether [date] is today.
  final bool isToday;

  @override
  State<MealPasteScreen> createState() => _MealPasteScreenState();
}

class _MealPasteScreenState extends State<MealPasteScreen> {
  final TextEditingController _textField = TextEditingController();

  /// What the box's text reads as, or null if it is not a meal.
  MealReading? _meal;

  /// Whether the meal is being logged: the button then does nothing, so
  /// a second tap cannot log it twice.
  bool _isLogging = false;

  late DateTime _day = parseDate(widget.date)!;

  /// When it was eaten: now for today, else not known, unless the pasted
  /// meal says.
  late ClockTime? _time = startingEntryTime(
    entryTime: null,
    isNew: true,
    isToday: widget.isToday,
  );

  @override
  void dispose() {
    _textField.dispose();
    super.dispose();
  }

  void _read() {
    final text = _textField.text;
    final meal = text.trim().isEmpty ? null : readMealCsv(text);
    setState(() {
      _meal = meal;
      // A time in the paste is taken over; the field can still change it.
      if (meal?.time != null) {
        _time = meal!.time;
      }
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) {
      return;
    }
    if (text == null || text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There is no text to paste.')),
      );
      return;
    }
    _textField.text = text;
    _read();
  }

  Future<void> _copyFormat() async {
    await Clipboard.setData(ClipboardData(text: mealCsvPrompt()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copied: instructions for a meal.')),
      );
    }
  }

  Future<void> _log(MealReading meal) async {
    if (_isLogging) {
      return;
    }
    setState(() => _isLogging = true);
    final messenger = ScaffoldMessenger.of(context);
    var added = 0;
    final saved = await saveOrShowError(context, () async {
      added = await FoodActions(widget.appState).logMeal(
        date: formatDate(_day),
        time: _time?.toString(),
        items: meal.items,
      );
    });
    if (!mounted) {
      return;
    }
    if (!saved) {
      setState(() => _isLogging = false);
      return;
    }
    Navigator.of(context).pop(true);
    final count = meal.items.length;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Logged $count ${count == 1 ? 'food' : 'foods'}'
          '${added == 0 ? '' : ', $added new in your foods'}.',
        ),
      ),
    );
  }

  void _showHelp() {
    showDialog<void>(context: context, builder: (context) => const _HowTo());
  }

  @override
  Widget build(BuildContext context) {
    final meal = _meal;
    final canLog = meal != null && meal.items.isNotEmpty;
    final text = _textField.text.trim();
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: ScreenHeader(
          title: 'Paste a meal',
          hasBack: true,
          action: HeaderSaveButton(
            label: _isLogging
                ? 'Logging…'
                : canLog
                ? 'Log ${meal.items.length} '
                      '${meal.items.length == 1 ? 'food' : 'foods'}'
                : 'Log',
            onPressed: canLog && !_isLogging ? () => _log(meal) : null,
          ),
        ),
        body: ListView(
          padding: belowNavigationBar(
            context,
            const EdgeInsets.only(bottom: Space.x32),
          ),
          children: [
            // The meal's text: pasted from an assistant's answer, with the
            // format to ask for, and how it all works.
            Section(
              label: 'Meal',
              isFirst: true,
              children: [
                ListRow.action(
                  icon: Icons.content_paste,
                  name: 'Paste',
                  onTap: _paste,
                ),
                ListRow.action(
                  icon: Icons.data_object,
                  name: 'Copy the format',
                  onTap: _copyFormat,
                ),
                ListRow(
                  icon: Icons.info_outline,
                  name: 'How this works',
                  opens: true,
                  onTap: _showHelp,
                ),
                TextEntryRow(
                  name: 'CSV',
                  controller: _textField,
                  hint: 'The assistant\'s answer',
                  maxLines: 10,
                  onChanged: (_) => _read(),
                ),
                ListRow.action(
                  icon: Icons.clear,
                  name: 'Clear',
                  onTap: () {
                    _textField.clear();
                    _read();
                  },
                ),
              ],
            ),
            if (text.isNotEmpty && meal == null)
              const ProblemRow('Not a meal in the copied format'),
            if (meal != null) ...[
              _FoundSection(appState: widget.appState, meal: meal),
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
            ],
          ],
        ),
      ),
    );
  }
}

/// What was read: each food with the amount eaten and its energy,
/// marked new when it will be added to the foods, the total in the
/// section's heading, and anything that could not be read, with the
/// reason.
class _FoundSection extends StatelessWidget {
  const _FoundSection({required this.appState, required this.meal});

  final AppState appState;
  final MealReading meal;

  @override
  Widget build(BuildContext context) {
    final diary = FoodDiary.of(appState);
    // The energy that will be logged: a food already in the list is
    // logged with its own values, not the pasted ones.
    double energyOf(MealItem item) {
      final known = diary.foodNamed(item.name);
      return known == null
          ? item.eaten.energyKcal
          : known.nutrientsFor(item.amountAs(known)).energyKcal;
    }

    var total = 0.0;
    for (final item in meal.items) {
      total += energyOf(item);
    }
    return Section(
      label: meal.items.isEmpty ? 'Nothing to log' : 'Foods',
      figure: meal.items.length > 1 ? 'Total ${formatEnergy(total)}' : null,
      children: [
        for (final item in meal.items)
          ListRow(
            name: item.name,
            // A food already in the list keeps its own values.
            detail:
                '${_describeAmount(item, diary.foodNamed(item.name))}   '
                '${diary.foodNamed(item.name) == null ? 'new' : 'in your foods'}',
            trailing: Figure(
              number: formatThousands(energyOf(item).round()),
              unit: 'kcal',
            ),
          ),
        for (final problem in meal.problems)
          ProblemRow('Not logged: $problem'),
      ],
    );
  }
}

/// How pasting a meal works, step by step.
class _HowTo extends StatelessWidget {
  const _HowTo();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pasting a meal'),
      scrollable: true,
      content: const Text(
        'Zutsumi never goes online, so it cannot read photos itself. An AI '
        'assistant can, and the photos go only where you send them.\n\n'
        '1. Take a photo of each food\'s nutrition label.\n'
        '2. Tap "Copy the format".\n'
        '3. Send the assistant the photos, the copied text, and how much '
        'you ate of each, such as "39 g ham, 76 g cheese".\n'
        '4. Copy its answer and tap "Paste".\n'
        '5. Check the foods and the time, then tap "Log".\n\n'
        'New foods are added to your foods, so next time you can pick '
        'them from the list. Foods you already have keep their values.\n\n'
        'The format is CSV, one line per food, with the same columns as '
        'your food list.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// How much of [item] will be logged, both ways when it has pieces:
/// "3 pills (0.7 g)", as logged with [known] if the food is already in
/// the list.
String _describeAmount(MealItem item, Food? known) {
  final serving = known?.serving ?? item.serving;
  return describeAmount(
    item.amountAs(known),
    item.measuredIn,
    pieces: serving == null ? null : item.unitCount,
    pieceName: serving?.unit,
    serving: serving,
  );
}
