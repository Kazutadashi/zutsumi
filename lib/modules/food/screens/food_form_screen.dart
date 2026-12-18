// SPDX-License-Identifier: GPL-3.0-or-later

/// Adding a food to the food list, or changing one: by typing, or by
/// pasting its nutrition label.
///
/// The form follows the label: name, serving size, then nutrition, with
/// the less common nutrients tucked away until needed. Save is in the
/// top bar, so it is always in reach.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/undo_message.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/ui/choice_tabs.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../food.dart';
import '../food_actions.dart';
import '../food_serving.dart';
import '../nutrients.dart';
import '../nutrition_label.dart';
import 'label_paste_screen.dart';
import 'nutrition_fields.dart';

/// The form for a food. When adding, closes with the new food's id.
class FoodFormScreen extends StatefulWidget {
  /// Creates the form for a new food, with [initialName] already typed
  /// (for example what was searched for).
  const FoodFormScreen.add({
    super.key,
    required this.appState,
    this.initialName = '',
  }) : food = null;

  /// Creates the form for changing [food].
  const FoodFormScreen.edit({
    super.key,
    required this.appState,
    required Food this.food,
  }) : initialName = '';

  /// The app-wide state.
  final AppState appState;

  /// The name a new food starts with.
  final String initialName;

  /// The food to change, when editing.
  final Food? food;

  @override
  State<FoodFormScreen> createState() => _FoodFormScreenState();
}

class _FoodFormScreenState extends State<FoodFormScreen> {
  late final TextEditingController _nameField = TextEditingController(
    text: widget.food?.name ?? widget.initialName,
  );

  /// The ingredients, as on the label.
  late final TextEditingController _ingredientsField = TextEditingController(
    text: widget.food?.ingredients ?? '',
  );

  /// The serving as typed, such as "9 chips".
  late final TextEditingController _servingField = TextEditingController(
    text: _startingServingText,
  );

  /// The serving's weight, such as "28".
  late final TextEditingController _weightField = TextEditingController(
    text: _numberText(widget.food?.serving?.amount),
  );

  late final TextEditingController _energyField = TextEditingController(
    text: _numberText(_startingValue(energyKey)),
  );
  late final Map<String, TextEditingController> _nutrientFields = {
    for (final key in [...mainNutrientKeys, ...moreNutrientKeys])
      key: TextEditingController(text: _numberText(_startingValue(key))),
  };

  late String _unit = widget.food?.measuredIn ?? 'g';

  /// Whether the values were checked against a source: see
  /// `Food.verified`. Null while not said.
  late bool? _verified = widget.food?.verified;

  /// Nutrients the form has no field for (one Zutsumi does not list, from
  /// a pasted label or another tool), kept so saving never drops them:
  /// the food's own, per 100 g or ml.
  late final Map<String, double> _otherPer100 = {
    for (final MapEntry(:key, :value)
        in widget.food?.nutrientsPer100.values.entries ??
            const <MapEntry<String, double>>[])
      if (key != energyKey && !_nutrientFields.containsKey(key)) key: value,
  };

  /// The same from a pasted label, as typed: per serving or per 100, as
  /// the form's fields are.
  final Map<String, double> _otherAsTyped = {};

  /// Whether the nutrition values are per 100 g (or ml) rather than per
  /// serving. Only matters when a serving size is filled in; without one,
  /// values are always per 100.
  bool _isPer100 = false;

  /// Whether the less common nutrients are shown.
  late bool _isShowingMore = moreNutrientKeys.any(
    (key) => _nutrientFields[key]!.text.isNotEmpty,
  );

  String? _nameProblem;
  String? _servingProblem;
  String? _energyProblem;
  final Map<String, String> _nutrientProblems = {};

  static String _numberText(double? value) =>
      value == null ? '' : formatAmount(value);

  String get _startingServingText {
    final serving = widget.food?.serving;
    return serving == null ? '' : writeServingText(serving);
  }

  /// A stored value, shown per serving if the food has a serving size
  /// (as on its label), otherwise per 100.
  double? _startingValue(String key) {
    final food = widget.food;
    final per100 = food?.nutrientsPer100.values[key];
    final serving = food?.serving;
    if (per100 == null || serving == null) {
      return per100;
    }
    return roundToTenth(per100 * serving.amount / 100);
  }

  @override
  void dispose() {
    _nameField.dispose();
    _ingredientsField.dispose();
    _servingField.dispose();
    _weightField.dispose();
    _energyField.dispose();
    for (final field in _nutrientFields.values) {
      field.dispose();
    }
    super.dispose();
  }

  /// The serving weight typed, or null if none.
  double? get _servingWeight {
    final weight = parseAmount(_weightField.text);
    return weight == null || weight == 0 ? null : weight;
  }

  /// Whether the nutrition values are per serving.
  bool get _isPerServing => _servingWeight != null && !_isPer100;

  /// Says what the nutrition values are per, for example "Per serving
  /// (28 g)" or "Per 100 g".
  String get _basisText {
    final weight = _servingWeight;
    if (_isPerServing && weight != null) {
      return 'Per serving (${formatAmount(weight)} $_unit)';
    }
    return 'Per 100 $_unit';
  }

  Future<void> _pasteLabel() async {
    final reading = await Navigator.of(context).push<LabelReading>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => const LabelPasteScreen(),
      ),
    );
    if (reading == null || !mounted) {
      return;
    }
    final filled = _fillFrom(reading);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Filled in $filled values from the label.')),
    );
  }

  /// Fills the form from [reading]. Returns how many values were filled.
  int _fillFrom(LabelReading reading) {
    var filled = 0;
    setState(() {
      final name = reading.name;
      if (name != null && _nameField.text.trim().isEmpty) {
        _nameField.text = name;
        filled++;
      }
      if (widget.food == null) {
        _unit = reading.measuredIn;
      }
      final serving = reading.serving;
      if (serving != null) {
        _servingField.text = writeServingText(serving);
        _weightField.text = formatAmount(serving.amount);
        filled++;
      }
      _isPer100 = reading.isPer100;
      final energy = reading.nutrients[energyKey];
      _energyField.text = _numberText(energy);
      if (energy != null) {
        filled++;
      }
      for (final entry in _nutrientFields.entries) {
        final value = reading.nutrients[entry.key];
        entry.value.text = _numberText(value);
        if (value != null) {
          filled++;
        }
      }
      final ingredients = reading.ingredients;
      if (ingredients != null) {
        _ingredientsField.text = ingredients;
        filled++;
      }
      _verified = reading.verified ?? _verified;
      _otherAsTyped
        ..clear()
        ..addAll({
          for (final MapEntry(:key, :value) in reading.nutrients.entries)
            if (key != energyKey && !_nutrientFields.containsKey(key))
              key: value,
        });
      filled += _otherAsTyped.length;
      _isShowingMore = moreNutrientKeys.any(
        (key) => reading.nutrients.containsKey(key),
      );
      _clearProblems();
      // A label with values per serving needs the serving's weight.
      if (!reading.isPer100 && serving == null) {
        _servingProblem =
            'The label\'s values are per serving: add its weight.';
      }
    });
    return filled;
  }

  void _clearProblems() {
    _nameProblem = null;
    _servingProblem = null;
    _energyProblem = null;
    _nutrientProblems.clear();
  }

  /// Reads the serving fields. Notes a problem if they do not make sense.
  FoodServing? _readServing() {
    final weight = _servingWeight;
    final servingText = _servingField.text.trim();
    if (weight == null) {
      if (servingText.isNotEmpty || _weightField.text.trim().isNotEmpty) {
        _servingProblem = 'Add the serving\'s weight, such as 28.';
      }
      return null;
    }
    // Keep a saved serving exactly as it was if its text is unchanged,
    // so "2/3 cup" does not become "0.7 cup".
    final saved = widget.food?.serving;
    if (saved != null && servingText == _startingServingText) {
      return FoodServing(unit: saved.unit, count: saved.count, amount: weight);
    }
    final typed = readServingText(servingText);
    if (servingText.isEmpty || typed == null) {
      return FoodServing(unit: 'serving', count: 1, amount: weight);
    }
    if (typed.unit.length > maximumUnitNameLength) {
      _servingProblem = 'Please use a shorter name, such as chips.';
      return null;
    }
    return FoodServing(unit: typed.unit, count: typed.count, amount: weight);
  }

  /// Reads the nutrition fields, as typed (per serving or per 100).
  Map<String, double>? _readValues() {
    final values = <String, double>{};
    final energy = parseAmount(_energyField.text);
    if (energy == null) {
      _energyProblem = _energyField.text.trim().isEmpty
          ? 'Please enter the energy.'
          : 'Please enter a number.';
    } else {
      values[energyKey] = energy;
    }
    for (final entry in _nutrientFields.entries) {
      final text = entry.value.text.trim();
      if (text.isEmpty) {
        continue;
      }
      final value = parseAmount(text);
      if (value == null) {
        _nutrientProblems[entry.key] = 'Not a number';
      } else {
        values[entry.key] = value;
      }
    }
    for (final MapEntry(:key, :value) in _otherAsTyped.entries) {
      values.putIfAbsent(key, () => value);
    }
    return _energyProblem == null && _nutrientProblems.isEmpty ? values : null;
  }

  Future<void> _save() async {
    setState(_clearProblems);
    _nameProblem = checkFoodName(_nameField.text);
    final serving = _readServing();
    final values = _readValues();
    setState(() {});
    if (_nameProblem != null || _servingProblem != null || values == null) {
      return;
    }
    final converted = nutrientsPer100From(
      values,
      isPer100: !_isPerServing,
      serving: serving,
    )!;
    final per100 = Nutrients({..._otherPer100, ...converted.values});

    final actions = FoodActions(widget.appState);
    final food = widget.food;
    String? newFoodId;
    final saved = await saveOrShowError(context, () async {
      if (food == null) {
        final event = await actions.createFood(
          name: _nameField.text,
          measuredIn: _unit,
          nutrientsPer100: per100,
          serving: serving,
          ingredients: _ingredientsField.text,
          verified: _verified,
        );
        newFoodId = event.id;
        return;
      }
      await actions.changeFood(
        food.id,
        name: _nameField.text,
        nutrientsPer100: per100,
        serving: serving,
        removeServing: serving == null && food.serving != null,
        ingredients: _ingredientsField.text,
        verified: _verified,
      );
    });
    if (saved && mounted) {
      Navigator.of(context).pop(newFoodId);
    }
  }

  Future<void> _delete() async {
    final food = widget.food!;
    final actions = FoodActions(widget.appState);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await saveOrShowError(
      context,
      () => actions.deleteFood(food.id),
    );
    if (!deleted || !mounted) {
      return;
    }
    Navigator.of(context).pop();
    showUndoMessage(
      messenger,
      message: 'Deleted ${food.name}. Past entries keep it.',
      onUndo: () => actions.restoreFood(food.id),
    );
  }

  /// Everything the user can change here, for the discard guard.
  String _snapshot() => [
    _nameField.text,
    _ingredientsField.text,
    '$_verified',
    _servingField.text,
    _weightField.text,
    _unit,
    _isPer100,
    _energyField.text,
    for (final field in _nutrientFields.values) field.text,
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.food != null;
    final type = TypeScale.of(context);
    final unitName = _unit == 'ml' ? 'Milliliters' : 'Grams';
    return DiscardGuard(
      snapshot: _snapshot,
      child: Scaffold(
        body: LandscapePage(
          headerHeight: ScreenHeader.heightFor(hasDay: false),
          header: ScreenHeader(
            title: isEditing ? 'Edit food' : 'New food',
            hasBack: true,
            action: HeaderSaveButton(onPressed: _save),
          ),
          body: ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              // Its name, and a way to fill in everything from a label.
              Section(
                label: 'Food',
                isFirst: true,
                children: [
                  TextEntryRow(
                    name: 'Name',
                    controller: _nameField,
                    problem: _nameProblem,
                  ),
                  ListRow.action(
                    icon: Icons.document_scanner_outlined,
                    name: 'Fill in from a label',
                    onTap: _pasteLabel,
                  ),
                ],
              ),
              // One serving: what it is called, what it weighs, and
              // whether the food is weighed or measured.
              Section(
                label: 'Serving size',
                children: [
                  TextEntryRow(
                    name: 'Serving',
                    controller: _servingField,
                    hint: '2 slices',
                  ),
                  ListRow(
                    name: 'Weight',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        NumberEntry(
                          controller: _weightField,
                          width: 80,
                          placeholder: '--',
                          semanticLabel: 'Serving weight, $_unit',
                          // Redraw: the nutrition section says what its
                          // values are per.
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(width: Space.x4),
                        Text(_unit, style: type.small),
                      ],
                    ),
                  ),
                  // Fixed once saved: past entries were logged in it.
                  if (isEditing)
                    ListRow(
                      name: 'Measured in',
                      trailing: Text(unitName, style: type.body),
                    )
                  else
                    ChoiceRow<String>(
                      name: 'Measured in',
                      choices: const [('g', 'Grams'), ('ml', 'Milliliters')],
                      selected: _unit,
                      onChanged: (unit) => setState(() => _unit = unit),
                    ),
                  if (_servingProblem != null) ProblemRow(_servingProblem!),
                ],
              ),
              // The label's values, per 100 g or per serving.
              Section(
                label: 'Nutrition',
                figure: _basisText,
                children: [
                  // Only with a serving size can values be per serving.
                  if (_servingWeight != null)
                    ChoiceRow<bool>(
                      name: 'Values per',
                      choices: [(false, 'Serving'), (true, '100 $_unit')],
                      selected: _isPer100,
                      onChanged: (isPer100) =>
                          setState(() => _isPer100 = isPer100),
                    ),
                  ...nutritionRows(
                    fields: {energyKey: _energyField, ..._nutrientFields},
                    problems: {energyKey: _energyProblem, ..._nutrientProblems},
                    isShowingMore: _isShowingMore,
                    onShowMoreChanged: (show) =>
                        setState(() => _isShowingMore = show),
                  ),
                ],
              ),
              Section(
                label: 'Ingredients',
                children: [
                  TextEntryRow(
                    name: 'As on the label',
                    controller: _ingredientsField,
                    maxLines: 6,
                  ),
                  // Checked against a label or other source (ticked), an
                  // estimate (empty), or not said (a dash).
                  ListRow(
                    name: 'Values verified',
                    onTap: () => setState(
                      () => _verified = switch (_verified) {
                        null => true,
                        true => false,
                        false => null,
                      },
                    ),
                    trailing: Checkbox(
                      tristate: true,
                      value: _verified,
                      onChanged: (value) => setState(() => _verified = value),
                    ),
                  ),
                ],
              ),
              if (isEditing)
                Section(
                  label: 'This food',
                  children: [
                    ListRow(
                      icon: Icons.delete_outline,
                      name: 'Delete this food',
                      isDestructive: true,
                      onTap: _delete,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
