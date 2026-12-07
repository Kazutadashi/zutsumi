// SPDX-License-Identifier: GPL-3.0-or-later

/// A whole meal read from a paste (see `readMealCsv` in
/// `label_csv.dart`): several foods, each with its label values and how
/// much of it was eaten.
library;

import '../../core/clock_time.dart';
import '../../core/number_input.dart';
import 'food.dart';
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
    this.unitCount,
  });

  /// The food's label, as read.
  final LabelReading label;

  /// How much was eaten, in the food's unit (g or ml): as pasted, or
  /// worked out from [unitCount] and the label's serving size.
  final double amount;

  /// How many of the label's pieces were eaten ("3" pills), if the paste
  /// said it that way. [amount] still holds the grams.
  final double? unitCount;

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

  /// The grams (or ml) eaten if logged as [known], a food already in the
  /// list: for an amount in pieces, worked out from that food's own
  /// serving size when it has one, as its values are the ones logged.
  double amountAs(Food? known) {
    final pieces = unitCount;
    final serving = known?.serving;
    if (pieces == null || serving == null) {
      return amount;
    }
    return pieces * serving.amountPerUnit;
  }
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

/// The meal of [foods], each a label and the amount eaten, in grams (or
/// ml) or in the label's pieces (each null if not given), eaten at
/// [time] if known. A food that cannot be logged is
/// named in [MealReading.problems] with the reason.
MealReading mealFrom(
  List<({LabelReading label, double? amount, double? unitCount})> foods, {
  ClockTime? time,
}) {
  final items = <MealItem>[];
  final problems = <String>[];
  for (final (index, food) in foods.indexed) {
    final result = _readItem(
      food.label,
      food.amount,
      food.unitCount,
      index + 1,
    );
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
  double? pastedAmount,
  double? unitCount,
  int number,
) {
  final name = label.name ?? 'Food $number';
  if (label.name == null) {
    return (item: null, problem: '$name has no name.');
  }
  final pieces = unitCount == null || unitCount <= 0 ? null : unitCount;
  final serving = label.serving;
  if (pieces != null && serving == null && pastedAmount == null) {
    return (
      item: null,
      problem:
          '$name: ${formatAmount(pieces)} eaten, but no serving size '
          'says what one weighs.',
    );
  }
  // Pieces give the grams through the serving size; grams given as well
  // are kept as they are.
  final amount =
      pastedAmount ?? (pieces == null ? null : pieces * serving!.amountPerUnit);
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
    item: MealItem(
      label: label,
      amount: amount,
      nutrientsPer100: per100,
      unitCount: serving == null ? null : pieces,
    ),
    problem: null,
  );
}
