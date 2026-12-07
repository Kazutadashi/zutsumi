// SPDX-License-Identifier: GPL-3.0-or-later

/// A food's serving size from its label, such as "9 chips (28 g)".
library;

import '../../core/number_input.dart';

/// The longest unit name allowed, such as "chips" or "slices".
const int maximumUnitNameLength = 30;

/// A serving size: [count] pieces called [unit] weigh [amount] grams (or
/// milliliters). For "9 chips (28 g)": unit `chips`, count 9, amount 28.
///
/// It lets amounts be entered in the label's own unit ("9 chips") as
/// well as in grams. See `serving` in "Module: food" of
/// `docs/data-format.md`.
class FoodServing {
  /// Creates a serving size.
  const FoodServing({
    required this.unit,
    required this.count,
    required this.amount,
  });

  /// Reads a serving size from event data. Returns null if it is missing
  /// or not valid.
  static FoodServing? fromJson(Object? json) {
    if (json is! Map<String, Object?>) {
      return null;
    }
    final unit = json['unit'];
    final count = json['count'];
    final amount = json['amount'];
    if (unit is! String || unit.trim().isEmpty) {
      return null;
    }
    if (count is! num || count <= 0 || amount is! num || amount <= 0) {
      return null;
    }
    return FoodServing(
      unit: unit,
      count: count.toDouble(),
      amount: amount.toDouble(),
    );
  }

  /// The name of one piece, as on the label: `chips`, `slices`, `cups`.
  final String unit;

  /// How many pieces are in one serving: 9 for "9 chips".
  final double count;

  /// How many grams (or milliliters) one serving weighs: 28.
  final double amount;

  /// The grams (or milliliters) in one piece.
  double get amountPerUnit => amount / count;

  /// Turns the serving size into event data.
  Map<String, Object?> toJson() => {
    'unit': unit.trim(),
    'count': jsonNumber(count),
    'amount': jsonNumber(amount),
  };

  /// Describes the serving size, for example `9 chips (28 g)`.
  String describe(String measuredIn) =>
      '${formatAmount(count)} $unit (${formatAmount(amount)} $measuredIn)';
}

/// Matches a serving as typed: an optional count (maybe a fraction) and a
/// unit name, such as `9 chips`, `2/3 cup` or `slice`.
final RegExp _servingText = RegExp(
  r'^\s*(\d+(?:[.,]\d+)?(?:\s*/\s*\d+)?)?\s*(.*?)\s*$',
);

/// Reads a serving as typed in one field: `9 chips` gives 9 and
/// `chips`, `2/3 cup` gives 0.667 and `cup`, `slice` gives 1 and
/// `slice`, and `9` alone gives 9 and `pieces`.
///
/// Returns null if [text] is empty or the count is 0.
({double count, String unit})? readServingText(String text) {
  final match = _servingText.firstMatch(text);
  if (match == null || text.trim().isEmpty) {
    return null;
  }
  final countText = match.group(1);
  final unitText = match.group(2)!.trim();
  final count = countText == null ? 1.0 : _readCount(countText);
  if (count <= 0) {
    return null;
  }
  return (count: count, unit: unitText.isEmpty ? 'pieces' : unitText);
}

/// Writes a serving for its field: `9 chips`, `0.7 cup`.
String writeServingText(FoodServing serving) =>
    '${formatAmount(serving.count)} ${serving.unit}';

double _readCount(String text) {
  final parts = text.split('/');
  final top = double.parse(parts[0].trim().replaceAll(',', '.'));
  if (parts.length != 2) {
    return top;
  }
  final bottom = double.parse(parts[1].trim());
  return bottom == 0 ? 0 : top / bottom;
}

/// An amount eaten, written both ways when the food has pieces:
/// `3 tablets (0.7 g)`. [pieces] and [pieceName] are those typed, if the
/// amount was typed in pieces; otherwise the pieces are worked out from
/// [serving] (the food's serving size), so both measures always show.
/// Just `46 g` for a food with no serving size.
String describeAmount(
  double grams,
  String measuredIn, {
  double? pieces,
  String? pieceName,
  FoodServing? serving,
}) {
  final inUnits = '${formatAmount(grams)} $measuredIn'.trim();
  final count =
      pieces ?? (serving == null ? null : grams / serving.amountPerUnit);
  final name = pieces != null ? pieceName : serving?.unit;
  if (count == null || name == null) {
    return inUnits;
  }
  return '${formatAmount(count)} $name ($inUnits)';
}
