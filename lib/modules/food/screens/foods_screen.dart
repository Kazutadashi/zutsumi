// SPDX-License-Identifier: GPL-3.0-or-later

/// Every saved food, to look over and change.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/number_input.dart' show formatThousands;
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../food.dart';
import '../food_diary.dart';
import 'food_form_screen.dart';

/// All the foods you saved, by name, under a search line. Tap one to
/// change its name, label values, serving or ingredients, or to delete
/// it. Past entries keep their own copy of what they were logged with.
class FoodsScreen extends StatefulWidget {
  /// Creates the screen.
  const FoodsScreen({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  @override
  State<FoodsScreen> createState() => _FoodsScreenState();
}

class _FoodsScreenState extends State<FoodsScreen> {
  String _search = '';

  void _open(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(title: 'Your foods', hasBack: true),
        body: ListenableBuilder(
          listenable: widget.appState,
          builder: (context, _) {
            final search = _search.trim().toLowerCase();
            final foods =
                FoodDiary.of(widget.appState).foods.values
                    .where((food) => !food.isDeleted)
                    .where((food) => food.name.toLowerCase().contains(search))
                    .toList()
                  ..sort(
                    (first, second) => first.name.toLowerCase().compareTo(
                      second.name.toLowerCase(),
                    ),
                  );
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                Section(
                  label: 'Foods',
                  figure: '${foods.length}',
                  isFirst: true,
                  children: [
                    _SearchRow(
                      onChanged: (text) => setState(() => _search = text),
                    ),
                    if (foods.isEmpty)
                      ListRow(
                        name: search.isEmpty
                            ? 'No foods yet'
                            : 'No food matches',
                        isMuted: true,
                      ),
                    for (final food in foods)
                      _FoodRow(
                        food: food,
                        onTap: () => _open(
                          FoodFormScreen.edit(
                            appState: widget.appState,
                            food: food,
                          ),
                        ),
                      ),
                    ListRow.action(
                      name: 'New food',
                      onTap: () =>
                          _open(FoodFormScreen.add(appState: widget.appState)),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The search line: a magnifier and the words typed, as a row of its
/// own, with no box around it.
class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.row),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.x16),
        child: Row(
          children: [
            Icon(Icons.search, size: 20, color: palette.text2),
            const SizedBox(width: Space.x12),
            Expanded(
              child: TextField(
                style: type.body,
                // Tall enough to press anywhere in the row; no line of
                // its own, as the row's hairline is under it.
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  hintText: 'Search',
                  hintStyle: type.body.copyWith(color: palette.text3),
                ),
                onChanged: onChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One food: its name, its serving and what is known about it under it,
/// and its energy per 100 g at the right.
class _FoodRow extends StatelessWidget {
  const _FoodRow({required this.food, required this.onTap});

  final Food food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final serving = food.serving;
    final nutrientCount = food.nutrientsPer100.values.length;
    return ListRow(
      name: food.name,
      detail: [
        if (serving != null) serving.describe(food.measuredIn),
        '$nutrientCount nutrients',
        if (food.ingredients != null) 'ingredients',
      ].join('   '),
      trailing: Figure(
        number: formatThousands(food.nutrientsPer100.energyKcal.round()),
        unit: 'kcal/100 ${food.measuredIn}',
      ),
      opens: true,
      onTap: onTap,
    );
  }
}
