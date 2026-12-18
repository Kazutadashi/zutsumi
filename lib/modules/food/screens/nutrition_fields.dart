// SPDX-License-Identifier: GPL-3.0-or-later

/// The nutrition fields shared by "New food" and "Quick food", so both
/// look and work the same.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/ui/entry.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../nutrients.dart';

/// The nutrients shown straight away: they are on every label and are
/// what most people track.
const List<String> mainNutrientKeys = [
  'proteins_g',
  'carbohydrates_g',
  'fat_g',
];

/// The nutrients behind "More nutrients": every other one Zutsumi knows,
/// in label order (fats, sugars, minerals, vitamins).
final List<String> moreNutrientKeys = [
  for (final kind in allNutrientKinds)
    if (kind.key != energyKey && !mainNutrientKeys.contains(kind.key)) kind.key,
];

/// Every nutrient field, energy first.
final List<String> allNutrientFieldKeys = [
  energyKey,
  ...mainNutrientKeys,
  ...moreNutrientKeys,
];

/// Short names for the fields, which sit side by side: "Carbs" rather
/// than "Carbohydrates", "Monounsat. fat" rather than "Monounsaturated
/// fat".
String nutrientFieldName(String key) {
  const short = {
    energyKey: 'Energy',
    'proteins_g': 'Protein',
    'carbohydrates_g': 'Carbs',
    'sugars_g': 'Sugars',
    'added_sugars_g': 'Added sugars',
    'saturated_fat_g': 'Saturated fat',
    'monounsaturated_fat_g': 'Monounsat. fat',
    'polyunsaturated_fat_g': 'Polyunsat. fat',
    'trans_fat_g': 'Trans fat',
  };
  return short[key] ?? nutrientKindOf(key)?.label.trim() ?? key;
}

/// The nutrition fields as rows of a section, one nutrient each: its
/// name, the value typed at the right, and its unit. Energy first, then
/// protein, carbs and fat; the rest behind "More nutrients". Only energy
/// is required; the others are simply left empty when not known, so
/// they need no "(optional)". The keyboard's Next key moves from field
/// to field.
///
/// [fields] has one text controller for each key in
/// [allNutrientFieldKeys]; [problems] has a problem to show under a
/// field, by key.
List<Widget> nutritionRows({
  required Map<String, TextEditingController> fields,
  required bool isShowingMore,
  required ValueChanged<bool> onShowMoreChanged,
  Map<String, String?> problems = const {},
}) {
  return [
    for (final key in [
      energyKey,
      ...mainNutrientKeys,
      if (isShowingMore) ...moreNutrientKeys,
    ]) ...[
      _NutrientEntryRow(
        name: _rowName(key),
        unit: nutrientKindOf(key)?.unit ?? '',
        controller: fields[key]!,
        hasProblem: problems[key] != null,
      ),
      if (problems[key] != null) ProblemRow(problems[key]!),
    ],
    ListRow.action(
      icon: isShowingMore ? Icons.expand_less : Icons.expand_more,
      name: isShowingMore ? 'Fewer nutrients' : 'More nutrients',
      onTap: () => onShowMoreChanged(!isShowingMore),
    ),
  ];
}

/// A nutrient's name for its row, which has room for the whole name.
String _rowName(String key) {
  if (key == energyKey) {
    return 'Energy';
  }
  return nutrientKindOf(key)?.label.trim() ?? nutrientFieldName(key);
}

/// One nutrient to type: its name, the value, and the unit in a column
/// of its own, so the values line up down the form.
class _NutrientEntryRow extends StatelessWidget {
  const _NutrientEntryRow({
    required this.name,
    required this.unit,
    required this.controller,
    required this.hasProblem,
  });

  final String name;
  final String unit;
  final TextEditingController controller;
  final bool hasProblem;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    return ListRow(
      name: name,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          NumberEntry(
            controller: controller,
            width: 80,
            placeholder: '--',
            hasProblem: hasProblem,
            semanticLabel: '$name, $unit',
          ),
          const SizedBox(width: Space.x4),
          SizedBox(
            width: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.5).scale(32),
            child: Text(unit, style: type.small),
          ),
        ],
      ),
    );
  }
}
