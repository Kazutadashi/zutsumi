// SPDX-License-Identifier: GPL-3.0-or-later

/// The screen for filling in a food from a pasted nutrition label.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/number_input.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart' show belowNavigationBar;
import '../food_serving.dart';
import '../label_csv.dart';
import '../nutrients.dart';
import '../nutrition_label.dart';

/// What the empty box says: what to paste, in plain words, with a
/// short example of label text. (CSV works too; the ⓘ explains.)
const String _boxHint = '''Paste the label here, for example:
Serving size 9 chips (28 g)
Calories 150
Fat 9 g
Protein 2 g''';

/// Takes a label's CSV or text, shows what was read from it as it is
/// typed or pasted, and closes with the reading when the person taps
/// "Fill in" (or with nothing when closed).
///
/// How to get a label into CSV is explained behind the ⓘ button, so
/// the screen itself stays short: a Paste button, the box, and what
/// was found.
class LabelPasteScreen extends StatefulWidget {
  /// Creates the screen.
  const LabelPasteScreen({super.key});

  @override
  State<LabelPasteScreen> createState() => _LabelPasteScreenState();
}

class _LabelPasteScreenState extends State<LabelPasteScreen> {
  final TextEditingController _textField = TextEditingController();

  /// What the box's text reads as, updated as it changes.
  LabelReading? _reading;

  @override
  void dispose() {
    _textField.dispose();
    super.dispose();
  }

  void _read() {
    final text = _textField.text;
    setState(() {
      _reading = text.trim().isEmpty ? null : readNutritionLabel(text);
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) {
      return;
    }
    if (text == null || text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There is no text to paste.')),
      );
      return;
    }
    _textField.text = text;
    _read();
  }

  void _clear() {
    _textField.clear();
    _read();
  }

  Future<void> _copyFormat() async {
    await Clipboard.setData(ClipboardData(text: labelCsvPrompt()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copied: instructions for the format.')),
      );
    }
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (context) => const _HowToDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reading = _reading;
    final canFillIn = reading != null && !reading.isEmpty;
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: ScreenHeader(
          title: 'From a label',
          hasBack: true,
          action: HeaderSaveButton(
            label: canFillIn
                ? 'Fill in ${_countOf(reading)} '
                      '${_countOf(reading) == 1 ? 'value' : 'values'}'
                : 'Fill in',
            onPressed: canFillIn
                ? () => Navigator.of(context).pop(reading)
                : null,
          ),
        ),
        body: ListView(
          padding: belowNavigationBar(
            context,
            const EdgeInsets.only(bottom: Space.x32),
          ),
          children: [
            // The label's text: pasted, or typed, with the format to
            // ask an assistant for, and how it all works.
            Section(
              label: 'Label',
              isFirst: true,
              children: [
                ListRow.action(
                  icon: Icons.content_paste,
                  name: 'Paste',
                  onTap: _paste,
                ),
                ListRow.action(
                  icon: Icons.data_object,
                  name: 'Copy the format',
                  onTap: _copyFormat,
                ),
                ListRow(
                  icon: Icons.info_outline,
                  name: 'How this works',
                  opens: true,
                  onTap: _showHelp,
                ),
                TextEntryRow(
                  name: 'CSV or text',
                  controller: _textField,
                  hint: _boxHint,
                  maxLines: 14,
                  onChanged: (_) => _read(),
                ),
                ListRow.action(icon: Icons.clear, name: 'Clear', onTap: _clear),
              ],
            ),
            if (reading != null) _FoundSection(reading: reading),
          ],
        ),
      ),
    );
  }
}

/// How many values [reading] will fill in: as the food form counts them.
int _countOf(LabelReading reading) {
  return reading.nutrients.length +
      (reading.name == null ? 0 : 1) +
      (reading.serving == null ? 0 : 1) +
      (reading.ingredients == null ? 0 : 1);
}

/// What was read, one row each, so the person can see before filling
/// in whether the paste worked.
class _FoundSection extends StatelessWidget {
  const _FoundSection({required this.reading});

  final LabelReading reading;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final unit = reading.measuredIn;
    final serving = reading.serving;
    final name = reading.name;
    final ingredients = reading.ingredients;
    final rows = <(String, String)>[
      if (name != null) ('Name', name),
      if (serving != null)
        (
          'Serving',
          '${writeServingText(serving)} = ${formatAmount(serving.amount)} $unit',
        ),
      ('Values are per', reading.isPer100 ? '100 $unit' : 'serving'),
      for (final key in orderedNutrientKeys(reading.nutrients.keys))
        (nutrientKindOf(key)!.label, _valueText(key, reading.nutrients[key]!)),
    ];
    return Section(
      label: 'Found',
      children: [
        if (reading.isEmpty)
          const ProblemRow('Nothing found: is it a nutrition label?')
        else ...[
          for (final (label, value) in rows)
            ListRow(
              name: label,
              trailing: Text(value, style: type.body),
            ),
          if (ingredients != null)
            ListRow(name: 'Ingredients', detail: ingredients),
        ],
        if (!reading.isPer100 && serving == null)
          const ProblemRow('Per serving, but no serving size found'),
        if (reading.unusedNames.isNotEmpty)
          ProblemRow('Not used: ${reading.unusedNames.join(', ')}'),
      ],
    );
  }
}

/// A nutrient's value with its unit: `150 kcal`, `1.5 g`.
String _valueText(String key, double value) {
  if (key == energyKey) {
    return formatEnergy(value);
  }
  return '${formatAmount(value)} ${nutrientKindOf(key)!.unit}';
}

/// The ⓘ help: how to get a label's values into the box.
class _HowToDialog extends StatelessWidget {
  const _HowToDialog();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget step(String number, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Solid accent with dark numerals: readable, unlike the pale
          // default.
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            color: theme.colorScheme.primary,
            child: Text(
              number,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
    return AlertDialog(
      title: const Text('Filling in from a label'),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Zutsumi never goes online and sends nothing anywhere, so it '
            'cannot read a photo itself. An AI assistant can, and can '
            'write the label as CSV. The photo goes only where you send '
            'it:',
          ),
          const SizedBox(height: 12),
          step('1', 'Take a photo of the nutrition label.'),
          step(
            '2',
            'Tap "Copy the format", then send the photo and the copied '
                'instructions to an AI assistant.',
          ),
          step('3', 'Copy its answer, then tap "Paste" here.'),
          step(
            '4',
            'Check what was found under the box, then tap "Fill in". You '
                'can still change anything before saving the food.',
          ),
          const Divider(height: 24),
          Text('Other ways', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          const Text(
            'Plain label text works too: copy it from a shop\'s website or '
            'a food database, or type it, one value per line ("Calories '
            '150", "Fat 9 g", "Per 100 g"). A row copied from a '
            'foods.csv, with its header line, also works.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Got it'),
        ),
      ],
    );
  }
}
