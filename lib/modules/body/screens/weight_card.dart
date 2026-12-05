// SPDX-License-Identifier: GPL-3.0-or-later

/// The weight card: the day's weight, typed in once a day.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/app_state.dart';
import '../../../core/dates.dart';
import '../../../core/number_input.dart';
import '../../../core/save_or_show_error.dart';
import '../../../core/units.dart';
import '../../../core/widgets/save_on_leave_field.dart';
import '../../../core/widgets/section_card.dart';
import '../body_actions.dart';
import '../body_log.dart';

/// The weight on [date], in a field that saves itself, and below it the
/// last few weighings (or, when [isCompact], the field alone on the
/// page, with the weighing before while the day has none). On the Body
/// screen, and in compact form on the Food tab, where it is easy to
/// remember every day.
class WeightCard extends StatefulWidget {
  /// Creates the card for [date] (`YYYY-MM-DD`).
  const WeightCard({
    super.key,
    required this.appState,
    required this.log,
    required this.date,
    this.isCompact = false,
  });

  /// The app-wide state, for saving.
  final AppState appState;

  /// The body details, with every weighing.
  final BodyLog log;

  /// The day whose weight is typed in.
  final String date;

  /// Just the field and the last weighing, without the list of recent
  /// ones: for the Food tab, where it is a quick daily entry.
  final bool isCompact;

  @override
  State<WeightCard> createState() => _WeightCardState();
}

class _WeightCardState extends State<WeightCard> {
  /// The day's weight as typed: in kg, or in lb with imperial units.
  String get _savedText {
    final saved = widget.log.weightOn(widget.date);
    return saved == null
        ? ''
        : formatAmount(roundToTenth(weightInShownUnit(saved.weightKg)));
  }

  Future<String?> _save(String text) async {
    final shown = parsePositive(text);
    final weight = shown == null ? null : kilogramsFromShown(shown);
    if (weight == null || weight > 500) {
      return 'Enter your weight in $weightUnit.';
    }
    final isSaved = await saveOrShowError(
      context,
      () => BodyActions(widget.appState).saveWeight(
        date: widget.date,
        weightKg: weight,
        existing: widget.log.weightOn(widget.date),
      ),
    );
    return isSaved ? null : 'Not saved.';
  }

  @override
  Widget build(BuildContext context) {
    final recent = [
      for (final weight in widget.log.weights.reversed)
        if (!weight.isDeleted) weight,
    ].take(5).toList();
    final isToday = widget.date == formatDate(today());
    // The last weighing before this day, as a reminder of where things
    // were, when nothing is saved for this day yet.
    final earlier = [
      for (final weight in widget.log.weights.reversed)
        if (!weight.isDeleted && weight.date.compareTo(widget.date) < 0) weight,
    ].firstOrNull;
    final field = SaveOnLeaveField(
      key: ValueKey(widget.date),
      label: isToday ? 'Weight' : 'Weight, ${describeDayOf(widget.date)}',
      savedText: _savedText,
      suffixText: weightUnit,
      allowsDecimals: true,
      helperText: _savedText.isEmpty && earlier != null
          ? 'Last: ${formatWeight(earlier.weightKg)}, '
                '${describeDayOf(earlier.date)}'
          : null,
      onSave: _save,
    );
    // On the Food tab: one row of its own, easy to spot.
    if (widget.isCompact) {
      return MetricCard(
        icon: Icons.monitor_weight_outlined,
        title: 'Weight',
        subtitle: _savedText.isEmpty && earlier != null
            ? 'Last ${formatWeight(earlier.weightKg)}, '
                  '${describeDayOf(earlier.date)}'
            : (isToday ? 'Today' : describeDayOf(widget.date)),
        field: SaveOnLeaveField(
          key: ValueKey(widget.date),
          label: 'Weight',
          savedText: _savedText,
          suffixText: weightUnit,
          allowsDecimals: true,
          isCompact: true,
          onSave: _save,
        ),
      );
    }
    return SectionCard(
      children: [
        const CardHeader(icon: Icons.monitor_weight_outlined, title: 'Weight'),
        const SizedBox(height: Spacing.small),
        field,
        for (final weight in recent)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.small),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    describeDayOf(weight.date),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  formatWeight(weight.weightKg),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
