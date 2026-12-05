// SPDX-License-Identifier: GPL-3.0-or-later

/// Reading nutrition labels, and whole meals, pasted as CSV: one row per
/// food, with the same columns as the food list, `tables/foods.csv`.
///
/// A food is a flat record, so CSV fits it, and what an assistant writes
/// is then exactly what goes into the food list. One column is added:
/// `per`, so the numbers can be copied as the label prints them (often
/// per serving) and Ippo does the arithmetic, not the assistant:
///
/// ```csv
/// name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,fat_g,proteins_g,ingredients
/// Potato chips,g,serving,chips,9,28,150,9,2,"Potatoes, sunflower oil, salt."
/// ```
///
/// A nutrient column named as in the food list (`fat_g_per_100`) is per
/// 100 whatever `per` says, so rows copied straight from a `foods.csv`
/// (yours, or the shared list in `foods/`) work too. A meal adds
/// `amount` (how much was eaten, in g or ml) and, optionally, `time`.
///
/// Each row becomes the same food object the JSON reader reads (see
/// `label_json.dart`), so both formats follow one set of rules. See
/// `docs/food-labels.md`.
library;

import '../../core/tables/csv.dart';
import '../../core/tables/object_table.dart';
import 'food_table.dart';
import 'label_json.dart';
import 'label_reading.dart';
import 'meal_json.dart';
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

/// Reads [text] as one food in CSV: a header, then a row. Returns null
/// if it is not CSV in this shape, so the caller can try another
/// format. With several rows, the first is read.
LabelReading? readLabelCsv(String text) {
  final rows = _readRows(text);
  if (rows == null || rows.isEmpty) {
    return null;
  }
  return labelFromJson(_foodJson(rows.first));
}

/// Reads [text] as a meal in CSV: a header, then one row per food eaten,
/// each with its `amount`. Returns null if it is not CSV in this shape.
/// The meal's time is the first `time` given.
MealReading? readMealCsv(String text) {
  final rows = _readRows(text);
  if (rows == null || rows.isEmpty) {
    return null;
  }
  final time = [for (final row in rows) clockTimeFrom(row['time'])]
      .nonNulls
      .firstOrNull;
  return mealFromFoods([for (final row in rows) _foodJson(row)], time: time);
}

/// The rows of [text], each by column name, or null if the text is not
/// a CSV of foods: its first line must name a `name` column and at least
/// one nutrient. A ```csv block around it, and blank rows, are skipped.
List<Map<String, String>>? _readRows(String text) {
  final lines = [
    for (final line in text.split('\n'))
      if (!line.trimLeft().startsWith('```')) line,
  ];
  final records = parseCsv(lines.join('\n'));
  if (records.length < 2) {
    return null;
  }
  final header = [for (final name in records.first) name.trim().toLowerCase()];
  if (!header.contains('name') || !header.any(_isNutrientColumn)) {
    return null;
  }
  return [
    for (final record in records.skip(1))
      if (record.any((field) => field.trim().isNotEmpty))
        {
          for (var index = 0; index < header.length; index++)
            header[index]: index < record.length ? record[index].trim() : '',
        },
  ];
}

/// Whether [column] holds a nutrient: a known nutrient name, with or
/// without the per-100 ending, or energy in kJ.
bool _isNutrientColumn(String column) {
  final key = column.endsWith(_per100)
      ? column.substring(0, column.length - _per100.length)
      : column;
  return key == 'energy_kj' || isNutrientKey(key);
}

/// [row] as a food in the JSON reader's shape. Empty cells are left
/// out; the food list's own bookkeeping columns (`food_id`, `deleted`,
/// `created_at`…) are skipped quietly; any other column is passed on,
/// so it is shown as not used.
Map<String, Object?> _foodJson(Map<String, String> row) {
  final json = <String, Object?>{};
  final nutrients = <String, Object?>{};
  final per100 = <String, Object?>{};
  final serving = <String, Object?>{};
  final skipped = {foodTableSpec.idColumn, ...rowInfoColumns};
  for (final MapEntry(key: column, :value) in row.entries) {
    if (value.isEmpty || skipped.contains(column)) {
      continue;
    }
    if (column.endsWith(_per100) && _isNutrientColumn(column)) {
      per100[column.substring(0, column.length - _per100.length)] = value;
    } else if (_isNutrientColumn(column)) {
      nutrients[column] = value;
    } else if (column == 'serving_unit') {
      serving['unit'] = value;
    } else if (column == 'serving_count' || column == 'serving_amount') {
      serving[column.substring('serving_'.length)] = labelNumber(value);
    } else {
      json[column] = value;
    }
  }
  if (serving.isNotEmpty) {
    json['serving'] = serving;
  }
  if (per100.isNotEmpty) {
    json['nutrients_per_100'] = per100;
    // Values per 100 win; a plain nutrient beside them is listed as not
    // used rather than mixed in.
    for (final entry in nutrients.entries) {
      json[entry.key] = entry.value;
    }
  } else if (nutrients.isNotEmpty) {
    json['nutrients'] = nutrients;
  }
  return json;
}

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

${_exampleHeader()},amount,time
${_exampleRow()},46,12:30

- "amount": how much I ate of that food, in its measured_in units (grams, or milliliters for drinks), as a plain number.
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
- serving_count pieces of serving_unit weigh serving_amount (in measured_in units). "2/3 cup (55 g)" is cup, 0.667, 55. With only a weight, use serving, 1, 30. Leave all three empty if the label has no serving size.
- Nutrient columns: each name ends in its unit (_g, _mg, _ug, _kcal). Give plain numbers in that unit, with a dot for decimals. If energy is only in kJ, use an energy_kj column instead. Skip % daily values.
- Nutrient names: $names.
- ingredients: as written on the label, in double quotes, or empty.''';
}
