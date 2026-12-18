// SPDX-License-Identifier: GPL-3.0-or-later

/// The food module's main screen: what was eaten on one day.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../../../core/number_input.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/follows_today.dart';
import '../../../core/widgets/section_card.dart' show ProblemText;
import '../food_actions.dart';
import '../food_serving.dart';
import '../food_diary.dart';
import '../food_entry.dart';
import '../../body/body_log.dart';
import '../../body/screens/weight_row.dart';
import '../daily_references.dart';
import 'nutrient_bars.dart';
import 'nutrient_goals_screen.dart';
import 'choose_food_screen.dart';
import 'food_entry_form_screen.dart';
import 'foods_screen.dart';
import 'nutrient_summary.dart';
import 'quick_entry_form_screen.dart';

/// Shows one day's total (energy left, then protein, carbs and fat),
/// the day's weight, then everything eaten that day, newest first. Add
/// food and Quick food stay at the bottom of the screen.
class FoodDiaryScreen extends StatefulWidget {
  /// Creates the diary screen.
  const FoodDiaryScreen({super.key, required this.appState});

  /// The app-wide state, with the event log.
  final AppState appState;

  @override
  State<FoodDiaryScreen> createState() => _FoodDiaryScreenState();
}

class _FoodDiaryScreenState extends State<FoodDiaryScreen> with FollowsToday {
  @override
  AppState get dayState => widget.appState;

  /// Whether every other nutrient of the day is shown under protein,
  /// carbs and fat.
  bool _showsAllNutrients = false;

  void _addEntry() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ChooseFoodScreen(
          appState: widget.appState,
          date: formatDate(shownDay),
          isToday: showsToday,
        ),
      ),
    );
  }

  void _addQuickFood() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => QuickEntryFormScreen.add(
          appState: widget.appState,
          date: formatDate(shownDay),
          isToday: showsToday,
        ),
      ),
    );
  }

  void _editEntry(FoodEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => entry.isQuickEntry
            ? QuickEntryFormScreen.edit(appState: widget.appState, entry: entry)
            : FoodEntryFormScreen.edit(appState: widget.appState, entry: entry),
      ),
    );
  }

  /// Removes [entry] after a swipe, and offers to undo it. Returns
  /// whether it was removed, so the row only slides away if it was.
  Future<bool> _removeEntry(FoodEntry entry) async {
    final actions = FoodActions(widget.appState);
    final messenger = ScaffoldMessenger.of(context);
    final removed = await saveOrShowError(
      context,
      () => actions.deleteEntry(entry.id),
    );
    if (removed) {
      showUndoMessage(
        messenger,
        message: 'Removed ${entry.name}',
        onUndo: () => actions.restoreEntry(entry.id),
      );
    }
    return removed;
  }

  void _openGoals() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NutrientGoalsScreen(appState: widget.appState),
      ),
    );
  }

  /// One meal's row: its name, with its time and amount under it, and
  /// its energy at the right, in one column. Pressed, it opens to be
  /// changed; swiped left, it is removed (with Undo).
  Widget _entryRow(FoodEntry entry) {
    final time = entry.time;
    final serving = entry.foodId == null
        ? null
        : FoodDiary.of(widget.appState).foods[entry.foodId]?.serving;
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: const _RemoveBackground(),
      // Removes the entry first, and lets the row go only once that is
      // saved.
      confirmDismiss: (_) => _removeEntry(entry),
      child: ListRow(
        name: entry.name,
        detail: [
          if (time != null) showSavedTime(time),
          _describeAmount(entry, serving),
        ].join('  ·  '),
        trailing: Figure(
          number: formatThousands(entry.nutrients.energyKcal.round()),
          unit: 'kcal',
        ),
        onTap: () => _editEntry(entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: true),
        header: ScreenHeader(
          title: 'Food',
          // Every saved food, to look over and change.
          action: HeaderAction(
            icon: Icons.menu_book_outlined,
            tooltip: 'Your foods',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => FoodsScreen(appState: widget.appState),
              ),
            ),
          ),
          day: shownDay,
          onDayChanged: showDay,
        ),
        body: RefreshIndicator(
          // Pull down to read the data folder again, for example after a
          // sync.
          onRefresh: widget.appState.reloadEvents,
          child: ListenableBuilder(
            listenable: widget.appState,
            builder: (context, _) => _page(context),
          ),
        ),
      ),
      // Adding to the day, always in reach: Add food (from your foods),
      // the usual one, and Quick food (a name and numbers).
      bottomNavigationBar: _AddBar(
        onAddFood: _addEntry,
        onQuickFood: _addQuickFood,
      ),
    );
  }

  Widget _page(BuildContext context) {
    final diary = FoodDiary.of(widget.appState);
    final date = formatDate(shownDay);
    final entries = diary.entriesOn(date);
    final total = diary.totalOn(date);
    final lastMeal = latestTimedEntry(entries);
    final body = BodyLog.of(widget.appState);
    final references = dailyReferencesOn(body, date);
    final energyTarget = body.energyTargetOn(date);
    final others = otherNutrientKeys(total);
    return ListView(
      // Pull to refresh works even when the content is short.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: Space.x32),
      children: [
        if (diary.invalidCount > 0)
          ProblemText(
            '${diary.invalidCount} foods or entries in the data '
            'could not be read and are not shown.',
          ),
        // The day's weight first, typed in each morning: at the same place
        // as the steps on Exercise, so the day's figures are entered down
        // one line across the tabs.
        Section(
          label: 'Weight',
          isFirst: true,
          children: [
            WeightRow(
              key: ValueKey('weight $date'),
              appState: widget.appState,
              log: body,
              date: date,
            ),
          ],
        ),
        Section(
          label: 'Total',
          children: [
            _EnergyHero(eaten: total.energyKcal, target: energyTarget),
            NutrientTable(
              keys: const ['proteins_g', 'carbohydrates_g', 'fat_g'],
              nutrients: total,
              references: references,
            ),
            // Every other nutrient, folded away until asked for.
            if (others.isNotEmpty) ...[
              ListRow.action(
                icon: _showsAllNutrients
                    ? Icons.expand_less
                    : Icons.expand_more,
                name: _showsAllNutrients
                    ? 'Fewer nutrients'
                    : 'All nutrients · ${others.length} more',
                onTap: () =>
                    setState(() => _showsAllNutrients = !_showsAllNutrients),
              ),
              if (_showsAllNutrients)
                NutrientTable(
                  keys: others,
                  nutrients: total.withSaltAndSodium(),
                  references: references,
                ),
            ],
            // Every daily goal, the calorie limit included.
            ListRow(
              icon: Icons.tune,
              name: 'Daily goals',
              opens: true,
              onTap: _openGoals,
            ),
          ],
        ),
        Section(
          label: 'Eaten',
          // When the last meal was, and on the day itself how long ago.
          figure: lastMeal == null ? null : _lastMealFigure(lastMeal),
          children: [
            if (entries.isEmpty)
              const ListRow(name: 'Nothing logged', isMuted: true),
            for (final entry in newestFirst(entries)) _entryRow(entry),
          ],
        ),
      ],
    );
  }

  /// The last meal's time, and today how long ago: `Last 19:15 · 3 h ago`.
  String _lastMealFigure(FoodEntry entry) {
    final time = entry.time!;
    final eatenAt = momentOnDay(shownDay, time);
    final elapsed = eatenAt == null ? null : DateTime.now().difference(eatenAt);
    return [
      'Last ${showSavedTime(time)}',
      if (showsToday && elapsed != null && !elapsed.isNegative)
        formatTimeAgo(elapsed),
    ].join(' · ');
  }
}

/// The day's energy as the hero: with a limit, what is left (or how far
/// over), with a bar of how much is eaten; without one, what is eaten.
/// Under it, small: eaten and the limit.
class _EnergyHero extends StatelessWidget {
  const _EnergyHero({required this.eaten, required this.target});

  /// Kilocalories eaten on the day.
  final double eaten;

  /// The day's limit, if one is set.
  final double? target;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final target = this.target;
    final left = target == null ? null : target - eaten;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.x16,
        Space.x8,
        Space.x16,
        Space.x8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Energy',
            child: left == null
                ? Figure(
                    number: formatThousands(eaten.round()),
                    unit: 'kcal eaten',
                    isHero: true,
                  )
                : Figure(
                    number: formatThousands(left.abs().round()),
                    unit: left >= 0 ? 'kcal left' : 'kcal over',
                    isHero: true,
                  ),
          ),
          if (target != null) ...[
            const SizedBox(height: Space.x8),
            ShareBar(share: eaten / target, height: 4),
            const SizedBox(height: Space.x4),
            Text(
              '${formatThousands(eaten.round())} eaten  ·  '
              'limit ${formatThousands(target.round())}',
              style: type.small,
            ),
          ],
        ],
      ),
    );
  }
}

/// The bar at the bottom of the Food tab: Add food, the usual way, at
/// the right where the thumb is; Quick food, for a name and numbers, as
/// text beside it.
class _AddBar extends StatelessWidget {
  const _AddBar({required this.onAddFood, required this.onQuickFood});

  final VoidCallback onAddFood;
  final VoidCallback onQuickFood;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.page,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.x16,
          vertical: Space.x8,
        ),
        // With very large text, Add food goes under Quick food rather
        // than run off: never smaller than a full tap target.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: Space.x4,
          children: [
            TextButton.icon(
              onPressed: onQuickFood,
              icon: const Icon(Icons.bolt),
              label: const Text('Quick food'),
            ),
            FilledButton.icon(
              onPressed: onAddFood,
              icon: const Icon(Icons.add),
              label: const Text('Add food'),
            ),
          ],
        ),
      ),
    );
  }
}

/// What shows behind a meal while it is swiped away: a bin on red, the
/// theme's color for deleting.
class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: Space.x16),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.zero,
      ),
      child: Icon(Icons.delete_outline, color: colors.onErrorContainer),
    );
  }
}

/// The amount eaten, in pieces and grams whenever the food has pieces
/// (see [describeAmount]).
String _describeAmount(FoodEntry entry, FoodServing? serving) {
  final amount = entry.amount;
  if (amount == null) {
    return 'Quick entry';
  }
  final typedPieces = entry.unitCount != null && entry.unitName != null;
  return describeAmount(
    amount,
    entry.measuredIn ?? '',
    pieces: typedPieces ? entry.unitCount : null,
    pieceName: typedPieces ? entry.unitName : null,
    serving: serving,
  );
}

/// [entries] with the newest meal on top: by the time eaten, latest
/// first; meals without a time after them, the last logged first.
List<FoodEntry> newestFirst(List<FoodEntry> entries) {
  final numbered = entries.indexed.toList()
    ..sort((a, b) {
      final aTime = a.$2.time;
      final bTime = b.$2.time;
      if (aTime != null && bTime != null && aTime != bTime) {
        return bTime.compareTo(aTime);
      }
      if ((aTime == null) != (bTime == null)) {
        // A meal with a time comes before one without.
        return aTime == null ? 1 : -1;
      }
      // Same time, or neither has one: the one logged later first.
      return b.$1.compareTo(a.$1);
    });
  return [for (final (_, entry) in numbered) entry];
}
