// SPDX-License-Identifier: GPL-3.0-or-later

/// A whole meal read from a paste (see `readMealCsv` in
/// `label_csv.dart`): several foods, each with its label values and how
/// much of it was eaten.
library;

import '../../core/clock_time.dart';
import 'food_serving.dart';
import 'nutrients.dart';
import 'nutrition_label.dart';

/// One food of a pasted meal, and how much of it was eaten.
class MealItem {
  /// Creates an item.
  const MealItem({
    required this.label,
    required this.amount,
    required this.nutrientsPer100,
  });

  /// The food's label, as read.
  final LabelReading label;

  /// How much was eaten, in the food's unit (g or ml).
  final double amount;

  /// The food's values per 100 g (or ml), worked out from the label.
  final Nutrients nutrientsPer100;

  /// The food's name.
  String get name => label.name!;

  /// `g` or `ml`.
  String get measuredIn => label.measuredIn;

  /// The label's serving size, if it gave one.
  FoodServing? get serving => label.serving;

  /// The nutrients in the amount eaten.
  Nutrients get eaten => nutrientsPer100.scaledBy(amount / 100);
}

/// What a pasted meal reads as: the foods that can be logged, and a
/// plain sentence for each one that cannot, so nothing is skipped
/// silently.
class MealReading {
  /// Creates a reading.
  const MealReading({required this.items, required this.problems, this.time});

  /// The foods that can be logged, in the order pasted.
  final List<MealItem> items;

  /// What is wrong with the others, such as "Cherries: no amount eaten".
  final List<String> problems;

  /// When the meal was eaten, if the paste said (`"time": "12:30"`).
  final ClockTime? time;
}

/// The meal of [foods], each a label and the amount eaten (null if not
/// given), eaten at [time] if known. A food that cannot be logged is
/// named in [MealReading.problems] with the reason.
MealReading mealFrom(
  List<({LabelReading label, double? amount})> foods, {
  ClockTime? time,
}) {
  final items = <MealItem>[];
  final problems = <String>[];
  for (final (index, food) in foods.indexed) {
    final result = _readItem(food.label, food.amount, index + 1);
    if (result.item != null) {
      items.add(result.item!);
    } else {
      problems.add(result.problem!);
    }
  }
  return MealReading(items: items, problems: problems, time: time);
}

/// Reads one food of the meal: the item, or what is wrong with it.
({MealItem? item, String? problem}) _readItem(
  LabelReading label,
  double? amount,
  int number,
) {
  final name = label.name ?? 'Food $number';
  if (label.name == null) {
    return (item: null, problem: '$name has no name.');
  }
  if (amount == null || amount == 0) {
    return (item: null, problem: '$name: no amount eaten.');
  }
  if (!label.nutrients.containsKey(energyKey)) {
    return (item: null, problem: '$name: no energy (kcal).');
  }
  final per100 = nutrientsPer100From(
    label.nutrients,
    isPer100: label.isPer100,
    serving: label.serving,
  );
  if (per100 == null) {
    return (
      item: null,
      problem:
          '$name: the values are per serving, but no serving size '
          'says how much a serving is.',
    );
  }
  return (
    item: MealItem(label: label, amount: amount, nutrientsPer100: per100),
    problem: null,
  );
}
