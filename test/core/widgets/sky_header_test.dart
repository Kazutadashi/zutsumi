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

  group('waves', () {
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
      // The first frames of the app itself.
      await tester.pumpAndSettle();
    }

    tearDown(() => landscapeMoves = true);

    testWidgets('one rolls after the gap, then all is still again', (
      tester,
    ) async {
      await pumpLandscape(tester);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pump(const Duration(seconds: 10));
      // Rolling: a frame after each frame.
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isTrue);
      // Over: no more frames until the next one.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('none rolls with the setting off', (tester) async {
      landscapeMoves = false;
      await pumpLandscape(tester);
      await tester.pump(const Duration(seconds: 10));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('none rolls when the phone removes animations', (
      tester,
    ) async {
      await pumpLandscape(tester, removeAnimations: true);
      await tester.pump(const Duration(seconds: 10));
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });
}
