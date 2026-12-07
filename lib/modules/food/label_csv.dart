// SPDX-License-Identifier: GPL-3.0-or-later

/// Reading nutrition labels, and whole meals, pasted as CSV: one row per
/// food, with the same columns as the food list, `tables/foods.csv`.
///
/// A food is a flat record, so CSV fits it, and what an assistant writes
/// is then exactly what goes into the food list. One column is added:
/// `per`, so the numbers can be copied as the label prints them (often
/// per serving) and Zutsumi does the arithmetic, not the assistant:
///
/// ```csv
/// name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,fat_g,proteins_g,ingredients
/// Potato chips,g,serving,chips,9,28,150,9,2,"Potatoes, sunflower oil, salt."
/// ```
///
/// A nutrient column named as in the food list (`fat_g_per_100`) is per
/// 100 whatever `per` says, so rows copied straight from a `foods.csv`
/// (yours, or the shared list in `foods/`) work too. A meal adds
/// `amount` (how much was eaten, in g or ml), or `unit_count` (how many
/// of the food's `serving_unit`, such as 3 pills), and optionally `time`.
/// See `docs/food-labels.md`.
library;

import '../../core/clock_time.dart';
import '../../core/number_input.dart';
import '../../core/tables/csv.dart';
import '../../core/tables/object_table.dart';
import 'food_serving.dart';
import 'food_table.dart';
import 'label_reading.dart';
import 'meal_reading.dart';
import 'nutrients.dart';

/// The ending of a nutrient column whose values are per 100 g or ml.
const String _per100 = '_per_100';

/// The columns before the nutrients, in the order the format asks for.
const List<String> _leadingColumns = [
  'name',
  'measured_in',
  'per',
  'serving_unit',
  'serving_count',
  'serving_amount',
];

/// The columns a food row may have besides its nutrients: read here, or
/// the food list's own bookkeeping, skipped quietly. Any other column is
/// listed as not used.
final Set<String> _knownColumns = {
  ..._leadingColumns,
  'ingredients',
  'amount',
  'unit_count',
  'time',
  foodTableSpec.idColumn,
  ...rowInfoColumns,
};

/// Reads [text] as one food in CSV: a header, then a row. Returns null
/// if it is not CSV in this shape, so the caller can read it as label
/// text instead. With several rows, the first is read.
LabelReading? readLabelCsv(String text) {
  final rows = _readRows(text);
  return rows == null || rows.isEmpty ? null : _labelFrom(rows.first);
}

/// Reads [text] as a meal in CSV: a header, then one row per food eaten,
/// each with its `amount` or `unit_count`. Returns null if it is not CSV
/// in this shape.
/// The meal's time is the first `time` given.
MealReading? readMealCsv(String text) {
  final rows = _readRows(text);
  if (rows == null || rows.isEmpty) {
    return null;
  }
  final time = [for (final row in rows) _clockTime(row['time'] ?? '')]
      .nonNulls
      .firstOrNull;
  return mealFrom([
    for (final row in rows)
      (
        label: _labelFrom(row),
        amount: _number(row['amount']),
        unitCount: _number(row['unit_count']),
      ),
  ], time: time);
}

/// The rows of [text], each by column name, or null if the text is not
/// a CSV of foods: a line must name a `name` column and at least one
/// nutrient, and is the header. What an assistant writes around the
/// CSV (a sentence, a ```csv block) is skipped: lines before the header,
/// and lines of a single cell.
List<Map<String, String>>? _readRows(String text) {
  // The header is found line by line, so a quote in a sentence above it
  // cannot run on into the CSV.
  final lines = text.split('\n');
  final headerAt = lines.indexWhere((line) {
    final cells = [
      for (final cell in parseCsv(line).firstOrNull ?? const <String>[])
        cell.trim().toLowerCase(),
    ];
    return cells.contains('name') && cells.any(_isNutrientColumn);
  });
  if (headerAt < 0) {
    return null;
  }
  final records = parseCsv(lines.skip(headerAt).join('\n'));
  final header = [for (final name in records.first) name.trim().toLowerCase()];
  return [
    for (final record in records.skip(1))
      if (record.length > 1 && record.any((cell) => cell.trim().isNotEmpty))
        {
          for (var index = 0; index < header.length; index++)
            header[index]: index < record.length ? record[index].trim() : '',
        },
  ];
}

/// Whether [column] holds a nutrient Zutsumi lists, with or without the
/// per-100 ending, or energy in kJ. Others (a misspelled `protien_g`)
/// are shown as not used, never saved as a nutrient of their own.
bool _isNutrientColumn(String column) {
  final key = column.endsWith(_per100)
      ? column.substring(0, column.length - _per100.length)
      : column;
  return key == 'energy_kj' || _listedNutrients.contains(key);
}

/// The nutrients Zutsumi lists, by field name.
final Set<String> _listedNutrients = {
  for (final kind in allNutrientKinds) kind.key,
};

/// The label in [row]. Empty cells are not known: nothing is guessed.
LabelReading _labelFrom(Map<String, String> row) {
  final plain = <String, double>{};
  final per100 = <String, double>{};
  final unused = <String>[];
  for (final MapEntry(key: column, :value) in row.entries) {
    if (_isNutrientColumn(column)) {
      final number = _number(value);
      if (number == null) {
        continue;
      }
      if (column.endsWith(_per100)) {
        per100[column.substring(0, column.length - _per100.length)] = number;
      } else {
        plain[column] = number;
      }
    } else if (!_knownColumns.contains(column) && value.isNotEmpty) {
      unused.add(column);
    }
  }
  // Values per 100 (as in a foods.csv) win; plain ones beside them are
  // listed as not used rather than mixed in.
  final isPer100 = per100.isNotEmpty || (row['per'] ?? '').contains('100');
  if (per100.isNotEmpty) {
    unused.addAll(plain.keys);
  }
  final name = row['name'] ?? '';
  final ingredients = row['ingredients'] ?? '';
  return LabelReading(
    name: name.isEmpty ? null : name,
    serving: FoodServing.fromJson({
      'unit': row['serving_unit'],
      'count': _number(row['serving_count']),
      'amount': _number(row['serving_amount']),
    }),
    measuredIn: row['measured_in'] == 'ml' ? 'ml' : 'g',
    isPer100: isPer100,
    nutrients: _withWorkedOut(per100.isNotEmpty ? per100 : plain),
    ingredients: ingredients.isEmpty ? null : ingredients,
    unusedNames: unused,
  );
}

/// [values] with energy in kcal worked out from kJ, and salt from
/// sodium, when the label gives only those, as on many labels.
Map<String, double> _withWorkedOut(Map<String, double> values) {
  final nutrients = {...values}..remove('energy_kj');
  final kilojoules = values['energy_kj'];
  if (!nutrients.containsKey(energyKey) && kilojoules != null) {
    // 1 kcal is 4.184 kJ.
    nutrients[energyKey] = roundToTenth(kilojoules / 4.184);
  }
  // Labels in the US give sodium, not salt. Salt is 2.5 times sodium.
  final sodium = nutrients['sodium_mg'];
  if (!nutrients.containsKey('salt_g') && sodium != null) {
    nutrients['salt_g'] = roundToTenth(sodium * 2.5 / 1000);
  }
  return nutrients;
}

/// The number in a cell, or null if it is empty, not a number, or
/// negative. A decimal comma ("1,5", in a quoted cell) is read too.
double? _number(String? cell) {
  final number = double.tryParse((cell ?? '').trim().replaceAll(',', '.'));
  return number == null || number < 0 || !number.isFinite ? null : number;
}

/// The clock time in a cell, `HH:MM` or `H:MM`, or null.
ClockTime? _clockTime(String cell) =>
    ClockTime.tryParse(cell.length == 4 ? '0$cell' : cell);

/// The text that "Copy the format" puts on the clipboard: instructions
/// an AI assistant can follow to turn a nutrition label into CSV this
/// reader understands. The nutrient names come from [allNutrientKinds],
/// so they never fall behind the app.
String labelCsvPrompt() =>
    '''
Turn this nutrition label into CSV. Reply with only the CSV: a header line, then one line for the food. For example:

${_exampleHeader()}
${_exampleRow()}

${_rules()}''';

/// The text that "Copy the format" puts on the clipboard for a meal: the
/// same rules as [labelCsvPrompt], one line per food, plus the amount
/// eaten and the time.
String mealCsvPrompt() =>
    '''
I will send photos of nutrition labels and how much I ate of each food. Turn them into CSV. Reply with only the CSV: a header line, then one line per food I ate, in the order I list them. For example:

${_exampleHeader()},amount,unit_count,time
${_exampleRow()},,5,12:30

- "unit_count": how many of the food's serving_unit I ate, if I say it that way ("3 pills", "5 chips", "1 bottle"), as a plain number. Then leave "amount" empty: Zutsumi works out the grams from the serving size, so give the serving size.
- "amount": how much I ate, in its measured_in units (grams, or milliliters for drinks), as a plain number, if I say it that way ("46 g"). Then leave "unit_count" empty.
- "time": when I ate, as HH:MM in 24 hours, only if I tell you; otherwise leave the cell empty.
${_rules()}''';

/// The example's header line.
String _exampleHeader() => [
  ..._leadingColumns,
  'energy_kcal',
  'fat_g',
  'saturated_fat_g',
  'carbohydrates_g',
  'sugars_g',
  'fiber_g',
  'proteins_g',
  'sodium_mg',
  'ingredients',
].join(',');

/// The example's food line, matching [_exampleHeader].
String _exampleRow() =>
    'Potato chips,g,serving,chips,9,28,150,9,1.5,15,1,1,2,170,'
    '"Potatoes, sunflower oil, salt."';

/// The rules for each food, shared by both prompts.
String _rules() {
  final names = [
    for (final kind in allNutrientKinds) '${kind.key} (${kind.label})',
  ].join(', ');
  return '''
Rules:
- Standard CSV: commas between cells; put a cell in double quotes if it has a comma or a quote in it (a quote inside is doubled).
- The header is: ${_leadingColumns.join(',')}, then one column for each nutrient any of the labels shows (names below), then ingredients. Leave a cell empty if that food's label does not show it.
- measured_in: g for solids, ml for drinks.
- per: serving if the values are per serving, 100 if they are per 100 g or 100 ml. Use the column the label gives; do not convert.
- serving_count pieces of serving_unit weigh serving_amount (in measured_in units). "2/3 cup (55 g)" is cup, 0.667, 55. Always give the serving size when the label shows one: it lets Zutsumi show every amount both ways ("3 tablets (0.7 g)"). For serving_unit, use the label's own piece (tablet, capsule, slice, cookie, bottle, can, cup), in the plural if the count is not 1; only with a weight alone, use serving, 1, 30. Leave all three empty if the label has no serving size.
- Nutrient columns: each name ends in its unit (_g, _mg, _ug, _kcal). Give plain numbers in that unit, with a dot for decimals. If energy is only in kJ, use an energy_kj column instead. Skip % daily values.
- Nutrient names: $names.
- ingredients: as written on the label, in double quotes, or empty.''';
}
