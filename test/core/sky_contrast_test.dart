// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/iso_palette.dart';
import 'package:zutsumi/core/theme.dart';

void main() {
  // The greeting, the date and the tabs' titles are white on the top of
  // the sky (its first two colors), at every time of day.
  test('white text reads on the top of every sky', () {
    for (final phase in SkyPhase.values) {
      for (final isDark in [false, true]) {
        final sky = IsoPalette.from(silverColor, isDark: isDark).sky(phase);
        for (final color in sky.sky.take(2)) {
          expect(
            contrastRatio(Colors.white, color),
            greaterThanOrEqualTo(textContrast),
            reason: '$phase, dark: $isDark',
          );
        }
      }
    }
  });

  test('with any secondary color, the sky still reads as large text', () {
    for (final choice in accentChoices) {
      for (final phase in SkyPhase.values) {
        final sky = IsoPalette.from(
          silverColor,
          secondary: choice.color,
          isDark: false,
        ).sky(phase);
        for (final color in sky.sky.take(2)) {
          expect(
            contrastRatio(Colors.white, color),
            greaterThanOrEqualTo(readableContrast),
            reason: '${choice.name}, $phase',
          );
        }
      }
    }
  });
}
