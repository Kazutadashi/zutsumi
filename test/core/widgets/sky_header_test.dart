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
}
