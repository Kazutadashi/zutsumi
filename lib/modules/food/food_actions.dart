// SPDX-License-Identifier: GPL-3.0-or-later

/// Saving changes in the food module, as events.
///
/// Every change the food screens make goes through this class, so the
/// event types and fields written are all in one place. They follow
/// `docs/data-format.md`, section "Module: food".
library;

import '../../core/app_state.dart';
import '../../core/events/event.dart';
import '../../core/events/uuid_v7.dart';
import '../../core/storage/data_folder.dart';
import '../../core/number_input.dart';
import 'food.dart';
import 'food_diary.dart';
import 'food_entry.dart';
import 'food_serving.dart';
import 'food_table.dart';
import 'meal_reading.dart';
import 'nutrients.dart';

/// Writes the food module's events through [appState].
///
/// Every method throws `DataFolderException` if the event cannot be
/// saved; nothing is saved then.
class FoodActions {
  /// Creates the actions for [appState].
  FoodActions(this.appState);

  /// The app state that writes the events.
  final AppState appState;

  /// Adds a new food to the food list, a new row of `tables/foods.csv`.
  /// Returns the food, with its new id.
  ///
  /// [serving] is the label's serving size, such as "9 chips (28 g)", if
  /// known.
  Future<Food> createFood({
    required String name,
    required String measuredIn,
    required Nutrients nutrientsPer100,
    FoodServing? serving,
    String? ingredients,
    bool? verified,
  }) async {
    final text = ingredients?.trim() ?? '';
    final food = Food(
      id: generateUuidV7(),
      name: name.trim(),
      measuredIn: measuredIn,
      nutrientsPer100: nutrientsPer100,
      serving: serving,
      isDeleted: false,
      ingredients: text.isEmpty ? null : text,
      verified: verified,
    );
    await appState.saveTableRow(foodTableSpec, foodToRow(food));
    return food;
  }

  /// Changes a food: its row in `tables/foods.csv`. Only the fields given
  /// are changed. Set [removeServing] to remove the serving size. Empty
  /// [ingredients] remove them. Entries already logged keep their own
  /// copy of the old values. Returns the changed food.
  Future<Food> changeFood(
    String foodId, {
    String? name,
    Nutrients? nutrientsPer100,
    FoodServing? serving,
    bool removeServing = false,
    String? ingredients,
    bool? verified,
  }) async {
    final before = FoodDiary.of(appState).foods[foodId];
    if (before == null) {
      throw DataFolderException('That food is no longer in the list.');
    }
    final text = ingredients?.trim();
    final food = Food(
      id: before.id,
      name: name?.trim() ?? before.name,
      measuredIn: before.measuredIn,
      nutrientsPer100: nutrientsPer100 ?? before.nutrientsPer100,
      serving: removeServing ? null : (serving ?? before.serving),
      isDeleted: before.isDeleted,
      ingredients: text == null
          ? before.ingredients
          : (text.isEmpty ? null : text),
      verified: verified ?? before.verified,
    );
    await appState.saveTableRow(foodTableSpec, foodToRow(food));
    return food;
  }

  /// Deletes a food: its row stays in `tables/foods.csv`, marked deleted,
  /// so entries that used it still find it (and keep their own copy of
  /// its name and nutrients).
  Future<void> deleteFood(String foodId) => appState.saveTableRow(
    foodTableSpec,
    {foodTableSpec.idColumn: foodId, 'deleted': 'true'},
  );

  /// Undoes [deleteFood].
  Future<void> restoreFood(String foodId) => appState.saveTableRow(
    foodTableSpec,
    {foodTableSpec.idColumn: foodId, 'deleted': 'false'},
  );

  /// Records eating [amount] of [food] on [date].
  ///
  /// The food's name and the nutrients for this amount are copied into
  /// the entry.
  ///
  /// [amount] is always in grams (or milliliters). If the user typed the
  /// amount in the label's unit ("9 chips"), [unitCount] and [unitName]
  /// keep that too.
  Future<Event> recordFoodEntry({
    required String date,
    required String? time,
    required Food food,
    required double amount,
    double? unitCount,
    String? unitName,
  }) {
    return _write('food_entry_recorded', {
      'date': date,
      if (time != null) 'time': time,
      'food_id': food.id,
      'name': food.name,
      'amount': jsonNumber(roundToTenth(amount)),
      'measured_in': food.measuredIn,
      if (unitCount != null && unitName != null)
        'unit_count': jsonNumber(roundToTenth(unitCount)),
      if (unitCount != null && unitName != null) 'unit_name': unitName,
      'nutrients': food.nutrientsFor(amount).toJson(),
    });
  }

  /// Records a quick entry: a name and nutrients typed in directly,
  /// without a food from the list.
  Future<Event> recordQuickEntry({
    required String date,
    required String? time,
    required String name,
    required Nutrients nutrients,
  }) {
    return _write('food_entry_recorded', {
      'date': date,
      if (time != null) 'time': time,
      'name': name.trim(),
      'nutrients': nutrients.toJson(),
    });
  }

  /// Changes the amount of an entry made from a food.
  ///
  /// The nutrients are scaled from the entry's own copy, not from the
  /// food's current values, so a later fix to the food does not sneak
  /// into this entry.
  ///
  /// As when recording, [newAmount] is in grams; [unitCount] keeps the
  /// number of pieces if the amount was typed that way (null clears it),
  /// called [unitName] (the entry's own name for them if not given, for
  /// an entry that had none before).
  /// [date] is the day it counts for (`YYYY-MM-DD`), to move it to
  /// another day; [time] is when it was eaten (`HH:MM`), or null if not
  /// known. Each is only written when it changed.
  Future<Event> changeFoodEntryAmount(
    FoodEntry entry, {
    required double newAmount,
    double? unitCount,
    String? unitName,
    required String date,
    required String? time,
  }) {
    final oldAmount = entry.amount;
    final newNutrients = oldAmount == null || oldAmount == 0
        ? entry.nutrients
        : entry.nutrients.scaledBy(newAmount / oldAmount);
    final pieceName = unitName ?? entry.unitName;
    final keepsUnits = unitCount != null && pieceName != null;
    return _write('food_entry_changed', {
      'target_id': entry.id,
      'changes': {
        'amount': jsonNumber(roundToTenth(newAmount)),
        'unit_count': keepsUnits ? jsonNumber(roundToTenth(unitCount)) : null,
        if (keepsUnits && pieceName != entry.unitName) 'unit_name': pieceName,
        'nutrients': newNutrients.toJson(),
        if (date != entry.date) 'date': date,
        if (time != entry.time) 'time': time,
      },
    });
  }

  /// Gives [entry] the name and values of [food] as it is now, for the
  /// same amount: after fixing a food's label values, to fix a meal of
  /// it too. Only done when the user asks, so otherwise past meals keep
  /// the values they were logged with.
  Future<Event> refreshEntryFromFood(FoodEntry entry, Food food) {
    return _write('food_entry_changed', {
      'target_id': entry.id,
      'changes': {
        'name': food.name,
        'nutrients': food.nutrientsFor(entry.amount ?? 0).toJson(),
      },
    });
  }

  /// Changes the name, nutrients, day (`YYYY-MM-DD`) and time (`HH:MM`,
  /// or null if not known) of a quick entry. The day and time are only
  /// written when they changed.
  Future<Event> changeQuickEntry(
    FoodEntry entry, {
    required String name,
    required Nutrients nutrients,
    required String date,
    required String? time,
  }) {
    return _write('food_entry_changed', {
      'target_id': entry.id,
      'changes': {
        'name': name.trim(),
        'nutrients': nutrients.toJson(),
        if (date != entry.date) 'date': date,
        if (time != entry.time) 'time': time,
      },
    });
  }

  /// Logs a pasted meal on [date] at [time] (`HH:MM`, or null if not
  /// known): for each of [items], the amount eaten. A food already in the
  /// list under the same name (ignoring case) is used as it is; any other
  /// is added to the list first, with the pasted label values, once even
  /// if the meal names it twice. Returns how many foods were added.
  ///
  /// The new foods are saved in one write of the food list, and the
  /// screens are told once at the end, so a long meal does not make the
  /// app redraw after every food.
  Future<int> logMeal({
    required String date,
    required String? time,
    required List<MealItem> items,
  }) {
    return appState.inOneGo(() async {
      final diary = FoodDiary.of(appState);
      // The foods to add: one per new name.
      final newFoods = <String, Food>{};
      for (final item in items) {
        final key = item.name.trim().toLowerCase();
        if (diary.foodNamed(item.name) != null || newFoods.containsKey(key)) {
          continue;
        }
        final text = item.label.ingredients?.trim() ?? '';
        newFoods[key] = Food(
          id: generateUuidV7(),
          name: item.name.trim(),
          measuredIn: item.measuredIn,
          nutrientsPer100: item.nutrientsPer100,
          serving: item.serving,
          isDeleted: false,
          ingredients: text.isEmpty ? null : text,
          verified: item.label.verified,
        );
      }
      if (newFoods.isNotEmpty) {
        await appState.saveTableRows(foodTableSpec, [
          for (final food in newFoods.values) foodToRow(food),
        ]);
      }
      for (final item in items) {
        final food =
            diary.foodNamed(item.name) ??
            newFoods[item.name.trim().toLowerCase()]!;
        // An amount pasted in pieces keeps them, under the food's own
        // name for them (the food's, if it was already in the list).
        final pieces = item.unitCount;
        final pieceName = (food.serving ?? item.serving)?.unit;
        await recordFoodEntry(
          date: date,
          time: time,
          food: food,
          amount: item.amountAs(food),
          unitCount: pieceName == null ? null : pieces,
          unitName: pieces == null ? null : pieceName,
        );
      }
      return newFoods.length;
    });
  }

  /// Deletes an entry.
  Future<Event> deleteEntry(String entryId) =>
      _write('food_entry_deleted', {'target_id': entryId});

  /// Undoes [deleteEntry].
  Future<Event> restoreEntry(String entryId) =>
      _write('food_entry_restored', {'target_id': entryId});

  Future<Event> _write(String type, Map<String, Object?> data) {
    return appState.writeEvent(module: foodModuleName, type: type, data: data);
  }
}
