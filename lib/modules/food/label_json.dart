// SPDX-License-Identifier: GPL-3.0-or-later

/// Reading a nutrition label written as JSON, the format AI assistants
/// and data tools handle best.
///
/// The JSON uses the same field names as Ippo's data (see `food_created`
/// in `docs/data-format.md`), so what you paste is what gets saved:
///
/// ```json
/// {
///   "name": "Potato chips",
///   "measured_in": "g",
///   "per": "serving",
///   "serving": {"unit": "chips", "count": 9, "amount": 28},
///   "nutrients": {"energy_kcal": 150, "fat_g": 9, "sodium_mg": 170},
///   "ingredients": "Potatoes, sunflower oil, salt."
/// }
/// ```
///
/// A `food_created` event's data (with `nutrients_per_100`) also works,
/// so a food can be copied from one data folder into another.
library;

import 'dart:convert';

import '../../core/number_input.dart';
import 'food_serving.dart';
import 'label_reading.dart';
import 'nutrients.dart';

/// The top-level names this reader understands. Anything else is listed
/// in [LabelReading.unusedNames].
const List<String> _knownNames = [
  'name',
  'measured_in',
  'per',
  'serving',
  'nutrients',
  'nutrients_per_100',
  'ingredients',
];

/// Reads [text] as a label in JSON. Returns null if it is not JSON in
/// this shape, so the caller can read it as plain label text instead.
///
/// Assistants often wrap JSON in a ```json block or add a sentence
/// around it, so only the part from the first `{` to the last `}` is
/// read. Missing or empty values are left out; nothing is guessed.
LabelReading? readLabelJson(String text) {
  final start = text.indexOf('{');
  final end = text.lastIndexOf('}');
  if (start < 0 || end < start) {
    return null;
  }
  final Object? json;
  try {
    json = jsonDecode(text.substring(start, end + 1));
  } on FormatException {
    return null;
  }
  if (json is! Map<String, Object?>) {
    return null;
  }
  // Some JSON that is not a label at all: let the text reader try.
  if (!_knownNames.any(json.containsKey)) {
    return null;
  }
  return labelFromJson(json);
}

/// Reads one food's label from an already decoded JSON object, in the
/// shape described above. [alsoKnown] are further top-level names the
/// caller reads itself (a meal's `amount`), so they are not listed as
/// unused.
LabelReading labelFromJson(
  Map<String, Object?> json, {
  Set<String> alsoKnown = const {},
}) {
  final unused = [
    for (final name in json.keys)
      if (!_knownNames.contains(name) && !alsoKnown.contains(name)) name,
  ];
  final measuredIn = json['measured_in'] == 'ml' ? 'ml' : 'g';

  // A food_created event's nutrients are always per 100.
  final per100Values = json['nutrients_per_100'];
  final bool isPer100;
  final Object? values;
  if (per100Values != null) {
    isPer100 = true;
    values = per100Values;
  } else {
    isPer100 = _saysPer100(json['per']);
    values = json['nutrients'];
  }

  final nutrients = _readNutrients(values, unused);
  final name = _text(json['name']);
  final ingredients = _text(json['ingredients']);
  return LabelReading(
    name: name,
    serving: FoodServing.fromJson(json['serving']),
    measuredIn: measuredIn,
    isPer100: isPer100,
    nutrients: nutrients,
    ingredients: ingredients,
    unusedNames: unused,
  );
}

/// Whether a `per` value means "per 100 g (or ml)": `"100"`, `"100g"`,
/// `"100 ml"` or the number 100. Anything else means per serving.
bool _saysPer100(Object? per) {
  if (per is num) {
    return per == 100;
  }
  return per is String && per.contains('100');
}

/// [value] if it is text that is not empty, else null.
String? _text(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    return null;
  }
  return value.trim();
}

/// Reads the nutrients object. Names Ippo does not know are added to
/// [unused]. Energy in kJ is turned into kcal, and sodium into salt, as
/// for label text.
Map<String, double> _readNutrients(Object? values, List<String> unused) {
  final nutrients = <String, double>{};
  if (values is! Map<String, Object?>) {
    return nutrients;
  }
  final knownKeys = {for (final kind in allNutrientKinds) kind.key};
  for (final entry in values.entries) {
    if (entry.key == 'energy_kj') {
      // Read below, only if there is no energy in kcal.
      continue;
    }
    if (!knownKeys.contains(entry.key)) {
      unused.add(entry.key);
      continue;
    }
    final number = labelNumber(entry.value);
    if (number != null) {
      nutrients[entry.key] = number;
    }
  }
  final kilojoules = labelNumber(values['energy_kj']);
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

/// [value] as a number, if it is one that is not negative. Numbers
/// written as text ("9", "1,5") are read too; null means "not given".
double? labelNumber(Object? value) {
  final double? number;
  if (value is num) {
    number = value.toDouble();
  } else if (value is String) {
    number = double.tryParse(value.trim().replaceAll(',', '.'));
  } else {
    number = null;
  }
  if (number == null || number < 0 || number.isNaN || number.isInfinite) {
    return null;
  }
  return number;
}
