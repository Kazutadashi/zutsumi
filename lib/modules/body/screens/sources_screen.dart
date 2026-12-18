// SPDX-License-Identifier: GPL-3.0-or-later

/// How Zutsumi works out its body and nutrition numbers: every formula, and
/// where it comes from.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/ui/screen_header.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/widgets/section_card.dart'
    show Spacing, belowNavigationBar;

/// One symbol in a formula: how it is written (see [_FormulaText]),
/// what it means, and its unit.
typedef _Symbol = ({String tex, String meaning, String unit});

/// One card per number Zutsumi works out, each built from the same parts,
/// one below the other, so it reads like a page of a textbook rather than
/// a block of text:
///
/// 1. what the number is, in one sentence;
/// 2. the formulas, typeset;
/// 3. a table of the symbols: each written as in the formula, its
///    meaning, and its unit;
/// 4. a table of fixed values, when the formula uses some;
/// 5. why this formula, in a highlighted box;
/// 6. the sources, numbered.
class SourcesScreen extends StatelessWidget {
  /// Creates the screen.
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(
          title: 'How these are worked out',
          hasBack: true,
        ),
        body: ListView(
          padding: belowNavigationBar(
            context,
            const EdgeInsets.only(bottom: Space.x32),
          ),
          children: const [
            _Source(
              icon: Icons.local_fire_department,
              title: 'Basal metabolic rate (BMR)',
              what:
                  'The energy your body uses in a day at complete rest, in '
                  'kilocalories.',
              formulas: [
                'BMR_{men} = 10 *m* + 6.25 *h* − 5 *a* + 5',
                'BMR_{women} = 10 *m* + 6.25 *h* − 5 *a* − 161',
              ],
              symbols: [
                (
                  tex: '*m*',
                  meaning: 'Weight, the latest you logged',
                  unit: 'kg',
                ),
                (tex: '*h*', meaning: 'Height', unit: 'cm'),
                (
                  tex: '*a*',
                  meaning: 'Age: this year minus your year of birth',
                  unit: 'years',
                ),
              ],
              why:
                  'This is the Mifflin-St Jeor equation. A systematic review '
                  'of the common equations found it the most accurate: within '
                  '10 % of the measured rate in most healthy adults. That is '
                  'why dietitians use it most.',
              sources: [
                'Mifflin MD, St Jeor ST, Hill LA, Scott BJ, Daugherty SA, Koh '
                    'YO. A new predictive equation for resting energy '
                    'expenditure in healthy individuals. Am J Clin Nutr. '
                    '1990;51(2):241-247. doi:10.1093/ajcn/51.2.241',
                'Frankenfield D, Roth-Yousey L, Compher C. Comparison of '
                    'predictive equations for resting metabolic rate in '
                    'healthy nonobese and obese adults: a systematic review. '
                    'J Am Diet Assoc. 2005;105(5):775-789. '
                    'doi:10.1016/j.jada.2005.02.005',
              ],
            ),
            _Source(
              icon: Icons.directions_run,
              title: 'Energy used in a day',
              what: 'Your BMR plus what moving about adds, in kilocalories.',
              formulas: ['*E* = BMR × PAL'],
              symbols: [
                (
                  tex: 'BMR',
                  meaning: 'Basal metabolic rate, above',
                  unit: 'kcal',
                ),
                (
                  tex: 'PAL',
                  meaning: 'Physical activity level, from the table below',
                  unit: '–',
                ),
              ],
              valuesTitle: 'Activity levels',
              values: [
                ('Little or no exercise', '1.2'),
                ('Light, 1–3 days a week', '1.375'),
                ('Moderate, 3–5 days a week', '1.55'),
                ('Hard, 6–7 days a week', '1.725'),
              ],
              why:
                  'These four levels are a widely used rule of thumb, not the '
                  'result of one study, so treat the result as an estimate. '
                  'For comparison, the FAO, WHO and UNU give 1.40–1.69 for a '
                  'sedentary or light way of life, 1.70–1.99 for an active '
                  'one and 2.00–2.40 for a vigorous one.',
              sources: [
                'FAO/WHO/UNU. Human energy requirements: report of a joint '
                    'FAO/WHO/UNU expert consultation. FAO Food and Nutrition '
                    'Technical Report Series 1. Rome: FAO; 2004.',
              ],
            ),
            _Source(
              icon: Icons.restaurant,
              title: 'Daily amounts of nutrients',
              what:
                  'The bars on the Food page and on Home: how much of an '
                  'average adult\'s daily amount you have eaten.',
              formulas: [
                '*R* = *R*_{2000} × *E*_{limit} ÷ 2000',
                '*R*_{protein} = 0.83 × *m*',
              ],
              symbols: [
                (
                  tex: '*R*',
                  meaning: 'Your daily amount of a nutrient',
                  unit: 'g',
                ),
                (
                  tex: '*R*_{2000}',
                  meaning: 'Its amount for 2000 kcal a day, below',
                  unit: 'g',
                ),
                (
                  tex: '*E*_{limit}',
                  meaning: 'Your daily calorie limit, if set (else 2000)',
                  unit: 'kcal',
                ),
                (
                  tex: r'\mathit{m}',
                  meaning: 'Your weight, if logged',
                  unit: 'kg',
                ),
              ],
              valuesTitle: 'Amounts for 2000 kcal a day',
              values: [
                ('Fat (scales with the limit)', '70 g'),
                ('Saturates (scales)', '20 g'),
                ('Carbohydrate (scales)', '260 g'),
                ('Sugars (scales)', '90 g'),
                ('Protein (or 0.83 g per kg)', '50 g'),
                ('Fiber', '25 g'),
                ('Salt', '6 g'),
                ('Cholesterol', '300 mg'),
                ('Added sugars (scales)', '50 g'),
              ],
              why:
                  'These are the amounts on food labels across the EU: '
                  'averages for adults, not targets for any one person. '
                  'Vitamins and minerals use the EU nutrient reference '
                  'values. The EU has none for fiber, cholesterol and added '
                  'sugars, so those come from EFSA and the US.',
              sources: [
                'Regulation (EU) No 1169/2011 on the provision of food '
                    'information to consumers, Annex XIII.',
                'EFSA Panel on Dietetic Products, Nutrition and Allergies. '
                    'Scientific Opinion on Dietary Reference Values for '
                    'protein. EFSA Journal. 2012;10(2):2557. '
                    'doi:10.2903/j.efsa.2012.2557',
                'EFSA Panel on Dietetic Products, Nutrition and Allergies. '
                    'Scientific Opinion on Dietary Reference Values for '
                    'carbohydrates and dietary fibre. EFSA Journal. '
                    '2010;8(3):1462. doi:10.2903/j.efsa.2010.1462',
                'US Code of Federal Regulations, 21 CFR 101.9(c): daily '
                    'values for cholesterol and added sugars.',
              ],
            ),
            _Source(
              icon: Icons.science_outlined,
              title: 'Salt and energy on labels',
              what: 'How label values are turned into the units Zutsumi keeps.',
              formulas: ['salt = 2.5 × sodium', '1 kcal = 4.184 kJ'],
              symbols: [],
              why:
                  'A label that gives only sodium (as in the US) gets salt '
                  'worked out from it, and a label in kJ only, kilocalories. '
                  'Both are the definitions used on EU food labels.',
              sources: [
                'Regulation (EU) No 1169/2011, Annex I, point 11 (salt), and '
                    'Annex XIV (energy).',
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One number: its parts, one below the other.
class _Source extends StatelessWidget {
  const _Source({
    required this.icon,
    required this.title,
    required this.what,
    required this.formulas,
    required this.symbols,
    required this.why,
    required this.sources,
    this.valuesTitle,
    this.values = const [],
  });

  final IconData icon;
  final String title;
  final String what;

  /// The formulas, in LaTeX.
  final List<String> formulas;

  /// The symbols in the formulas, explained.
  final List<_Symbol> symbols;

  /// The title of [values], such as "Activity levels".
  final String? valuesTitle;

  /// Fixed values the formula uses: a name and its value.
  final List<(String, String)> values;
  final String why;
  final List<String> sources;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final valuesTitle = this.valuesTitle;
    return Section(
      label: title,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(what, style: textTheme.bodyLarge),
              const SizedBox(height: Spacing.medium),
              for (final formula in formulas) _FormulaPanel(tex: formula),
              if (symbols.isNotEmpty) ...[
                const SizedBox(height: Spacing.small),
                _Heading('Where'),
                _SymbolTable(symbols: symbols),
              ],
              if (valuesTitle != null) ...[
                const SizedBox(height: Spacing.medium),
                _Heading(valuesTitle),
                _ValuesTable(values: values),
              ],
              const SizedBox(height: Spacing.medium),
              _WhyBox(text: why),
              const SizedBox(height: Spacing.medium),
              _Heading(sources.length == 1 ? 'Source' : 'Sources'),
              for (var index = 0; index < sources.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.small),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '[${index + 1}]',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: SelectableText(
                          sources[index],
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A small heading in the accent color, above a table or the sources.
class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.small),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// A formula, typeset, on a soft panel; shrunk to fit if it is too wide
/// for the screen.
class _FormulaPanel extends StatelessWidget {
  const _FormulaPanel({required this.tex});

  final String tex;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: Spacing.small),
      padding: const EdgeInsets.symmetric(
        horizontal: Spacing.medium,
        vertical: Spacing.medium,
      ),
      decoration: BoxDecoration(color: colors.surfaceContainerHighest),
      // Too wide for the screen: shrunk to fit, so it is read whole.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: _FormulaText(
          tex,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: colors.onSurface),
        ),
      ),
    );
  }
}

/// The symbols as a table: each written as in the formula, what it
/// means, and its unit, with thin lines between rows.
class _SymbolTable extends StatelessWidget {
  const _SymbolTable({required this.symbols});

  final List<_Symbol> symbols;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Table(
      columnWidths: const {
        0: IntrinsicColumnWidth(),
        1: FlexColumnWidth(),
        2: IntrinsicColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
        horizontalInside: BorderSide(color: colors.outlineVariant),
      ),
      children: [
        for (final symbol in symbols)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
                child: _FormulaText(
                  symbol.tex,
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(symbol.meaning, style: textTheme.bodyMedium),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  symbol.unit,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Fixed values as a table: a name on the left, its value at the right.
class _ValuesTable extends StatelessWidget {
  const _ValuesTable({required this.values});

  final List<(String, String)> values;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Table(
      columnWidths: const {0: FlexColumnWidth(), 1: IntrinsicColumnWidth()},
      border: TableBorder(
        horizontalInside: BorderSide(color: colors.outlineVariant),
      ),
      children: [
        for (final (name, value) in values)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(name, style: textTheme.bodyMedium),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                child: Text(value, style: textTheme.titleSmall),
              ),
            ],
          ),
      ],
    );
  }
}

/// Why this formula, in a box with an accent line on its left and a
/// light bulb, so it stands apart from the facts above it.
class _WhyBox extends StatelessWidget {
  const _WhyBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return ClipRect(
      child: Container(
        padding: const EdgeInsets.all(Spacing.medium),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.10),
          border: Border(left: BorderSide(color: colors.primary, width: 4)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lightbulb_outline, size: 20, color: colors.primary),
            const SizedBox(width: Spacing.small),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Why this formula', style: textTheme.titleSmall),
                  const SizedBox(height: Spacing.tight),
                  Text(text, style: textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A formula written in a tiny markup, drawn as text: `*m*` is a
/// variable, in italics, and `_{men}` a subscript, smaller and lower,
/// as in `BMR_{men} = 10 *m* + 5`. Everything else is shown as it is
/// (use the real signs: ×, −, ÷).
///
/// The formulas here need nothing more, so a few lines replace a whole
/// typesetting package and the ten others it brought in.
class _FormulaText extends StatelessWidget {
  const _FormulaText(this.source, {required this.style});

  /// The formula, in the markup above.
  final String source;

  /// The style of the formula's main line.
  final TextStyle? style;

  /// A variable (`*m*`) or a subscript (`_{men}`).
  static final RegExp _part = RegExp(r'\*([^*]+)\*|_\{([^}]+)\}');

  @override
  Widget build(BuildContext context) {
    final style = this.style ?? DefaultTextStyle.of(context).style;
    final subscript = style.copyWith(fontSize: (style.fontSize ?? 14) * 0.7);
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in _part.allMatches(source)) {
      spans.add(TextSpan(text: source.substring(start, match.start)));
      final variable = match.group(1);
      if (variable != null) {
        spans.add(
          TextSpan(
            text: variable,
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      } else {
        // Lowered by a third of a line, like a printed subscript.
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Transform.translate(
              offset: Offset(0, (style.fontSize ?? 14) * 0.3),
              child: Text(match.group(2)!, style: subscript),
            ),
          ),
        );
      }
      start = match.end;
    }
    spans.add(TextSpan(text: source.substring(start)));
    return Text.rich(TextSpan(style: style, children: spans));
  }
}
