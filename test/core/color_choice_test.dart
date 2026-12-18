// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks that choosing a color in Settings recolors the running app.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/core/iso_palette.dart';
import 'package:zutsumi/core/ui/tokens.dart';
import 'package:zutsumi/core/widgets/sky_header.dart';
import 'package:zutsumi/main.dart';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;

  setUp(() {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  testWidgets('choosing a color in Settings recolors the app', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // A dark phone with black at night, the case that went wrong.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
      systemAccentColor: const Color(0xFF6750A4),
    );
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      await appState.setAccentColor('#FB8C00');
      await appState.setTrueBlack(true);
    });
    await tester.pumpWidget(ZutsumiApp(appState: appState));
    await tester.pump();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    Color accent() =>
        Palette.of(tester.element(find.text('Background'))).accent;
    final before = accent();

    // Saving writes a real file, so the tap runs outside the test clock.
    await tester.runAsync(() async {
      await tester.tap(find.bySemanticsLabel('Purple color'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(appState.settings!.accentColor, '#8E24AA');
    final after = accent();
    expect(after, isNot(before));

    // The landscape takes the landscape color.
    IsoPalette land() => IsoPalette.of(tester.element(find.byType(SkyHeader)));
    final landBefore = land().blockSide;
    await tester.runAsync(() async {
      await tester.tap(find.bySemanticsLabel('Green landscape color'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(land().blockSide, isNot(landBefore));

    // Back on Home, the new color is there too.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(Palette.of(tester.element(find.text('Day goals'))).accent, after);
  });
}
