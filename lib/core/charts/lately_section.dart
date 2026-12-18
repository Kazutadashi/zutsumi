// SPDX-License-Identifier: GPL-3.0-or-later

/// The Lately section at the top of the Charts screen: the last 7 days
/// against your usual, measure by measure, as a small table.
library;

import 'package:material_ui/material_ui.dart';

import '../trends.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';

/// One row per measure: its name, the last 7 days' average, the usual
/// over the four weeks before, and an arrow for which way it moved. The
/// arrow only says up or down, never good or bad: more sleep or less
/// food can be either, depending on the person.
///
/// The section's figure says how complete the data is (days logged of
/// the days compared), since a week with gaps says less.
class LatelySection extends StatelessWidget {
  /// Creates the section.
  const LatelySection({
    super.key,
    required this.trends,
    required this.daysLogged,
  });

  /// One trend per measure, in the order to show them.
  final List<Trend> trends;

  /// On how many of the [trendRecentDays] + [trendUsualDays] days
  /// compared anything was logged.
  final int daysLogged;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    return Section(
      label: 'Lately',
      figure: 'Logged $daysLogged / ${trendRecentDays + trendUsualDays} days',
      isFirst: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.x16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final widths = _Widths.of(context, constraints.maxWidth);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The columns' names.
                  SizedBox(
                    height: Space.x32,
                    child: Row(
                      children: [
                        const Spacer(),
                        _cell(widths.value, Text('7 DAYS', style: type.label)),
                        _cell(widths.value, Text('USUAL', style: type.label)),
                        SizedBox(width: widths.arrow),
                      ],
                    ),
                  ),
                  for (final trend in trends) ...[
                    const Divider(),
                    _TrendRow(trend: trend, widths: widths),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The table's column widths: growing with the text, but the two value
/// columns never more than about a quarter of the row each, so the
/// names keep room.
class _Widths {
  const _Widths(this.value, this.arrow);

  factory _Widths.of(BuildContext context, double rowWidth) {
    final scaler = MediaQuery.textScalerOf(context);
    final value = scaler.scale(88);
    final quarter = rowWidth * 0.26;
    return _Widths(value < quarter ? value : quarter, 24);
  }

  final double value;
  final double arrow;
}

/// [child] at the right of a column [width] wide, shrunk to fit if it
/// must, with a gap before it so neighbours never run together.
Widget _cell(double width, Widget child) => Container(
  width: width,
  padding: const EdgeInsets.only(left: Space.x8),
  child: Align(
    alignment: Alignment.centerRight,
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  ),
);

/// One measure's row.
class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.trend, required this.widths});

  final Trend trend;
  final _Widths widths;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final recent = trend.recent;
    final usual = trend.usual;
    final format = trend.measure.format;
    final (icon, said) = switch (trend.direction) {
      TrendDirection.up => (Icons.arrow_upward, 'up'),
      TrendDirection.down => (Icons.arrow_downward, 'down'),
      TrendDirection.steady => (Icons.arrow_forward, 'about the same'),
      TrendDirection.unknown => (null, 'not known yet'),
    };
    return Semantics(
      label:
          '${trend.measure.label}: the last 7 days '
          '${recent == null ? 'nothing logged' : format(recent)}, usually '
          '${usual == null ? 'not known yet' : format(usual)}, $said',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.textScalerOf(context).scale(40),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                trend.measure.label,
                style: type.body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            _cell(
              widths.value,
              Text(
                recent == null ? '—' : format(recent),
                style: type.body.copyWith(
                  color: recent == null ? palette.text3 : palette.text1,
                  fontWeight: recent == null ? null : FontWeight.w500,
                ),
              ),
            ),
            _cell(
              widths.value,
              Text(
                usual == null ? '—' : format(usual),
                style: type.body.copyWith(
                  color: usual == null ? palette.text3 : palette.text2,
                ),
              ),
            ),
            SizedBox(
              width: widths.arrow,
              child: icon == null
                  ? null
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Icon(icon, size: 16, color: palette.text2),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
