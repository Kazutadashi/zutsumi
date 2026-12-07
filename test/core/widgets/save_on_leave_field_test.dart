// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the field that saves itself when the typing is done.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/widgets/save_on_leave_field.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<String>> show(
    WidgetTester tester, {
    String saved = '4500',
  }) async {
    final savedTexts = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SaveOnLeaveField(
            label: 'Steps',
            savedText: saved,
            onSave: (text) async {
              if (text == 'x') {
                return 'Enter the steps as a whole number.';
              }
              savedTexts.add(text);
              return null;
            },
          ),
        ),
      ),
    );
    return savedTexts;
  }

  testWidgets('saves on Done, not on every key', (tester) async {
    final saved = await show(tester);
    await tester.enterText(find.byType(TextField), '8000');
    expect(saved, isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(saved, ['8000']);
  });

  testWidgets('an emptied field goes back to the saved value', (tester) async {
    final saved = await show(tester);
    await tester.enterText(find.byType(TextField), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(saved, isEmpty);
    expect(find.text('4500'), findsOneWidget);
  });

  testWidgets('a problem shows under the field', (tester) async {
    await show(tester);
    await tester.enterText(find.byType(TextField), 'x');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Enter the steps as a whole number.'), findsOneWidget);
  });

  testWidgets('a saved value shows a check', (tester) async {
    await show(tester);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
