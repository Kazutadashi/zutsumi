// SPDX-License-Identifier: GPL-3.0-or-later

/// The day's weight as one row: typed in once a day, on the Food tab.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/ui/entry.dart';
import '../../../core/ui/section.dart';
import '../../../core/ui/tokens.dart';
import '../../../core/units.dart';
import '../body_actions.dart';
import '../body_log.dart';

/// The weight on [date], in a field that saves itself (see
/// [EntryField]), in kg or lb as the units setting says. While the day
/// has none, the field shows `--.-`, and pressing it puts the last
/// weighing before it in, ready to accept with Done. One line
/// tall, like the steps row on Exercise, so the two stand at the same
/// place on their pages.
class WeightRow extends StatelessWidget {
  /// Creates the row for [date] (`YYYY-MM-DD`).
  const WeightRow({
    super.key,
    required this.appState,
    required this.log,
    required this.date,
  });

  /// The app-wide state, for saving.
  final AppState appState;

  /// The body details, with every weighing.
  final BodyLog log;

  /// The day whose weight is typed in.
  final String date;

  /// [kilograms] as shown: in the unit of the units setting, to 0.1.
  static String _shown(double kilograms) =>
      formatAmount(roundToTenth(weightInShownUnit(kilograms)));

  Future<void> _save(BuildContext context, String text) async {
    final shown = parsePositive(text);
    final weight = shown == null ? null : kilogramsFromShown(shown);
    if (weight == null || weight > 500) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Enter your weight in $weightUnit.')),
      );
      return;
    }
    await saveOrShowError(
      context,
      () => BodyActions(
        appState,
      ).saveWeight(date: date, weightKg: weight, existing: log.weightOn(date)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = log.weightOn(date);
    // The last weighing before this day, as a reminder of where things
    // were, while nothing is saved for this day.
    final earlier = [
      for (final weight in log.weights.reversed)
        if (!weight.isDeleted && weight.date.compareTo(date) < 0) weight,
    ].firstOrNull;
    return ListRow(
      icon: Icons.monitor_weight_outlined,
      name: 'Weight',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          EntryField(
            // A new field for each day, so typing never carries over.
            key: ValueKey(date),
            width: 80,
            text: saved == null ? '' : _shown(saved.weightKg),
            // Empty, the number's shape, as Sleep's --:--; pressing the
            // field puts the last weighing in, ready to accept.
            hint: earlier == null ? null : _shown(earlier.weightKg),
            placeholder: '--.-',
            allowsDecimals: true,
            semanticLabel: 'Weight in $weightUnit',
            onCommit: (text) => _save(context, text),
          ),
          const SizedBox(width: Space.x4),
          Text(weightUnit, style: TypeScale.of(context).small),
        ],
      ),
    );
  }
}
