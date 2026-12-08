// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the landscape's painter (`sky_header.dart`).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/iso_palette.dart';
import 'package:zutsumi/core/widgets/sky_header.dart';

void main() {
  IsoLandPainter painter(Color primary, {int seed = 20261207}) {
    final iso = IsoPalette.from(primary, isDark: true);
    return IsoLandPainter(
      // A new palette each time, as a rebuild makes.
      palette: iso.sky(SkyPhase.day),
      page: iso.voidColor,
      grid: iso.grid,
      skyHeight: 200,
      clearTop: 80,
      seed: seed,
    );
  }

  test('the land is only drawn again when something changes', () {
    const silver = Color(0xFFC3CBDA);
    expect(painter(silver).shouldRepaint(painter(silver)), isFalse);
    expect(painter(silver).shouldRepaint(painter(Colors.red)), isTrue);
    expect(painter(silver).shouldRepaint(painter(silver, seed: 1)), isTrue);
  });

  group('breathing', () {
    Future<void> pumpLandscape(
      WidgetTester tester, {
      bool removeAnimations = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            extensions: [IsoPalette.from(Colors.blueGrey, isDark: true)],
          ),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: removeAnimations),
            child: const SkyHeader(
              phase: SkyPhase.day,
              skyHeight: 200,
              clearTop: 80,
              seed: 20261207,
            ),
          ),
        ),
      );
      // The first frame of the app itself.
      await tester.pump();
    }

    setUp(() => landscapeAlwaysStill = false);
    tearDown(() {
      landscapeMoves = true;
      landscapeAlwaysStill = true;
    });

    testWidgets('it breathes all the time, 20 frames a second', (tester) async {
      await pumpLandscape(tester);
      for (var frame = 0; frame < 5; frame++) {
        // Time passes without drawing: the breath asks for a frame.
        await tester.binding.delayed(const Duration(milliseconds: 50));
        expect(tester.binding.hasScheduledFrame, isTrue);
        await tester.pump();
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('it is still with the setting off', (tester) async {
      landscapeMoves = false;
      await pumpLandscape(tester);
      await tester.binding.delayed(const Duration(seconds: 2));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('it is still when the phone removes animations', (
      tester,
    ) async {
      await pumpLandscape(tester, removeAnimations: true);
      await tester.binding.delayed(const Duration(seconds: 2));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
