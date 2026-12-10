// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for [readLabelCsv], [readMealCsv] and their prompts.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/modules/food/food_serving.dart';
import 'package:zutsumi/modules/food/label_csv.dart';
import 'package:zutsumi/modules/food/nutrients.dart';
import 'package:zutsumi/modules/food/nutrition_label.dart';

void main() {
  test('reads one food per serving, as the label prints it', () {
    final reading = readLabelCsv('''
```csv
name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,fat_g,sodium_mg,ingredients
Potato chips,g,serving,chips,9,28,150,9,170,"Potatoes, sunflower oil, salt."
```''')!;
    expect(reading.name, 'Potato chips');
    expect(reading.isPer100, isFalse);
    expect(reading.serving!.unit, 'chips');
    expect(reading.serving!.count, 9);
    expect(reading.serving!.amount, 28);
    expect(reading.nutrients[energyKey], 150);
    expect(reading.nutrients['fat_g'], 9);
    // Salt is worked out from sodium, as for JSON.
    expect(reading.nutrients['salt_g'], 0.4);
    expect(reading.ingredients, 'Potatoes, sunflower oil, salt.');
    expect(reading.unusedNames, isEmpty);
  });

  test('words around the CSV are skipped, even with quotes', () {
    final reading = readLabelCsv('''
Here's the "label" you sent:
name,per,energy_kcal
Tea,100,1
Hope this helps!
''')!;
    expect(reading.name, 'Tea');
    expect(reading.nutrients[energyKey], 1);
  });

  test('a row copied from foods.csv is read per 100, quietly', () {
    final reading = readLabelCsv(
      'food_id,name,measured_in,serving_unit,serving_count,serving_amount,'
      'energy_kcal_per_100,proteins_g_per_100,ingredients,deleted,'
      'created_at,updated_at,updated_by,brand\n'
      '0190-a,Oats,g,cup,0.5,40,379,13.2,,false,2026-01-01T08:00:00+01:00,'
      '2026-01-01T08:00:00+01:00,dev,Acme\n',
    )!;
    expect(reading.name, 'Oats');
    expect(reading.isPer100, isTrue);
    expect(reading.nutrients[energyKey], 379);
    expect(reading.nutrients['proteins_g'], 13.2);
    // Only the column that is neither the app's nor a food's own.
    expect(reading.unusedNames, ['brand']);
  });

  test('a nutrient not listed is kept; a column of no use is listed', () {
    final reading = readLabelCsv(
      'name,per,energy_kcal,inositol_mg,colour\nTea,100,1,3,green\n',
    )!;
    expect(reading.nutrients['inositol_mg'], 3);
    expect(reading.unusedNames, ['colour']);
  });

  test('a % Daily Value becomes an amount; an amount given wins', () {
    final reading = readLabelCsv(
      'name,per,energy_kcal,selenium_ug_pct_dv,vitamin_d_ug,vitamin_d_ug_pct_dv,'
      'caffeine_pct_dv\nTea,serving,1,25,2,50,10\n',
    )!;
    // 25% of selenium's 55 µg.
    expect(reading.nutrients['selenium_ug'], 13.75);
    // The label's amount, not 50% of 20 µg.
    expect(reading.nutrients['vitamin_d_ug'], 2);
    // Caffeine has no Daily Value: the column is of no use.
    expect(reading.nutrients.containsKey('caffeine_mg'), isFalse);
    expect(reading.unusedNames, ['caffeine_pct_dv']);
  });

  test('verified is read as 1 or 0, empty when not said', () {
    LabelReading read(String cell) =>
        readLabelCsv('name,per,energy_kcal,verified\nTea,100,1,$cell\n')!;
    expect(read('1').verified, isTrue);
    expect(read('0').verified, isFalse);
    expect(read('').verified, isNull);
  });

  test('text that is not a CSV of foods is left to the other readers', () {
    expect(readLabelCsv('Calories 150, Fat 9 g\nProtein 2 g'), isNull);
    expect(readLabelCsv('name,colour\nTea,green\n'), isNull);
    expect(readLabelCsv('name,energy_kcal\n'), isNull);
    // Label text still reads as label text.
    expect(readNutritionLabel('Calories 150\nFat 9 g').nutrients['fat_g'], 9);
  });

  test('reads a meal, one line per food, with the time', () {
    final meal = readMealCsv('''
name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,proteins_g,amount,time
Ham,g,100,,,,110,21,39,12:30
Crackers,g,serving,crackers,27,30,150,,46,

Cheese,g,100,,,,400,25,,
''')!;
    expect(meal.items.map((item) => item.name), ['Ham', 'Crackers']);
    expect((meal.time!.hour, meal.time!.minute), (12, 30));
    expect(meal.items[0].eaten.energyKcal, closeTo(42.9, 0.05));
    // 150 kcal per 30 g serving is 500 per 100 g; 46 g of it is 230.
    expect(meal.items[1].nutrientsPer100.energyKcal, 500);
    expect(meal.items[1].eaten.energyKcal, 230);
    expect(meal.problems, ['Cheese: no amount eaten.']);
  });

  test('the prompts name every nutrient and the columns', () {
    for (final prompt in [labelCsvPrompt(), mealCsvPrompt()]) {
      for (final kind in allNutrientKinds) {
        expect(prompt, contains(kind.key));
      }
      expect(prompt, contains('name,measured_in,per,serving_unit'));
    }
    expect(mealCsvPrompt(), contains(',amount,unit_count,time'));
  });

  test('the example in the prompt reads back as it says', () {
    final lines = labelCsvPrompt().split('\n');
    final header = lines.indexWhere((line) => line.startsWith('name,'));
    final reading = readLabelCsv('${lines[header]}\n${lines[header + 1]}')!;
    expect(reading.name, 'Potato chips');
    expect(reading.nutrients['sodium_mg'], 170);
    expect(reading.unusedNames, isEmpty);

    final mealLines = mealCsvPrompt().split('\n');
    final mealHeader = mealLines.indexWhere((l) => l.startsWith('name,'));
    final meal = readMealCsv(
      '${mealLines[mealHeader]}\n${mealLines[mealHeader + 1]}',
    )!;
    // 5 chips of a serving of 9 chips weighing 28 g.
    expect(meal.items.single.unitCount, 5);
    expect(meal.items.single.amount, closeTo(15.56, 0.01));
    expect(meal.problems, isEmpty);
  });

  test('a meal can give amounts in pieces, worked out to grams', () {
    final meal = readMealCsv('''
name,measured_in,per,serving_unit,serving_count,serving_amount,energy_kcal,amount,unit_count,time
Ibuprofen,g,serving,tablets,1,0.233,0,,3,
Cola,ml,serving,bottle,1,500,210,,1,
Mints,g,100,,,,390,,4,
''')!;
    final [pills, cola] = meal.items;
    expect(pills.unitCount, 3);
    expect(pills.amount, closeTo(0.699, 0.0001));
    expect(cola.unitCount, 1);
    expect(cola.amount, 500);
    expect(meal.problems, [
      'Mints: 4 eaten, but no serving size says what one weighs.',
    ]);
  });

  test('amounts are written both ways when the food has pieces', () {
    const tablets = FoodServing(unit: 'tablets', count: 1, amount: 0.233);
    // Typed in pieces: as typed.
    expect(
      describeAmount(0.7, 'g', pieces: 3, pieceName: 'tablets'),
      '3 tablets (0.7 g)',
    );
    // Typed in grams: the pieces are worked out from the serving size.
    const chips = FoodServing(unit: 'chips', count: 9, amount: 28);
    expect(describeAmount(56, 'g', serving: chips), '18 chips (56 g)');
    expect(describeAmount(0.699, 'g', serving: tablets), '3 tablets (0.7 g)');
    // No serving size: grams only.
    expect(describeAmount(39, 'g'), '39 g');
  });
}
