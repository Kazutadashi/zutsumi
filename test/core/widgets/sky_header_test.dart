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

  group('ripples', () {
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

    testWidgets('a ripple spreads, the land calms, and one comes again', (
      tester,
    ) async {
      await pumpLandscape(tester);
      // Calm at first: no frames.
      await tester.binding.delayed(const Duration(milliseconds: 1400));
      expect(tester.binding.hasScheduledFrame, isFalse);
      // The first ripple sets off, and is drawn frame by frame.
      await tester.binding.delayed(const Duration(milliseconds: 200));
      expect(tester.binding.hasScheduledFrame, isTrue);
      // It lasts 13.5 seconds.
      for (var frame = 0; frame < 275; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      // It has died away: calm again, no frames.
      expect(tester.binding.hasScheduledFrame, isFalse);
      // The next sets off 18 seconds after the first: still calm three
      // seconds after this one ended, spreading a second and a half
      // later.
      await tester.binding.delayed(const Duration(seconds: 3));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.binding.delayed(const Duration(milliseconds: 1500));
      expect(tester.binding.hasScheduledFrame, isTrue);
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
