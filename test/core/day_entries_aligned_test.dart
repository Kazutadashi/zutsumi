// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks that the day's figures typed in on the tabs, steps on
/// Exercise and weight on Food, stand at the same height on screen, so
/// the eye can run across the tabs and fill them in.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/core/ui/section.dart';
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

  testWidgets('steps and weight are on the same line', (tester) async {
    final appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
    });
    await tester.pumpWidget(ZutsumiApp(appState: appState));
    await tester.pump();

    Future<Rect> rowOf(String tab, String name) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getRect(
        find.ancestor(of: find.text(name), matching: find.byType(ListRow)),
      );
    }

    final steps = await rowOf('Exercise', 'Steps');
    final weight = await rowOf('Food', 'Weight');
    expect(weight.top, steps.top);
    expect(weight.height, steps.height);
  });
}
