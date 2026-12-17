// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks that a Home tile is as tall with nothing logged as with data,
/// so moving between days moves nothing on Home.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/clock_time.dart';
import 'package:zutsumi/core/widgets/info_tile.dart';
import 'package:zutsumi/modules/sleep/time_span_bar.dart';

void main() {
  Future<double> heightOf(WidgetTester tester, Widget tile) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 180, child: tile),
          ),
        ),
      ),
    );
    return tester.getSize(find.byType(HomeTileCard)).height;
  }

  testWidgets('a tile with nothing logged is as tall as a full one', (
    tester,
  ) async {
    final full = await heightOf(
      tester,
      const HomeTileCard(
        icon: Icon(Icons.bedtime),
        title: 'Sleep',
        value: '7 h 30 min',
        mark: TimeSpanBar(
          start: ClockTime(23, 0),
          end: ClockTime(6, 30),
          trackStartHour: TimeSpanBar.nightStartHour,
          trackHours: TimeSpanBar.nightHours,
          startLabel: '23:00',
          endLabel: '06:30',
          description: 'Asleep at 23:00, woke at 06:30',
        ),
        rows: [TileRow('Awake for', '9 h'), TileRow('Avg (7 nights)', '7 h')],
      ),
    );
    final emptySleep = await heightOf(
      tester,
      const HomeTileCard(
        icon: Icon(Icons.bedtime),
        title: 'Sleep',
        value: unknownTileValue,
        mark: TimeSpanBar.empty(
          trackStartHour: TimeSpanBar.nightStartHour,
          trackHours: TimeSpanBar.nightHours,
          description: 'Not logged yet',
          emptyLabel: 'Not logged yet',
        ),
      ),
    );
    final emptyNote = await heightOf(
      tester,
      const HomeTileCard(
        icon: Icon(Icons.restaurant),
        title: 'Food',
        value: unknownTileValue,
        note: 'Nothing logged yet',
      ),
    );
    expect(emptySleep, full);
    expect(emptyNote, full);
  });
}
