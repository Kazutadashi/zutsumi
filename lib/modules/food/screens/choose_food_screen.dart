// SPDX-License-Identifier: GPL-3.0-or-later

/// Choosing what to log: a food from the list, or a new food for the
/// list. (Quick entries have their own button on the diary.)
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/events/event.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../../../core/number_input.dart' show formatThousands;
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/search_row.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../food.dart';
import '../food_actions.dart';
import '../food_diary.dart';
import '../food_serving.dart';
import '../nutrients.dart';
import 'food_entry_form_screen.dart';
import 'food_form_screen.dart';
import 'meal_paste_screen.dart';

/// Lists the user's foods, most recently used first, with a search box.
class ChooseFoodScreen extends StatefulWidget {
  /// Creates the screen for logging on [date] (`YYYY-MM-DD`).
  /// [isToday] decides whether the entry gets the current time.
  const ChooseFoodScreen({
    super.key,
    required this.appState,
    required this.date,
    required this.isToday,
  });

  /// The app-wide state.
  final AppState appState;

  /// The day to log on.
  final String date;

  /// Whether [date] is today.
  final bool isToday;

  @override
  State<ChooseFoodScreen> createState() => _ChooseFoodScreenState();
}

class _ChooseFoodScreenState extends State<ChooseFoodScreen> {
  String _search = '';

  /// Opens the next screen. If it reports that an entry was saved, this
  /// screen closes too, going straight back to the diary.
  Future<void> _openAndCloseIfSaved(Widget screen) async {
    final saved = await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (context) => screen));
    if (saved == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  void _logFood(Food food) {
    _openAndCloseIfSaved(
      FoodEntryFormScreen.add(
        appState: widget.appState,
        food: food,
        date: widget.date,
        isToday: widget.isToday,
      ),
    );
  }

  /// Opens "New food", with [name] already typed, then logs the new food.
  /// Logs one serving of [food] straight away, with no form: the
  /// quickest way to log what you eat often. It is timed now (today), or
  /// left without a time (another day), as the form would start. Then
  /// back to the diary, with a message to undo it.
  Future<void> _logOneServing(Food food, FoodServing serving) async {
    final messenger = ScaffoldMessenger.of(context);
    final actions = FoodActions(widget.appState);
    Event? logged;
    final time = startingEntryTime(
      entryTime: null,
      isNew: true,
      isToday: widget.isToday,
    );
    final saved = await saveOrShowError(context, () async {
      logged = await actions.recordFoodEntry(
        date: widget.date,
        time: time?.toString(),
        food: food,
        amount: serving.amount,
        unitCount: serving.count,
        unitName: serving.unit,
      );
    });
    final event = logged;
    if (!saved || event == null || !mounted) {
      return;
    }
    Navigator.of(context).pop();
    showUndoMessage(
      messenger,
      message: 'Logged ${writeServingText(serving)} of ${food.name}.',
      onUndo: () => actions.deleteEntry(event.id),
    );
  }

  Future<void> _newFood({String name = ''}) async {
    final newFoodId = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (context) =>
            FoodFormScreen.add(appState: widget.appState, initialName: name),
      ),
    );
    if (newFoodId == null || !mounted) {
      return;
    }
    // Go straight on to logging the new food.
    final newFood = FoodDiary.of(widget.appState).foods[newFoodId];
    if (newFood != null) {
      _logFood(newFood);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(title: 'Add food', hasBack: true),
        body: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            final search = _search.trim();
            final foods = FoodDiary.of(widget.appState)
                .foodsByRecentUse()
                .where(
                  (food) =>
                      food.name.toLowerCase().contains(search.toLowerCase()),
                )
                .toList();
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                // Something not in the list yet: a new food, or a whole
                // meal pasted at once. First, so they are never far.
                Section(
                  label: 'New',
                  isFirst: true,
                  children: [
                    ListRow.action(name: 'New food', onTap: () => _newFood()),
                    ListRow.action(
                      icon: Icons.content_paste,
                      name: 'Paste a meal',
                      onTap: () => _openAndCloseIfSaved(
                        MealPasteScreen(
                          appState: widget.appState,
                          date: widget.date,
                          isToday: widget.isToday,
                        ),
                      ),
                    ),
                  ],
                ),
                // The foods, the most recently eaten first. Pressed, a
                // food opens its amount; the plus logs one serving now.
                Section(
                  label: 'Your foods',
                  children: [
                    SearchRow(
                      onChanged: (text) => setState(() => _search = text),
                    ),
                    if (foods.isEmpty && search.isEmpty)
                      const ListRow(name: 'No foods yet', isMuted: true),
                    // Nothing found: offer to make it, with the name typed.
                    if (foods.isEmpty && search.isNotEmpty)
                      ListRow.action(
                        name: 'New food "$search"',
                        onTap: () => _newFood(name: search),
                      ),
                    for (final food in foods) _foodRow(food),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// One food: its name, its serving and what that comes to under it;
  /// at the right, a plus that logs one serving at once, or, for a food
  /// without a serving size, its energy per 100 g.
  Widget _foodRow(Food food) {
    final serving = food.serving;
    return ListRow(
      name: food.name,
      detail: serving == null
          ? null
          : '${serving.describe(food.measuredIn)}   '
                '${formatEnergy(food.nutrientsFor(serving.amount).energyKcal)}',
      trailing: serving == null
          ? Figure(
              number: formatThousands(
                food.nutrientsPer100.energyKcal.round(),
              ),
              unit: 'kcal/100 ${food.measuredIn}',
            )
          : IconButton(
              tooltip: 'Log ${writeServingText(serving)} now',
              color: Palette.of(context).accent,
              icon: const Icon(Icons.add),
              onPressed: () => _logOneServing(food, serving),
            ),
      onTap: () => _logFood(food),
    );
  }
}
