// SPDX-License-Identifier: GPL-3.0-or-later

/// Logging an amount of a food, or changing such an entry.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/clock_time.dart';
import '../../../core/dates.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/ui/choice_tabs.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/ui/when_rows.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../../body/body_log.dart';
import '../daily_references.dart';
import '../food.dart';
import '../food_actions.dart';
import '../food_diary.dart';
import '../food_entry.dart';
import '../nutrients.dart';
import 'food_form_screen.dart';
import 'nutrient_summary.dart';

/// The form for an entry made from a food: the amount.
///
/// Closes with `true` when something was saved or deleted.
class FoodEntryFormScreen extends StatefulWidget {
  /// Creates the form for logging [food] on [date].
  const FoodEntryFormScreen.add({
    super.key,
    required this.appState,
    required Food this.food,
    required String this.date,
    required this.isToday,
  }) : entry = null;

  /// Creates the form for changing [entry].
  const FoodEntryFormScreen.edit({
    super.key,
    required this.appState,
    required FoodEntry this.entry,
  }) : food = null,
       date = null,
       isToday = false;

  /// The app-wide state.
  final AppState appState;

  /// The food to log, when adding.
  final Food? food;

  /// The day to log on (`YYYY-MM-DD`), when adding.
  final String? date;

  /// Whether [date] is today, so the time starts at now.
  final bool isToday;

  /// The entry to change, when editing.
  final FoodEntry? entry;

  @override
  State<FoodEntryFormScreen> createState() => _FoodEntryFormScreenState();
}

class _FoodEntryFormScreenState extends State<FoodEntryFormScreen> {
  /// Whether the amount is typed in pieces ("9 chips") rather than grams.
  /// Pieces are the default when the food has a serving size.
  late bool _inPieces =
      _pieceName != null &&
      (widget.entry == null || widget.entry!.unitCount != null);

  late final TextEditingController _amountField = TextEditingController(
    text: _startingAmountText(),
  );
  String? _amountProblem;

  /// Whether every nutrient is shown, not only the main three.
  bool _showsAllNutrients = false;

  /// When it was eaten: now for a new entry today, "Not set" for another
  /// day (the time is not known), or the entry's own time.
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

  @override
  void initState() {
    super.initState();
    // The guessed amount is selected, so typing replaces it.
    _amountField.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _amountField.text.length,
    );
  }

  @override
  void dispose() {
    _amountField.dispose();
    super.dispose();
  }

  String get _name => widget.food?.name ?? widget.entry!.name;

  /// `g` or `ml`.
  String get _unit => widget.food?.measuredIn ?? widget.entry!.measuredIn ?? '';

  /// The name of one piece, such as `chips`, if the amount can be typed
  /// in pieces: an entry's own, if it was typed in pieces; otherwise the
  /// food's serving size, so an entry saved in grams can be changed to
  /// pieces too.
  String? get _pieceName {
    final entry = widget.entry;
    if (entry != null && entry.amountPerUnit != null) {
      return entry.unitName;
    }
    return _food?.serving?.unit;
  }

  /// The grams (or ml) in one piece, if known: as for [_pieceName].
  double? get _amountPerPiece =>
      widget.entry?.amountPerUnit ?? _food?.serving?.amountPerUnit;

  String _startingAmountText() {
    if (widget.entry == null) {
      return _guessedAmountText();
    }
    final entry = widget.entry!;
    final pieces = entry.unitCount;
    if (_inPieces && pieces != null) {
      return formatAmount(pieces);
    }
    final amount = entry.amount;
    return amount == null ? '' : formatAmount(amount);
  }

  /// A first guess for a new entry, in the unit the form starts in: the
  /// amount logged last time, or else one serving.
  String _guessedAmountText() {
    final food = widget.food!;
    final last = FoodDiary.of(widget.appState).lastEntryOf(food.id);
    final grams = last?.amount ?? food.serving?.amount;
    if (grams == null) {
      return '';
    }
    final perPiece = _amountPerPiece;
    if (_inPieces && perPiece != null) {
      return formatAmount(last?.unitCount ?? grams / perPiece);
    }
    return formatAmount(grams);
  }

  /// The typed amount turned into grams (or ml), or null if nothing
  /// sensible is typed.
  double? _typedGrams() {
    final typed = parseAmount(_amountField.text);
    if (typed == null) {
      return null;
    }
    final perPiece = _amountPerPiece;
    return _inPieces && perPiece != null ? typed * perPiece : typed;
  }

  /// Switches between pieces and grams, converting what is typed.
  void _switchUnit(bool toPieces) {
    final perPiece = _amountPerPiece;
    final typed = parseAmount(_amountField.text);
    setState(() {
      if (typed != null && perPiece != null && toPieces != _inPieces) {
        final converted = toPieces ? typed / perPiece : typed * perPiece;
        _amountField.text = formatAmount(converted);
      }
      _inPieces = toPieces;
    });
  }

  /// The nutrients for [amount] grams, for the live preview.
  /// The food's ingredients, if its label gave them.
  String? get _ingredients {
    final food =
        widget.food ??
        FoodDiary.of(widget.appState).foods[widget.entry?.foodId];
    final text = food?.ingredients?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  /// A whole day's normal amounts, for the day of this entry.
  Map<String, double> get _references =>
      dailyReferencesOn(BodyLog.of(widget.appState), formatDate(_day));

  Nutrients _nutrientsFor(double amount) {
    final food = widget.food;
    if (food != null) {
      return food.nutrientsFor(amount);
    }
    // Editing: scale the entry's own copy, as FoodActions will.
    final entry = widget.entry!;
    final oldAmount = entry.amount ?? 0;
    return oldAmount == 0
        ? entry.nutrients
        : entry.nutrients.scaledBy(amount / oldAmount);
  }

  /// The other unit, worked out from what is typed: `= 28 g` or
  /// `≈ 12.9 chips`.
  String? _conversionNote(double grams) {
    final perPiece = _amountPerPiece;
    final pieceName = _pieceName;
    if (perPiece == null || pieceName == null || grams == 0) {
      return null;
    }
    if (_inPieces) {
      return '= ${formatAmount(grams)} $_unit';
    }
    return '≈ ${formatAmount(grams / perPiece)} $pieceName';
  }

  Future<void> _save() async {
    final grams = _typedGrams();
    if (grams == null || grams == 0) {
      setState(() => _amountProblem = 'Please enter an amount above 0.');
      return;
    }
    final pieces = _inPieces ? parseAmount(_amountField.text) : null;
    final actions = FoodActions(widget.appState);
    final food = widget.food;
    final entry = widget.entry;
    final saved = await saveOrShowError(context, () {
      if (food != null) {
        return actions.recordFoodEntry(
          date: formatDate(_day),
          time: _time?.toString(),
          food: food,
          amount: grams,
          unitCount: pieces,
          unitName: pieces == null ? null : _pieceName,
        );
      }
      return actions.changeFoodEntryAmount(
        entry!,
        newAmount: grams,
        unitCount: pieces,
        unitName: pieces == null ? null : _pieceName,
        date: formatDate(_day),
        time: _time?.toString(),
      );
    });
    if (saved && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  /// The food this form is about: the one being logged, or, for a meal
  /// already logged, the food it was made from (null for a quick entry,
  /// or a food that is gone).
  Food? get _food {
    final food = widget.food;
    if (food != null) {
      return food;
    }
    final foodId = widget.entry?.foodId;
    return foodId == null ? null : FoodDiary.of(widget.appState).foods[foodId];
  }

  /// Opens the food itself to change it. For a meal already logged, if
  /// the food's name or values changed, asks whether this meal should
  /// take them too (it keeps its own copy otherwise).
  Future<void> _editFood() async {
    final before = _food!;
    await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (context) =>
            FoodFormScreen.edit(appState: widget.appState, food: before),
      ),
    );
    final entry = widget.entry;
    final after = FoodDiary.of(widget.appState).foods[before.id];
    if (entry == null || after == null || !mounted) {
      return;
    }
    final changed =
        after.name != before.name ||
        after.nutrientsPer100.toJson().toString() !=
            before.nutrientsPer100.toJson().toString();
    if (!changed) {
      return;
    }
    final useNew = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update this meal too?'),
        content: Text(
          'You changed ${after.name}. This meal still has the values it '
          'was logged with. Use the new values for this meal? Other '
          'meals keep theirs.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep old'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Use new values'),
          ),
        ],
      ),
    );
    if (useNew != true || !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final updated = await saveOrShowError(
      context,
      () => FoodActions(widget.appState).refreshEntryFromFood(entry, after),
    );
    if (updated && mounted) {
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('This meal now has the new values.')),
      );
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
  String _snapshot() => [_amountField.text, _inPieces, _day, _time].join('\n');

  @override
  Widget build(BuildContext context) {
    final grams = _typedGrams() ?? 0;
    final pieceName = _pieceName;
    final conversion = _conversionNote(grams);
    final serving = widget.food?.serving;
    final nutrients = _nutrientsFor(grams);
    final others = otherNutrientKeys(nutrients);
    final ingredients = _ingredients;
    final type = TypeScale.of(context);
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        body: LandscapePage(
          headerHeight: ScreenHeader.heightFor(hasDay: false),
          // This form changes this entry only: its amount, day and time.
          // The food itself is changed from its own row below.
          header: ScreenHeader(
            title: _name,
            hasBack: true,
            action: HeaderSaveButton(onPressed: _save),
          ),
          body: ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              // How much: in pieces or in grams, then the amount, with
              // what it comes to in the other unit and the serving size
              // under its name.
              Section(
                label: 'Amount',
                isFirst: true,
                children: [
                  if (pieceName != null)
                    ChoiceRow<bool>(
                      name: 'In',
                      choices: [(true, pieceName), (false, _unit)],
                      selected: _inPieces,
                      onChanged: _switchUnit,
                    ),
                  ListRow(
                    name: 'Amount',
                    detail: [
                      ?conversion,
                      if (serving != null)
                        'serving ${serving.describe(_unit)}',
                    ].join('   '),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        NumberEntry(
                          controller: _amountField,
                          autofocus: widget.entry == null,
                          width: 88,
                          hasProblem: _amountProblem != null,
                          semanticLabel: 'Amount',
                          textInputAction: TextInputAction.done,
                          // Redraw so the help line and the nutrients
                          // follow the amount.
                          onChanged: (_) =>
                              setState(() => _amountProblem = null),
                          onSubmitted: (_) => _save(),
                        ),
                        const SizedBox(width: Space.x4),
                        Text(
                          _inPieces ? pieceName ?? _unit : _unit,
                          style: type.small,
                        ),
                      ],
                    ),
                  ),
                  if (_amountProblem != null) ProblemRow(_amountProblem!),
                ],
              ),
              // When it was eaten: the day it counts for (changed to
              // move the meal) and the time.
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
              // What this amount comes to, against a whole day's normal
              // amounts, as the day's total is shown on Food.
              Section(
                label: 'Nutrients',
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Figure(
                        number: formatThousands(nutrients.energyKcal.round()),
                        unit: 'kcal',
                        isHero: true,
                      ),
                    ),
                  ),
                  NutrientTable(
                    keys: const ['proteins_g', 'carbohydrates_g', 'fat_g'],
                    nutrients: nutrients,
                    references: _references,
                  ),
                  if (others.isNotEmpty) ...[
                    ListRow.action(
                      icon: _showsAllNutrients
                          ? Icons.expand_less
                          : Icons.expand_more,
                      name: _showsAllNutrients
                          ? 'Fewer nutrients'
                          : 'All nutrients · ${others.length} more',
                      onTap: () => setState(
                        () => _showsAllNutrients = !_showsAllNutrients,
                      ),
                    ),
                    if (_showsAllNutrients)
                      NutrientTable(
                        keys: others,
                        nutrients: nutrients.withSaltAndSodium(),
                        references: _references,
                      ),
                  ],
                ],
              ),
              if (ingredients != null)
                Section(
                  label: 'Ingredients',
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: SelectableText(ingredients, style: type.body),
                    ),
                  ],
                ),
              // The food itself (its name and label values) is a
              // separate thing, shared by every entry of it: changed on
              // its own screen, so it is never mistaken for this entry.
              if (_food != null || widget.entry != null)
                Section(
                  label: 'More',
                  children: [
                    if (_food != null)
                      ListRow(
                        icon: Icons.edit_outlined,
                        name: 'Edit food details',
                        opens: true,
                        onTap: _editFood,
                      ),
                    if (widget.entry != null)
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

/// The time a food entry form starts with: the entry's own time when
/// changing one, now for a new entry today, and "Not set" (null) for a
/// new entry on another day, whose time is not known.
ClockTime? startingEntryTime({
  required String? entryTime,
  required bool isNew,
  required bool isToday,
}) {
  if (!isNew) {
    return entryTime == null || !isValidTimeOfDay(entryTime)
        ? null
        : ClockTime(
            int.parse(entryTime.substring(0, 2)),
            int.parse(entryTime.substring(3, 5)),
          );
  }
  if (!isToday) {
    return null;
  }
  final now = DateTime.now();
  return ClockTime(now.hour, now.minute);
}
