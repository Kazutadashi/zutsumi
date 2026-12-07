// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the color wheel and [CustomColorCircle].
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/theme.dart';
import 'package:zutsumi/core/widgets/color_wheel.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('tapping the wheel picks a color, Choose returns it', (
    tester,
  ) async {
    Color? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomColorCircle(
            color: null,
            purpose: 'accent color',
            onPicked: (color) => picked = color,
            asShown: (color) => color,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(CustomColorCircle));
    await tester.pumpAndSettle();
    expect(find.text('Pick a color'), findsOneWidget);

    // The 220 by 220 square: strength across, brightness down; under it
    // the strip of hues.
    final square = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 220,
      ),
    );
    final strip = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is SizedBox && widget.height == 28,
      ),
    );
    // The left end of the strip: red. Then halfway across the square and
    // a quarter down: half strength, three quarters bright.
    await tester.tapAt(strip.centerLeft + const Offset(0.1, 0));
    await tester.pump();
    await tester.tapAt(square.topLeft + const Offset(110, 55));
    await tester.pump();
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();

    final hsv = HSVColor.fromColor(picked!);
    expect(hsv.hue, closeTo(0, 2));
    expect(hsv.saturation, closeTo(0.5, 0.02));
    expect(hsv.value, closeTo(0.75, 0.02));
  });

  testWidgets('a custom color shows on the circle with a tick', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomColorCircle(
            color: const Color(0xFF123456),
            purpose: 'habit color',
            onPicked: (_) {},
            asShown: (color) => color,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(isPresetColor(const Color(0xFF123456)), isFalse);
    expect(isPresetColor(accentChoices.first.color), isTrue);
  });

  test('the app uses the chosen color as it is, if it reads', () {
    const teal = Color(0xFF00897B);
    for (final brightness in Brightness.values) {
      expect(buildTheme(teal, brightness).colorScheme.primary, teal);
    }
  });

  test('a color too faint to read only changes its lightness', () {
    // Dark green on the dark cards, and silver on the light ones.
    for (final (color, brightness) in [
      (const Color(0xFF1F3A2A), Brightness.dark),
      (silverColor, Brightness.light),
    ]) {
      final theme = buildTheme(color, brightness);
      final shown = theme.colorScheme.primary;
      final card = theme.colorScheme.surfaceContainer;
      expect(contrastRatio(shown, card), greaterThanOrEqualTo(3));
      final before = HSLColor.fromColor(color);
      final after = HSLColor.fromColor(shown);
      expect(after.hue, closeTo(before.hue, 1));
      expect(after.saturation, closeTo(before.saturation, 0.02));
    }
  });
}
