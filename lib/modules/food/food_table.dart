// SPDX-License-Identifier: GPL-3.0-or-later

/// The food list as an object table: `tables/foods.csv`, one row per
/// food, the source of truth for foods. What was eaten stays in events
/// (`food_entry_recorded`), which refer to a food by its `food_id` and
/// keep their own copy of its values.
///
/// See "Module: food" and "Object tables" in `docs/data-format.md`.
library;

import '../../core/number_input.dart';
import '../../core/tables/object_table.dart';
import 'food.dart';
import 'food_serving.dart';
import 'nutrients.dart';

/// The ending of a nutrient column: values are per 100 g or 100 ml (see
/// `measured_in`), as on a label.
const String _per100 = '_per_100';

/// The food list's table.
final TableSpec foodTableSpec = TableSpec(
  fileName: 'foods.csv',
  module: 'food',
  idColumn: 'food_id',
  columns: [
    'name',
    'measured_in',
    'serving_unit',
    'serving_count',
    'serving_amount',
    for (final kind in allNutrientKinds) '${kind.key}$_per100',
    'ingredients',
    'verified',
  ],
);

/// The food in [row] of the table, or null if the row is not a valid
/// food (no name, an unknown unit, or no energy).
///
/// Nutrients are read from every `<nutrient>_per_100` column, including
/// ones this version does not list (such as `vitamin_b5_mg_per_100`).
Food? foodFromRow(Map<String, String> row) {
  final id = row[foodTableSpec.idColumn] ?? '';
  final name = row['name'] ?? '';
  final measuredIn = row['measured_in'] ?? '';
  final values = <String, double>{};
  for (final entry in row.entries) {
    if (!entry.key.endsWith(_per100)) {
      continue;
    }
    final key = entry.key.substring(0, entry.key.length - _per100.length);
    final value = double.tryParse(entry.value);
    if (isNutrientKey(key) && value != null && value >= 0) {
      values[key] = value;
    }
  }
  if (id.isEmpty ||
      name.trim().isEmpty ||
      !foodUnits.contains(measuredIn) ||
      !values.containsKey(energyKey)) {
    return null;
  }
  final ingredients = row['ingredients'] ?? '';
  return Food(
    id: id,
    name: name,
    measuredIn: measuredIn,
    nutrientsPer100: Nutrients(values),
    serving: FoodServing.fromJson({
      'unit': row['serving_unit'],
      'count': double.tryParse(row['serving_count'] ?? ''),
      'amount': double.tryParse(row['serving_amount'] ?? ''),
    }),
    isDeleted: row['deleted'] == 'true',
    ingredients: ingredients.isEmpty ? null : ingredients,
    verified: switch (row['verified']) {
      '1' => true,
      '0' => false,
      _ => null,
    },
  );
}

/// The table columns of [food]'s own fields (not the row info, which the
/// app adds when saving). A value not known is empty, never 0.
Map<String, String> foodToRow(Food food) {
  final serving = food.serving;
  return {
    foodTableSpec.idColumn: food.id,
    'name': food.name,
    'measured_in': food.measuredIn,
    'serving_unit': serving?.unit ?? '',
    'serving_count': serving == null ? '' : _number(serving.count),
    'serving_amount': serving == null ? '' : _number(serving.amount),
    // Every listed nutrient gets its column, empty when the label did
    // not give it, so an earlier value never lingers after a change.
    for (final kind in allNutrientKinds) '${kind.key}$_per100': '',
    for (final entry in food.nutrientsPer100.values.entries)
      '${entry.key}$_per100': _number(entry.value),
    'ingredients': food.ingredients ?? '',
    'verified': switch (food.verified) {
      true => '1',
      false => '0',
      null => '',
    },
  };
}

/// [value] as text in the table: `12` or `12.5`, never `12.0`.
String _number(double value) => '${jsonNumber(value)}';
