// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the landscape's painter (`sky_header.dart`).
library;

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/iso_palette.dart';
import 'package:zutsumi/core/widgets/iso_void.dart';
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
            data: MediaQueryData(
              size: const Size(800, 600),
              disableAnimations: removeAnimations,
            ),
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

    testWidgets('a ripple crosses the screen, then a calm, then the next', (
      tester,
    ) async {
      await pumpLandscape(tester);
      // Calm at first: no frames.
      await tester.binding.delayed(const Duration(milliseconds: 1400));
      expect(tester.binding.hasScheduledFrame, isFalse);
      // The first ripple sets off, and is drawn frame by frame until it
      // has crossed the whole screen.
      await tester.binding.delayed(const Duration(milliseconds: 200));
      expect(tester.binding.hasScheduledFrame, isTrue);
      // Frames come 60 times a second: each 20 ms brings one.
      var frames = 0;
      while (frames < 1000) {
        await tester.binding.delayed(const Duration(milliseconds: 20));
        if (!tester.binding.hasScheduledFrame) {
          break;
        }
        await tester.pump();
        frames++;
      }
      // Long enough to cross the 800 × 600 test screen from anywhere:
      // at least the time to reach its nearest far corner.
      expect(frames * 20, greaterThan(5000));
      expect(frames, lessThan(1000));
      // Then calm for a while, and the next.
      await tester.binding.delayed(const Duration(seconds: 14));
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.binding.delayed(const Duration(milliseconds: 1500));
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    test('distance on the field: twice as far down as across, per pixel', () {
      // A cell's step across is about 13.9 pixels, down 8.
      expect(fieldDistance(isoCellAcross * 2, 0), closeTo(sqrt2, 1e-9));
      expect(fieldDistance(0, isoCell), closeTo(sqrt2, 1e-9));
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
