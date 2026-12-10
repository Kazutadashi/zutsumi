// SPDX-License-Identifier: GPL-3.0-or-later

/// A food in the user's food list.
library;

import 'food_serving.dart';
import 'nutrients.dart';

/// The units a food can be measured in.
const List<String> foodUnits = ['g', 'ml'];

/// The longest name allowed for a food, in characters.
const int maximumFoodNameLength = 100;

/// A food, such as "Rolled oats", with its nutrients per 100 g or 100 ml.
///
/// One row of `tables/foods.csv`. See `docs/data-format.md`, section
/// "Module: food".
class Food {
  /// Creates a food.
  const Food({
    required this.id,
    required this.name,
    required this.measuredIn,
    required this.nutrientsPer100,
    required this.serving,
    required this.isDeleted,
    this.ingredients,
    this.verified,
  });

  /// The food's id.
  final String id;

  /// The food's name.
  final String name;

  /// `g` for grams or `ml` for milliliters.
  final String measuredIn;

  /// The nutrients in 100 g or 100 ml.
  final Nutrients nutrientsPer100;

  /// The serving size from the label, such as "9 chips (28 g)", if known.
  final FoodServing? serving;

  /// The ingredients as written on the label, if known.
  final String? ingredients;

  /// Whether the values were checked against a source (a label, the
  /// maker's site, a nutrition database): true, false if they are an
  /// estimate, or null if not said. The `verified` column, 1 or 0.
  final bool? verified;

  /// Whether the food was deleted. Entries that used it keep their own
  /// copy of its name and nutrients.
  final bool isDeleted;

  /// The nutrients in [amount] grams or milliliters of this food.
  Nutrients nutrientsFor(double amount) =>
      nutrientsPer100.scaledBy(amount / 100);
}

/// Checks a food name the user typed. Returns null if it is fine, or a
/// message explaining what is wrong.
String? checkFoodName(String name) {
  if (name.trim().isEmpty) {
    return 'Please enter a name.';
  }
  if (name.trim().length > maximumFoodNameLength) {
    return 'Please use at most $maximumFoodNameLength characters.';
  }
  return null;
}
