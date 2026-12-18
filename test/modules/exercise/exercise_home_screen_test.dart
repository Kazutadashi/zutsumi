// SPDX-License-Identifier: GPL-3.0-or-later

/// Checks the exercise screens: the tracker (the Exercise tab), where
/// sets are typed into fields; the builder; and the list of exercises.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/exercise/exercise.dart';
import 'package:zutsumi/modules/exercise/exercise_actions.dart';
import 'package:zutsumi/modules/exercise/exercise_goal.dart';
import 'package:zutsumi/modules/exercise/exercise_log.dart';
import 'package:zutsumi/modules/exercise/exercise_set.dart';
import 'package:zutsumi/modules/exercise/screens/exercise_form_screen.dart';
import 'package:zutsumi/modules/exercise/screens/exercise_home_screen.dart';
import 'package:zutsumi/modules/exercise/screens/exercise_list_screen.dart';
import 'package:zutsumi/modules/exercise/screens/set_fields.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;

  setUp(() {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  ExerciseLog currentLog() => ExerciseLog.fromEvents(appState.eventLog!.events);
  final todayDate = formatDate(today());
  final todayWeekday = today().weekday;
  final otherWeekday = todayWeekday % 7 + 1;

  /// Sets up exercises in reps named [names], with [todaysSets] done
  /// today and goals from [goals] (sets × value on the given weekdays),
  /// then shows [screen] (the tracker by default). Returns the ids.
  Future<Map<String, String>> setUpExercises(
    WidgetTester tester,
    List<String> names, {
    Map<String, List<int>> todaysSets = const {},
    Map<String, ({List<int> days, int sets, int value})> goals = const {},
    Widget Function(Map<String, String> ids)? screen,
  }) async {
    // Tall enough for every row, as a list only builds what shows.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    final ids = <String, String>{};
    // Real file access needs runAsync inside widget tests.
    await tester.runAsync(() async {
      await appState.load();
      await appState.chooseLinuxDataFolder(dataFolder.path);
      final actions = ExerciseActions(appState);
      for (final name in names) {
        final event = await actions.createExercise(
          name: name,
          measuredIn: MeasuredIn.reps,
        );
        ids[name] = event.id;
      }
      for (final MapEntry(key: name, value: goal) in goals.entries) {
        await actions.setGoal(
          exerciseId: ids[name]!,
          date: todayDate,
          goal: ExerciseGoal(
            days: goal.days,
            sets: goal.sets,
            value: goal.value,
            measuredIn: MeasuredIn.reps,
          ),
        );
      }
      for (final MapEntry(key: name, value: values) in todaysSets.entries) {
        for (final (index, value) in values.indexed) {
          await actions.recordSet(
            date: todayDate,
            exercise: currentLog().exercises[ids[name]]!,
            setNumber: index + 1,
            value: value,
          );
        }
      }
    });
    await tester.pumpWidget(
      MaterialApp(
        home: screen?.call(ids) ?? ExerciseHomeScreen(appState: appState),
      ),
    );
    return ids;
  }

  /// Types [text] into [field], then moves the focus away (as Done
  /// does), letting the file be written outside the test clock.
  Future<void> typeAndLeave(
    WidgetTester tester,
    Finder field,
    String text,
  ) async {
    await tester.enterText(field, text);
    await tester.runAsync(() async {
      FocusManager.instance.primaryFocus?.unfocus();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
  }

  /// Shows the exercises not planned for the day, which start hidden.
  Future<void> showOthers(WidgetTester tester) async {
    await tester.tap(find.textContaining('Show '));
    await tester.pumpAndSettle();
  }

  /// The set fields of the tracker, in order.
  Finder setFields() => find.descendant(
    of: find.byType(SetFields),
    matching: find.byType(TextField),
  );

  group('tracker', () {
    testWidgets('planned exercises first, with a field per planned set', (
      tester,
    ) async {
      await setUpExercises(
        tester,
        ['Push-up', 'Lunge', 'Plank'],
        goals: {
          'Lunge': (days: [todayWeekday], sets: 3, value: 12),
          'Plank': (days: [otherWeekday], sets: 3, value: 60),
        },
      );

      expect(find.text('PLANNED'), findsOneWidget);
      expect(find.text('OTHER'), findsOneWidget);
      expect(find.text('3 × 12 reps'), findsOneWidget);
      // Only the plan at first: Push-up and Plank wait behind "Show 2".
      expect(find.text('Push-up'), findsNothing);
      expect(setFields(), findsNWidgets(3));
      await showOthers(tester);
      // Lunge: three planned fields; Push-up and Plank: one each. The
      // goal is only a hint, not a value.
      final fields = tester.widgetList<TextField>(setFields()).toList();
      expect(fields, hasLength(5));
      expect(fields.map((field) => field.controller!.text), everyElement(''));
      expect(fields.first.decoration!.hintText, '12');
      // No button that logs a fixed amount.
      expect(find.textContaining('Log '), findsNothing);
    });

    testWidgets('on a day with no plan, it says so; other days wait', (
      tester,
    ) async {
      await setUpExercises(tester, ['Push-up']);
      expect(find.textContaining('Nothing planned for '), findsOneWidget);
      // Another day's exercise is not shown until asked for.
      expect(find.text('Push-up'), findsNothing);
      await showOthers(tester);
      expect(find.text('Push-up'), findsOneWidget);
    });

    testWidgets('an unplanned exercise with sets that day stays in view', (
      tester,
    ) async {
      await setUpExercises(
        tester,
        ['Push-up', 'Lunge', 'Plank'],
        goals: {
          'Plank': (days: [todayWeekday], sets: 3, value: 60),
        },
        todaysSets: {
          'Push-up': [10],
        },
      );
      expect(find.text('Push-up'), findsOneWidget);
      expect(find.text('Lunge'), findsNothing);
    });

    testWidgets('typing a number logs a set of exactly that', (tester) async {
      final ids = await setUpExercises(
        tester,
        ['Lunge'],
        goals: {
          'Lunge': (days: [todayWeekday], sets: 3, value: 12),
        },
      );

      await typeAndLeave(tester, setFields().first, '28');
      expect(
        currentLog().setsOn(todayDate, ids['Lunge']!).map((set) => set.value),
        [28],
      );
      // Still three fields: one filled, two to go.
      expect(setFields(), findsNWidgets(3));
      expect(
        tester.widget<TextField>(setFields().first).controller!.text,
        '28',
      );

      await typeAndLeave(tester, setFields().at(1), '37');
      expect(
        currentLog().setsOn(todayDate, ids['Lunge']!).map((set) => set.value),
        [28, 37],
      );
    });

    testWidgets('with weight, each set has its reps and its weight', (
      tester,
    ) async {
      final ids = await setUpExercises(
        tester,
        ['Squat'],
        goals: {
          'Squat': (days: [todayWeekday], sets: 2, value: 5),
        },
      );
      await tester.runAsync(() async {
        final squat = currentLog().exercises[ids['Squat']]!;
        await ExerciseActions(appState).changeExercise(
          squat,
          name: squat.name,
          measuredIn: squat.measuredIn,
          description: '',
          withWeight: true,
        );
      });
      await tester.pumpAndSettle();
      List<ExerciseSet> sets() => currentLog().setsOn(todayDate, ids['Squat']!);

      // Reps over weight, for each of the two planned sets, each row
      // named at its left.
      expect(setFields(), findsNWidgets(4));
      expect(find.text('reps'), findsOneWidget);
      expect(find.text('kg'), findsOneWidget);
      // A weight typed first is kept until the reps are typed, then saved
      // with them.
      await typeAndLeave(tester, setFields().at(1), '60');
      expect(sets(), isEmpty);
      await typeAndLeave(tester, setFields().at(0), '5');
      expect(sets().map((set) => (set.value, set.weightKg)), [(5, 60.0)]);

      // A saved set's weight can be changed.
      await typeAndLeave(tester, setFields().at(1), '62,5');
      expect(sets().single.weightKg, 62.5);

      // A set with no weight typed has none: the last one is only a
      // faint hint.
      expect(
        tester.widget<TextField>(setFields().at(3)).decoration!.hintText,
        '62.5',
      );
      await typeAndLeave(tester, setFields().at(2), '5');
      expect(sets().map((set) => (set.value, set.weightKg)), [
        (5, 62.5),
        (5, null),
      ]);
    });

    testWidgets('a saved set can be retyped, or emptied to delete it', (
      tester,
    ) async {
      final ids = await setUpExercises(
        tester,
        ['Push-up'],
        todaysSets: {
          'Push-up': [10, 8],
        },
      );

      await typeAndLeave(tester, setFields().first, '11');
      expect(
        currentLog().setsOn(todayDate, ids['Push-up']!).map((s) => s.value),
        [11, 8],
      );

      await typeAndLeave(tester, setFields().last, '');
      expect(
        currentLog().setsOn(todayDate, ids['Push-up']!).map((s) => s.value),
        [11],
      );
      expect(find.text('Set deleted.'), findsOneWidget);
    });

    testWidgets('+ adds a field for another set', (tester) async {
      final ids = await setUpExercises(
        tester,
        ['Push-up'],
        todaysSets: {
          'Push-up': [10],
        },
      );
      // One saved set, and no empty field until + is pressed.
      expect(setFields(), findsOneWidget);
      await tester.tap(find.byTooltip('Another set of Push-up'));
      await tester.pump();
      expect(setFields(), findsNWidgets(2));
      await typeAndLeave(tester, setFields().last, '9');
      expect(
        currentLog().setsOn(todayDate, ids['Push-up']!).map((s) => s.value),
        [10, 9],
      );
    });
  });

  testWidgets('editing a set shows a bin in place of + that deletes it', (
    tester,
  ) async {
    final ids = await setUpExercises(
      tester,
      ['Push-up'],
      todaysSets: {
        'Push-up': [10, 8, 6],
      },
    );
    expect(find.byTooltip('Another set of Push-up'), findsOneWidget);

    // Into set 2, half-way through typing something else.
    await tester.tap(setFields().at(1));
    await tester.pump();
    expect(find.byTooltip('Another set of Push-up'), findsNothing);
    await tester.enterText(setFields().at(1), '99');
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Delete set 2'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    // Set 2 is gone; what was typed was not saved anywhere.
    expect(
      currentLog().setsOn(todayDate, ids['Push-up']!).map((s) => s.value),
      [10, 6],
    );
    expect(find.text('Set deleted.'), findsOneWidget);
    expect(find.byTooltip('Another set of Push-up'), findsOneWidget);
  });

  testWidgets('a field from + pressed by mistake goes away when left '
      'empty', (tester) async {
    final ids = await setUpExercises(
      tester,
      ['Push-up'],
      todaysSets: {
        'Push-up': [10],
      },
    );
    await tester.tap(find.byTooltip('Another set of Push-up'));
    await tester.pump();
    expect(setFields(), findsNWidgets(2));
    // The new field has the cursor, ready to type.
    expect(
      tester.widget<TextField>(setFields().last).focusNode!.hasFocus,
      isTrue,
    );
    await typeAndLeave(tester, setFields().last, '');
    expect(setFields(), findsOneWidget);
    expect(currentLog().setsOn(todayDate, ids['Push-up']!), hasLength(1));
  });

  testWidgets('an exercise\'s name opens its form directly', (tester) async {
    await setUpExercises(tester, ['Push-up']);
    await showOthers(tester);
    await tester.tap(find.text('Push-up'));
    await tester.pumpAndSettle();
    expect(find.text('Reps per set'), findsOneWidget);
    expect(find.text('Delete exercise'), findsOneWidget);
  });

  testWidgets('"With weight" in the form is saved with the exercise', (
    tester,
  ) async {
    final ids = await setUpExercises(
      tester,
      ['Squat'],
      screen: (ids) => ExerciseFormScreen(
        appState: appState,
        exercise: currentLog().exercises[ids['Squat']],
      ),
    );
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isFalse,
    );
    await tester.tap(find.text('With weight'));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(currentLog().exercises[ids['Squat']]!.withWeight, isTrue);
  });

  testWidgets('a long name is not cut short; its links are one button', (
    tester,
  ) async {
    const name = 'Single-leg Romanian deadlift with a pause';
    await setUpExercises(tester, [name]);
    await tester.runAsync(() async {
      final exercise = currentLog().activeExercises.single;
      await ExerciseActions(appState).changeExercise(
        exercise,
        name: exercise.name,
        measuredIn: exercise.measuredIn,
        description:
            'Form: https://example.com/guide and https://example.org/video',
      );
    });
    await tester.pumpAndSettle();
    await showOthers(tester);
    final text = tester.widget<Text>(find.text(name));
    expect(text.maxLines, 2);
    // The links are one small button by the name, without going into
    // the exercise's form: with two, it opens a menu of both.
    await tester.tap(find.byTooltip('2 links'));
    await tester.pumpAndSettle();
    expect(find.text('example.com/guide'), findsOneWidget);
    expect(find.text('example.org/video'), findsOneWidget);
  });

  testWidgets('missing steps say so', (tester) async {
    await setUpExercises(tester, []);
    // An empty field alone could read as nothing to do.
    expect(find.text('Not logged yet'), findsOneWidget);
  });

  testWidgets('the form lists the description\'s links', (tester) async {
    await setUpExercises(
      tester,
      [],
      screen: (_) => ExerciseFormScreen(appState: appState),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Description'),
      'Watch https://example.com/how-to first.',
    );
    await tester.pump();
    expect(find.text('example.com/how-to'), findsOneWidget);
  });

  group('builder', () {
    testWidgets('a new exercise with its goal, all on one screen', (
      tester,
    ) async {
      await setUpExercises(
        tester,
        [],
        screen: (_) => ExerciseFormScreen(appState: appState),
      );

      // Everything is there from the start.
      for (final label in [
        'Name',
        'Description',
        'Unit',
        'Sets',
        'Reps per set',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);
      // Save needs a name.
      final save = find.widgetWithText(FilledButton, 'Save');
      expect(tester.widget<FilledButton>(save).onPressed, isNull);

      await tester.enterText(find.byType(TextField).first, 'Plank');
      await tester.tap(find.text('Seconds'));
      await tester.tap(find.text('Sat'));
      await tester.tap(find.text('Sun'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(3), '60');
      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      final log = currentLog();
      final plank = log.activeExercises.single;
      expect(plank.measuredIn, MeasuredIn.seconds);
      final goal = log.goalOn(plank.id, todayDate)!;
      expect(goal.days, [6, 7]);
      expect((goal.sets, goal.value), (3, 60));
    });

    testWidgets('an exercise with sets can be deleted; its sets stay', (
      tester,
    ) async {
      final ids = await setUpExercises(
        tester,
        ['Push-up'],
        todaysSets: {
          'Push-up': [10],
        },
        screen: (ids) => const SizedBox(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ExerciseFormScreen(
            appState: appState,
            exercise: currentLog().exercises[ids['Push-up']]!,
          ),
        ),
      );
      expect(find.text('Archive'), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.text('Delete exercise'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      final log = currentLog();
      expect(log.exercises[ids['Push-up']]!.isDeleted, isTrue);
      expect(log.setsOn(todayDate, ids['Push-up']!), hasLength(1));
    });
  });

  testWidgets('the list shows goals and days, and deletes', (tester) async {
    final ids = await setUpExercises(
      tester,
      ['Push-up', 'Squat'],
      goals: {
        'Push-up': (days: [1], sets: 3, value: 20),
      },
      screen: (_) => ExerciseListScreen(appState: appState),
    );
    await tester.pump();

    expect(find.text('3 × 20 reps'), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Delete Squat'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(currentLog().exercises[ids['Squat']]!.isDeleted, isTrue);
    expect(find.text('Squat'), findsNothing);
    expect(find.text('Deleted Squat.'), findsOneWidget);
  });

  testWidgets('steps come first on the tracker', (tester) async {
    await setUpExercises(tester, ['Push-up']);
    await showOthers(tester);
    final steps = tester.getTopLeft(find.text('Steps').first).dy;
    final exercises = tester.getTopLeft(find.text('Push-up')).dy;
    expect(steps, lessThan(exercises));
  });

  testWidgets('a ghost is saved only when accepted with Done', (tester) async {
    final ids = await setUpExercises(
      tester,
      ['Lunge'],
      goals: {
        'Lunge': (days: [todayWeekday], sets: 2, value: 12),
      },
    );
    List<ExerciseSet> sets() => currentLog().setsOn(todayDate, ids['Lunge']!);

    // Pressed, the field takes the ghost; left, it puts nothing in.
    await tester.tap(setFields().first);
    await tester.pump();
    expect(tester.widget<TextField>(setFields().first).controller!.text, '12');
    await tester.runAsync(() async {
      FocusManager.instance.primaryFocus?.unfocus();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(sets(), isEmpty);
    expect(tester.widget<TextField>(setFields().first).controller!.text, '');

    // Pressed, then Next on the keyboard: the ghost is the set.
    await tester.tap(setFields().first);
    await tester.pump();
    await tester.runAsync(() async {
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(sets().map((set) => set.value), [12]);
  });

  test('last time is the last earlier day with sets', () {
    final log = ExerciseLog.fromEvents(const []);
    expect(log.lastSessionBefore('missing', todayDate), isEmpty);
  });

  testWidgets('the ghosts are last time\'s sets, else the goal', (
    tester,
  ) async {
    final ids = await setUpExercises(
      tester,
      ['Lunge'],
      goals: {
        'Lunge': (days: [1, 2, 3, 4, 5, 6, 7], sets: 3, value: 12),
      },
    );
    final yesterday = formatDate(addDays(today(), -1));
    final weekAgo = formatDate(addDays(today(), -7));
    await tester.runAsync(() async {
      final actions = ExerciseActions(appState);
      final lunge = currentLog().exercises[ids['Lunge']]!;
      for (final (number, value) in [(1, 9), (2, 9), (3, 9)]) {
        await actions.recordSet(
          date: weekAgo,
          exercise: lunge,
          setNumber: number,
          value: value,
        );
      }
      for (final (number, value) in [(1, 14), (2, 13)]) {
        await actions.recordSet(
          date: yesterday,
          exercise: lunge,
          setNumber: number,
          value: value,
        );
      }
    });
    await tester.pumpAndSettle();

    final hints = tester
        .widgetList<TextField>(setFields())
        .map((field) => field.decoration!.hintText);
    expect(hints, ['14', '13', '12']);
  });
}
