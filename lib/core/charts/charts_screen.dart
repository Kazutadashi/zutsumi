// SPDX-License-Identifier: GPL-3.0-or-later

/// The Charts screen: a short index of every measure over time, one
/// section per module, so the chart wanted is quick to find. A row opens its
/// chart on a screen of its own (see `chart_screen.dart`).
library;

import 'package:material_ui/material_ui.dart';

import '../../modules/all_modules.dart';
import '../app_state.dart';
import '../dates.dart';
import '../module.dart';
import '../trends.dart';
import '../ui/screen_header.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';
import '../widgets/section_card.dart';
import 'chart_view.dart';
import 'chart_math.dart';
import 'chart_screen.dart';
import 'chart_sparkline.dart';
import 'lately_section.dart';

/// How many days each row sums up: its small line and its trend. Three
/// months, so a slow change (weight, a growing best set) shows.
const int _rowDays = 90;

/// One group per module with charts, in the order of `allModules`, and
/// in it one row per chart: its name, its change per week over the last 90
/// days, a small line of those days, and its latest 7-day mean.
class ChartsScreen extends StatelessWidget {
  /// Creates the screen for [appState].
  const ChartsScreen({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(title: 'Charts', hasBack: true),
        body: ListenableBuilder(
          listenable: appState,
          builder: (context, _) {
            final lately = _lately(appState);
            // Modules without any chart yet are left out.
            final groups = [
              for (final module in allModules)
                (module, module.charts(appState)),
            ].where((group) => group.$2.isNotEmpty).toList();
            return ListView(
              padding: belowNavigationBar(
                context,
                const EdgeInsets.only(bottom: Space.x32),
              ),
              children: [
                // Lately first: the last week against the weeks before,
                // a summary before the charts themselves.
                ?lately,
                if (groups.isEmpty)
                  const Section(
                    label: 'Charts',
                    isFirst: true,
                    children: [
                      ListRow(name: 'Nothing logged yet', isMuted: true),
                    ],
                  ),
                // One section per module. Its figure names the number at
                // each row's right, once rather than on every row.
                for (final (module, charts) in groups)
                  Section(
                    label: module.title,
                    figure: '7-day mean',
                    children: [
                      for (final spec in charts)
                        _ChartRow(
                          spec: spec,
                          onTap: () => _openChart(context, module, spec),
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

  /// The Lately section for today, or null when no measure has anything
  /// to compare yet.
  Widget? _lately(AppState appState) {
    final day = today();
    // Measures with nothing in either column are left out: a row of
    // dashes says nothing.
    final trends = [
      for (final module in allModules)
        for (final measure in module.trendMeasures(appState))
          trendOf(measure, day),
    ].where((trend) => trend.recent != null || trend.usual != null).toList();
    if (trends.isEmpty) {
      return null;
    }
    // On how many of the days compared anything at all was logged.
    final loggedDates = {
      for (final module in allModules) ...module.datesLogged(appState),
    };
    var daysLogged = 0;
    for (var back = 1; back <= trendRecentDays + trendUsualDays; back++) {
      if (loggedDates.contains(formatDate(addDays(day, -back)))) {
        daysLogged++;
      }
    }
    return LatelySection(trends: trends, daysLogged: daysLogged);
  }

  void _openChart(BuildContext context, ZutsumiModule module, ChartSpec spec) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            ChartScreen(appState: appState, module: module, title: spec.title),
      ),
    );
  }
}

/// One chart in the index: what it is, which way it went lately, a small
/// line of the last 90 days, and its latest 7-day mean. Pressing it
/// opens the chart.
class _ChartRow extends StatelessWidget {
  const _ChartRow({required this.spec, required this.onTap});

  final ChartSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final last = today();
    final plot = chartPlotFor(
      spec,
      addDays(last, -(_rowDays - 1)),
      last,
      meanWindowFor(_rowDays),
    );
    final latestMean = plot == null
        ? null
        : [for (final piece in plot.mean) ...piece].lastOrNull;
    final change = plot == null
        ? null
        : summarize(plot.countedValues).changePerWeek;
    final unit = spec.unit;
    final summary = plot == null
        ? 'Nothing in the last $_rowDays days'
        : change == null
        ? 'Too few days for a trend'
        : '${formatSignedChange(spec, change)} / week';
    final value = latestMean == null ? '—' : spec.format(latestMean.value);
    final scaler = MediaQuery.textScalerOf(context);
    // With large text the name needs the row: the small line goes and
    // the value joins the line under the name.
    final isLargeText = scaler.scale(1) > 1.5;
    return MergeSemantics(
      child: ListRow(
        name: unit == null ? spec.title : '${spec.title} ($unit)',
        detail: isLargeText ? '$value  ·  $summary' : summary,
        opens: true,
        onTap: onTap,
        trailing: isLargeText
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (plot != null) ChartSparkline(plot: plot),
                  // A fixed width, so the small lines stand in a column.
                  SizedBox(
                    width: scaler.scale(88),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          style: type.body.copyWith(
                            color: latestMean == null
                                ? palette.text3
                                : palette.text1,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
