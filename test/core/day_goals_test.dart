// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the goals of a full day: each module's goals, the thin bar
/// on Home, its gold finish, and the Day goals screen.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/clock_time.dart';
import 'package:zutsumi/core/dates.dart';
import 'package:zutsumi/core/day_goal.dart';
import 'package:zutsumi/core/day_goals_screen.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/core/widgets/day_goals_bar.dart';
import 'package:zutsumi/core/widgets/info_tile.dart';
import 'package:zutsumi/main.dart';
import 'package:zutsumi/modules/body/body_actions.dart';
import 'package:zutsumi/modules/exercise/day_goals.dart';
import 'package:zutsumi/modules/exercise/exercise.dart';
import 'package:zutsumi/modules/exercise/exercise_actions.dart';
import 'package:zutsumi/modules/exercise/exercise_goal.dart';
import 'package:zutsumi/modules/exercise/exercise_log.dart';
import 'package:zutsumi/modules/exercise/exercise_module.dart';
import 'package:zutsumi/modules/food/food_actions.dart';
import 'package:zutsumi/modules/food/food_module.dart';
import 'package:zutsumi/modules/food/nutrients.dart';
import 'package:zutsumi/modules/habits/habit_actions.dart';
import 'package:zutsumi/modules/habits/habits_module.dart';
import 'package:zutsumi/modules/sleep/sleep_actions.dart';
import 'package:zutsumi/modules/sleep/sleep_goal.dart';
import 'package:zutsumi/modules/sleep/sleep_moment.dart';
import 'package:zutsumi/modules/sleep/sleep_module.dart';
import 'package:material_ui/material_ui.dart';

/// A Monday, the day the goals are looked at.
final DateTime monday = DateTime(2026, 11, 16);
const String mondayDate = '2026-11-16';

/// The day the goals are set, before [monday].
const String goalDate = '2026-11-01';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;

  AppState makeAppState() => AppState(
    settingsFile: SettingsFile(settingsFolder.path),
    isAndroid: false,
    defaultDeviceName: 'my-desktop',
  );

  setUp(() async {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
    appState = makeAppState();
    await appState.load();
    await appState.chooseLinuxDataFolder(dataFolder.path);
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  /// The last line of this device's event file, as JSON.
  Map<String, Object?> lastWrittenEvent() {
    final file = File('${dataFolder.path}/events/events.jsonl');
    return jsonDecode(file.readAsLinesSync().last) as Map<String, Object?>;
  }

  Future<void> eat(double kcal) => FoodActions(appState).recordQuickEntry(
    date: mondayDate,
    time: null,
    name: 'Snack',
    nutrients: Nutrients({energyKey: kcal}),
  );

  group('Food', () {
    test('does not count without a calorie limit', () async {
      await eat(500);
      final goal = const FoodModule().dayGoals(appState, monday).single;
      expect(goal.counts, isFalse);
    });

    test('is met at or under the limit, and lost over it', () async {
      await BodyActions(appState)
          .setEnergyTarget(date: goalDate, energyKcal: 2000);
      await eat(1500);
      var goal = const FoodModule().dayGoals(appState, monday).single;
      expect(goal.isMet, isTrue);
      expect(goal.status, '1,500 of 2,000 kcal');

      await eat(600);
      goal = const FoodModule().dayGoals(appState, monday).single;
      expect(goal.counts, isTrue);
      expect(goal.isMet, isFalse);
    });
  });

  group('Habits', () {
    test('every habit due done', () async {
      final actions = HabitActions(appState);
      final read = await actions.createHabit('Read 10 pages');
      final walk = await actions.createHabit('Walk');
      // Made today, so marked earlier to count on Monday (a habit counts
      // from the day it was made or first marked).
      await actions.recordDay(walk.id, goalDate, done: false);
      await actions.recordDay(read.id, mondayDate, done: true);
      var goal = const HabitsModule().dayGoals(appState, monday).single;
      expect(goal.progress, 0.5);
      expect(goal.status, '1 of 2');

      await actions.recordDay(walk.id, mondayDate, done: true);
      goal = const HabitsModule().dayGoals(appState, monday).single;
      expect(goal.isMet, isTrue);
    });

    test('a habit made today does not count on the days before', () async {
      final actions = HabitActions(appState);
      final old = await actions.createHabit('Read 10 pages');
      await actions.recordDay(old.id, mondayDate, done: true);
      // Made today, never marked: Monday stays full.
      await actions.createHabit('Stretch');
      final goal = const HabitsModule().dayGoals(appState, monday).single;
      expect(goal.status, '1 of 1');
      expect(goal.isMet, isTrue);
    });

    test('do not count without habits', () {
      final goal = const HabitsModule().dayGoals(appState, monday).single;
      expect(goal.counts, isFalse);
    });
  });

  group('Exercise', () {
    late ExerciseActions actions;
    late Exercise squat;

    setUp(() async {
      actions = ExerciseActions(appState);
      final created = await actions.createExercise(
        name: 'Squat',
        measuredIn: MeasuredIn.reps,
      );
      squat = ExerciseLog.of(appState).exercises[created.id]!;
    });

    DayGoal exerciseGoal() =>
        const ExerciseModule().dayGoals(appState, monday).first;

    Future<void> logSet(int setNumber, int reps) => actions.recordSet(
      date: mondayDate,
      exercise: squat,
      setNumber: setNumber,
      value: reps,
    );

    test('by default, every planned set at the goal counts', () async {
      // Nothing planned: exercise does not count.
      expect(exerciseGoal().counts, isFalse);

      await actions.setGoal(
        exerciseId: squat.id,
        date: goalDate,
        goal: ExerciseGoal(
          days: [DateTime.monday],
          sets: 2,
          value: 20,
          measuredIn: MeasuredIn.reps,
        ),
      );
      await logSet(1, 20);
      // A set short of the goal's reps does not count.
      await logSet(2, 15);
      expect(exerciseGoal().progress, 0.5);
      expect(exerciseGoal().status, '1 of 2 sets');

      await logSet(3, 20);
      expect(exerciseGoal().isMet, isTrue);
    });

    test('"at least 1 set" counts any set, planned or not', () async {
      await actions.setDayGoal(
        date: goalDate,
        rule: ExerciseDayRule.atLeast,
        sets: 1,
      );
      expect(lastWrittenEvent()['data'], {
        'date': goalDate,
        'rule': 'at_least',
        'sets': 1,
      });
      expect(exerciseGoal().progress, 0);

      await logSet(1, 3);
      expect(exerciseGoal().isMet, isTrue);
      expect(exerciseGoal().status, '1 of 1 set');
    });

    test('Off leaves exercise out of the day', () async {
      await actions.setDayGoal(date: goalDate, rule: null);
      expect(lastWrittenEvent()['data'], {'date': goalDate});
      expect(exerciseGoal().counts, isFalse);
    });

    test('a new rule does not change the days before it', () async {
      await actions.setDayGoal(
        date: '2026-11-20',
        rule: ExerciseDayRule.atLeast,
        sets: 1,
      );
      final log = ExerciseLog.of(appState);
      expect(log.dayGoalOn(mondayDate).rule, ExerciseDayRule.allPlanned);
      expect(log.dayGoalOn('2026-11-20').rule, ExerciseDayRule.atLeast);
    });

    test('steps count once a goal is set', () async {
      DayGoal stepsGoal() =>
          const ExerciseModule().dayGoals(appState, monday).last;
      expect(stepsGoal().counts, isFalse);

      await actions.setStepsGoal(date: goalDate, steps: 8000);
      expect(lastWrittenEvent()['data'], {'date': goalDate, 'steps': 8000});
      expect(stepsGoal().progress, 0);

      await actions.saveSteps(date: mondayDate, steps: 6000, existing: null);
      expect(stepsGoal().progress, 0.75);
      expect(stepsGoal().status, '6,000 of 8,000');

      // Removed: no longer counts.
      await actions.setStepsGoal(date: mondayDate, steps: null);
      expect(stepsGoal().counts, isFalse);
    });
  });

  group('Sleep', () {
    DayGoal sleepGoal() =>
        const SleepModule().dayGoals(appState, monday).single;

    Future<void> sleep(DateTime bedtime, DateTime wakeUp) async {
      final actions = SleepActions(appState);
      await actions.recordMoment(
        kind: MomentKind.fellAsleep,
        day: addDays(monday, -1),
        at: bedtime,
      );
      await actions.recordMoment(
        kind: MomentKind.wokeUp,
        day: monday,
        at: wakeUp,
      );
    }

    test('asleep by and up by, each half the goal', () async {
      expect(sleepGoal().counts, isFalse);
      await SleepActions(appState).setGoal(
        date: goalDate,
        asleepBy: const ClockTime(23, 0),
        upBy: const ClockTime(7, 0),
      );
      expect(lastWrittenEvent()['data'], {
        'date': goalDate,
        'asleep_by': '23:00',
        'up_by': '07:00',
      });
      // Not logged is not met.
      expect(sleepGoal().progress, 0);

      // Asleep after midnight is late; up at 06:30 is on time.
      await sleep(DateTime(2026, 11, 16, 0, 30), DateTime(2026, 11, 16, 6, 30));
      expect(sleepGoal().progress, 0.5);
      expect(sleepGoal().status, '00:30 to 06:30');
    });

    test('a bedtime before midnight is on time', () async {
      await SleepActions(
        appState,
      ).setGoal(date: goalDate, asleepBy: const ClockTime(23, 0), upBy: null);
      await sleep(
        DateTime(2026, 11, 15, 22, 45),
        DateTime(2026, 11, 16, 7, 30),
      );
      expect(sleepGoal().isMet, isTrue);
    });

    test('the day starts at 05:00 when comparing times', () {
      const eleven = ClockTime(23, 0);
      expect(isNoLaterThan(const ClockTime(22, 0), eleven), isTrue);
      expect(isNoLaterThan(const ClockTime(1, 0), eleven), isFalse);
      expect(
        isNoLaterThan(const ClockTime(6, 0), const ClockTime(7, 0)),
        isTrue,
      );
    });
  });

  group('A full day', () {
    DayGoal goal(double? progress) =>
        DayGoal(title: 'Goal', icon: const SizedBox(), progress: progress);

    test('needs every goal that counts met, and at least one', () {
      expect(isFullDay([]), isFalse);
      expect(isFullDay([goal(null)]), isFalse);
      expect(isFullDay([goal(1), goal(null)]), isTrue);
      expect(isFullDay([goal(1), goal(0.5)]), isFalse);
    });
  });

  group('Home', () {
    Future<AppState> startApp(
      WidgetTester tester,
      Future<void> Function(AppState appState) before,
    ) async {
      // Tall enough that every card shows without scrolling.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = makeAppState();
      await tester.runAsync(() async {
        await state.load();
        await state.chooseLinuxDataFolder(dataFolder.path);
        await before(state);
      });
      await tester.pumpWidget(ZutsumiApp(appState: state));
      await tester.pumpAndSettle();
      return state;
    }

    /// The accent of the tiles on Home.
    Color homeAccent(WidgetTester tester) => Theme.of(
      tester.element(
        find.descendant(
          of: find.byType(HomeTileCard),
          matching: find.text('Habits'),
        ),
      ),
    ).colorScheme.primary;

    testWidgets('turns gold once every goal is met', (tester) async {
      final semantics = tester.ensureSemantics();
      final todayDate = formatDate(today());
      late String habitId;
      final state = await startApp(tester, (state) async {
        final habit = await HabitActions(state).createHabit('Read 10 pages');
        habitId = habit.id;
      });
      expect(find.byType(DayGoalsBar), findsOneWidget);
      final before = homeAccent(tester);

      await tester.runAsync(
        () => HabitActions(state).recordDay(habitId, todayDate, done: true),
      );
      await tester.pumpAndSettle();
      expect(homeAccent(tester), isNot(before));
      expect(
        tester.getSemantics(find.byType(DayGoalsBar)).label,
        'Day goals, all 1 met',
      );
      semantics.dispose();
    });

    testWidgets('the bar opens the Day goals screen', (tester) async {
      await startApp(tester, (_) async {});
      await tester.tap(find.byType(DayGoalsBar));
      await tester.pumpAndSettle();

      expect(find.byType(DayGoalsScreen), findsOneWidget);
      for (final title in ['Food', 'Habits', 'Exercise', 'Steps', 'Sleep']) {
        expect(find.text(title), findsOneWidget);
      }
    });

    testWidgets('a steps goal typed on Day goals is saved', (tester) async {
      final state = await startApp(tester, (_) async {});
      await tester.tap(find.byType(DayGoalsBar));
      await tester.pumpAndSettle();

      final field = find.widgetWithText(TextField, 'Steps a day');
      await tester.enterText(field, '8000');
      await tester.runAsync(() async {
        FocusManager.instance.primaryFocus?.unfocus();
        // Let the save reach the file.
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();

      final log = ExerciseLog.of(state);
      expect(log.stepsGoalOn(formatDate(today())), 8000);
    });
  });
}
