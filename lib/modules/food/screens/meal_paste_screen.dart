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
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/time_fields.dart';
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
      appBar: AppBar(
        title: const Text('Paste a meal'),
        actions: [
          IconButton(
            tooltip: 'How this works',
            icon: const Icon(Icons.info_outline),
            onPressed: _showHelp,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste),
                  label: const Text('Paste'),
                ),
              ),
              const SizedBox(width: Spacing.small),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _copyFormat,
                  icon: const Icon(Icons.data_object),
                  label: const Text('Copy the format'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.medium),
          TextField(
            controller: _textField,
            minLines: 5,
            maxLines: 10,
            onChanged: (_) => _read(),
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontFamily: 'monospace'),
            decoration: InputDecoration(
              labelText: 'Meal as CSV',
              alignLabelWithHint: true,
              hintText:
                  'Tap "Copy the format", send it to an AI assistant with '
                  'photos of the labels and how much you ate, then paste '
                  'its answer here.',
              hintMaxLines: 4,
              suffixIcon: text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _textField.clear();
                        _read();
                      },
                    ),
            ),
          ),
          if (text.isNotEmpty && meal == null) ...[
            const SizedBox(height: Spacing.small),
            const ProblemText(
              'This is not a meal in the copied format. Ask the assistant '
              'for the format again, or check the answer is complete.',
            ),
          ],
          if (meal != null) ...[
            _FoundCard(appState: widget.appState, meal: meal),
            SectionCard(
              children: [
                const CardHeader(icon: Icons.event, title: 'When'),
                DayAndTimeFields(
                  day: _day,
                  time: _time,
                  onDayChanged: (day) => setState(() => _day = day),
                  onTimeChanged: (time) => setState(() => _time = time),
                ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: canLog && !_isLogging ? () => _log(meal) : null,
            child: Text(
              _isLogging
                  ? 'Logging…'
                  : canLog
                  ? 'Log ${meal.items.length} '
                        '${meal.items.length == 1 ? 'food' : 'foods'}'
                  : 'Log the meal',
            ),
          ),
        ),
      ),
    );
  }
}

/// What was read: each food with the amount eaten and its energy, marked
/// "New" when it will be added to the foods, and below them anything that
/// could not be read, with the reason.
class _FoundCard extends StatelessWidget {
  const _FoundCard({required this.appState, required this.meal});

  final AppState appState;
  final MealReading meal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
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
    return SectionCard(
      children: [
        CardHeader(
          icon: Icons.restaurant,
          title: meal.items.isEmpty ? 'Nothing to log' : 'Foods',
        ),
        for (final item in meal.items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.name),
            subtitle: Text(
              '${_describeAmount(item, diary.foodNamed(item.name))}    '
              '${diary.foodNamed(item.name) == null ? 'New in your foods' : 'Already in your foods'}',
              style: TextStyle(color: muted),
            ),
            trailing: Text(
              formatEnergy(energyOf(item)),
              style: theme.textTheme.titleSmall,
            ),
          ),
        if (meal.items.length > 1) ...[
          const Divider(height: Spacing.small),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Spacing.small),
            child: Row(
              children: [
                Expanded(
                  child: Text('Total', style: theme.textTheme.titleSmall),
                ),
                Text(formatEnergy(total), style: theme.textTheme.titleSmall),
              ],
            ),
          ),
        ],
        for (final problem in meal.problems)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.tight),
            child: ProblemText('Not logged: $problem'),
          ),
        if (meal.items.any((item) => diary.foodNamed(item.name) != null))
          const Padding(
            padding: EdgeInsets.only(top: Spacing.small),
            child: NoteText('Foods already in your list keep their values.'),
          ),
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
