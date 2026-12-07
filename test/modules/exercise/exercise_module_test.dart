// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for the exercise module, from saving events to reading the log
/// back, with real files in temporary folders.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/module.dart';
import 'package:zutsumi/core/app_state.dart';
import 'package:zutsumi/core/storage/settings_file.dart';
import 'package:zutsumi/modules/exercise/exercise.dart';
import 'package:zutsumi/modules/exercise/exercise_actions.dart';
import 'package:zutsumi/modules/exercise/exercise_charts.dart';
import 'package:zutsumi/modules/exercise/exercise_goal.dart';
import 'package:zutsumi/modules/exercise/exercise_set.dart';
import 'package:zutsumi/modules/exercise/exercise_log.dart';
import 'package:zutsumi/modules/exercise/exercise_module.dart';
import 'package:zutsumi/core/dates.dart';

const String day1 = '2026-11-16';
const String day2 = '2026-11-17';

void main() {
  late Directory settingsFolder;
  late Directory dataFolder;
  late AppState appState;
  late ExerciseActions actions;

  ExerciseLog currentLog() => ExerciseLog.fromEvents(appState.eventLog!.events);

  /// Reads the log again from the files on disk.
  Future<ExerciseLog> logFromDisk() async {
    await appState.reloadEvents();
    return currentLog();
  }

  Future<Exercise> createExercise(String name, MeasuredIn measuredIn) async {
    final event = await actions.createExercise(
      name: name,
      measuredIn: measuredIn,
    );
    return currentLog().exercises[event.id]!;
  }

  Future<void> addSets(
    Exercise exercise,
    String date,
    int value,
    int setCount,
  ) async {
    final setsSoFar = currentLog().setsOn(date, exercise.id).length;
    for (var count = 1; count <= setCount; count++) {
      await actions.recordSet(
        date: date,
        exercise: exercise,
        setNumber: setsSoFar + count,
        value: value,
      );
    }
  }

  /// The last line of this device's event file, as JSON.
  Map<String, Object?> lastWrittenEvent() {
    final file = File('${dataFolder.path}/events/events.jsonl');
    return jsonDecode(file.readAsLinesSync().last) as Map<String, Object?>;
  }

  setUp(() async {
    settingsFolder = Directory.systemTemp.createTempSync('zutsumi_settings_');
    dataFolder = Directory.systemTemp.createTempSync('zutsumi_data_');
    appState = AppState(
      settingsFile: SettingsFile(settingsFolder.path),
      isAndroid: false,
      defaultDeviceName: 'my-desktop',
    );
    await appState.load();
    await appState.chooseLinuxDataFolder(dataFolder.path);
    actions = ExerciseActions(appState);
  });

  tearDown(() {
    settingsFolder.deleteSync(recursive: true);
    dataFolder.deleteSync(recursive: true);
  });

  test('a new exercise is saved with a trimmed name', () async {
    final exercise = await createExercise(' Push-up ', MeasuredIn.reps);

    final saved = (await logFromDisk()).exercises[exercise.id]!;
    expect(saved.name, 'Push-up');
    expect(saved.measuredIn, MeasuredIn.reps);
  });

  test('"2 sets of 20" adds two numbered sets', () async {
    final pushUp = await createExercise('Push-up', MeasuredIn.reps);
    await addSets(pushUp, day1, 20, 2);

    final sets = (await logFromDisk()).setsOn(day1, pushUp.id);
    expect(sets.map((set) => set.value), [20, 20]);
    expect(sets.map((set) => set.setNumber), [1, 2]);
  });

  test('"10, then 5" keeps counting the day\'s sets', () async {
    final pushUp = await createExercise('Push-up', MeasuredIn.reps);
    await addSets(pushUp, day1, 10, 1);
    await addSets(pushUp, day1, 5, 1);
    await addSets(pushUp, day2, 12, 1);

    final log = await logFromDisk();
    final day1Sets = log.setsOn(day1, pushUp.id);
    expect(day1Sets.map((set) => set.value), [10, 5]);
    expect(day1Sets.map((set) => set.setNumber), [1, 2]);
    expect(log.setsOn(day2, pushUp.id).single.setNumber, 1);
  });

  test('a set is written exactly as the data format says', () async {
    final pushUp = await createExercise('Push-up', MeasuredIn.reps);
    await addSets(pushUp, day1, 9, 1);

    final event = lastWrittenEvent();
    expect(event['module'], 'exercise');
    expect(event['type'], 'set_recorded');
    expect(event['data'], {
      'exercise_id': pushUp.id,
      'date': day1,
      'set_number': 1,
      'reps': 9,
    });
  });

  test('seconds-based exercises write seconds', () async {
    final plank = await createExercise('Plank', MeasuredIn.seconds);
    await addSets(plank, day1, 45, 1);

    expect((lastWrittenEvent()['data'] as Map<String, Object?>)['seconds'], 45);
    expect((await logFromDisk()).setsOn(day1, plank.id).single.value, 45);
  });

  test('changing and deleting a set', () async {
    final pullUp = await createExercise('Pull-up', MeasuredIn.reps);
    await addSets(pullUp, day1, 5, 1);
    final set = currentLog().setsOn(day1, pullUp.id).single;

    await actions.setValue(set, 6);
    expect((await logFromDisk()).setsOn(day1, pullUp.id).single.value, 6);
    expect(lastWrittenEvent()['data'], {
      'target_id': set.id,
      'changes': {'reps': 6},
    });

    await actions.deleteSet(set.id);
    expect((await logFromDisk()).setsOn(day1, pullUp.id), isEmpty);
    await actions.restoreSet(set.id);
    expect((await logFromDisk()).setsOn(day1, pullUp.id), hasLength(1));
  });

  test('changing and deleting an exercise', () async {
    final pushUp = await createExercise('Push-up', MeasuredIn.reps);
    await addSets(pushUp, day1, 10, 1);

    // Nothing changed: nothing written.
    expect(
      await actions.changeExercise(
        pushUp,
        name: 'Push-up',
        measuredIn: MeasuredIn.reps,
        description: '',
      ),
      isNull,
    );
    await actions.changeExercise(
      pushUp,
      name: 'Knee push-up',
      measuredIn: MeasuredIn.reps,
      description: '  Knees on a mat  ',
    );
    // Only the fields that changed are written.
    expect(lastWrittenEvent()['data'], {
      'target_id': pushUp.id,
      'changes': {'name': 'Knee push-up', 'description': 'Knees on a mat'},
    });
    final renamed = (await logFromDisk()).exercises[pushUp.id]!;
    expect(renamed.name, 'Knee push-up');
    expect(renamed.description, 'Knees on a mat');

    await actions.deleteExercise(pushUp.id);
    final log = await logFromDisk();
    expect(log.activeExercises, isEmpty);
    expect(log.setsOn(day1, pushUp.id), hasLength(1));
  });

  test('a goal is saved from its day on and never changes past days', () async {
    final lunge = await createExercise('Lunge', MeasuredIn.reps);
    await actions.setGoal(
      exerciseId: lunge.id,
      date: day2,
      goal: ExerciseGoal(
        days: [1],
        sets: 3,
        value: 20,
        measuredIn: MeasuredIn.reps,
      ),
    );
    expect(lastWrittenEvent()['type'], 'goal_recorded');
    expect(lastWrittenEvent()['data'], {
      'exercise_id': lunge.id,
      'date': day2,
      'days': [1],
      'sets': 3,
      'reps': 20,
    });

    var log = await logFromDisk();
    expect(log.goalOn(lunge.id, day1), isNull);
    expect(log.goalOn(lunge.id, day2)!.value, 20);
    expect(log.goalOn(lunge.id, '2027-01-01')!.sets, 3);

    // A new goal from a later day leaves the days before it alone.
    await actions.setGoal(
      exerciseId: lunge.id,
      date: '2026-12-01',
      goal: ExerciseGoal(
        days: [1, 6],
        sets: 3,
        value: 25,
        measuredIn: MeasuredIn.reps,
      ),
    );
    log = await logFromDisk();
    expect(log.goalOn(lunge.id, day2)!.value, 20);
    expect(log.goalOn(lunge.id, '2026-12-01')!.days, [1, 6]);

    // Removing it writes a goal without days.
    await actions.setGoal(exerciseId: lunge.id, date: '2027-01-01', goal: null);
    expect(lastWrittenEvent()['data'], {
      'exercise_id': lunge.id,
      'date': '2027-01-01',
    });
    log = await logFromDisk();
    expect(log.goalOn(lunge.id, '2027-01-01'), isNull);
    expect(log.goalOn(lunge.id, '2026-12-31')!.value, 25);
  });

  test('a goal in seconds is stored as seconds', () async {
    final plank = await createExercise('Plank', MeasuredIn.seconds);
    await actions.setGoal(
      exerciseId: plank.id,
      date: day1,
      goal: ExerciseGoal(
        days: [7, 6, 6],
        sets: 3,
        value: 60,
        measuredIn: MeasuredIn.seconds,
      ),
    );
    final data = lastWrittenEvent()['data'] as Map<String, Object?>;
    // Days in order, each once.
    expect(data['days'], [6, 7]);
    expect(data['seconds'], 60);
    expect(data.containsKey('reps'), isFalse);
  });

  test('a goal that is not valid is counted and skipped', () async {
    final squat = await createExercise('Squat', MeasuredIn.reps);
    for (final bad in [
      {
        'days': [0],
        'sets': 3,
        'reps': 10,
      },
      {
        'days': [1],
        'sets': 3,
        'reps': 0,
      },
      {
        'days': [1],
        'sets': 0,
        'reps': 10,
      },
      {
        'days': [1],
        'sets': 3,
      },
    ]) {
      await appState.writeEvent(
        module: 'exercise',
        type: 'goal_recorded',
        data: {'exercise_id': squat.id, 'date': day1, ...bad},
      );
    }
    final log = await logFromDisk();
    expect(log.goalOn(squat.id, day1), isNull);
    expect(log.invalidCount, 4);
  });

  test('sets reaching the goal are counted; bigger sets do not make up '
      'for missing ones', () {
    final goal = ExerciseGoal(
      days: [1],
      sets: 3,
      value: 20,
      measuredIn: MeasuredIn.reps,
    );
    ExerciseSet set(int value) => ExerciseSet(
      id: 'set-$value',
      exerciseId: 'push-up',
      date: day1,
      setNumber: 1,
      value: value,
      measuredIn: MeasuredIn.reps,
      time: null,
      weightKg: null,
      repsInReserve: null,
      note: null,
      isDeleted: false,
      loggedAtUtc: DateTime.utc(2026),
    );
    // Two sets of 30 are two sets reaching 20, not three.
    expect(goal.setsReached([set(30), set(30)]), 2);
    expect(goal.setsReached([set(20), set(19), set(20), set(20)]), 3);
    expect(goal.describe(), '3 × 20 reps');
    expect(goal.isPlannedOn(DateTime(2026, 11, 30)), isTrue); // a Monday
    expect(goal.isPlannedOn(DateTime(2026, 12, 6)), isFalse); // a Sunday
  });

  test('deleting an exercise keeps its sets and goals', () async {
    final squat = await createExercise('Squat', MeasuredIn.reps);
    await addSets(squat, day1, 20, 1);
    await actions.setGoal(
      exerciseId: squat.id,
      date: day1,
      goal: ExerciseGoal(
        days: const [1],
        sets: 3,
        value: 20,
        measuredIn: MeasuredIn.reps,
      ),
    );
    await actions.deleteExercise(squat.id);
    final log = await logFromDisk();
    expect(log.activeExercises, isEmpty);
    expect(log.setsOn(day1, squat.id), hasLength(1));
    expect(log.goalOn(squat.id, day1), isNotNull);
    // Still charted, marked as deleted.
    final charts = exerciseCharts(appState).map((chart) => chart.title);
    expect(charts, isNot(contains('Squat (deleted)')));
    await addSets(log.exercises[squat.id]!, day2, 22, 1);
    expect(
      exerciseCharts(appState).map((chart) => chart.title),
      contains('Squat (deleted)'),
    );
  });

  test('a goal can be planned on no day', () async {
    final hang = await createExercise('Dead hang', MeasuredIn.seconds);
    await actions.setGoal(
      exerciseId: hang.id,
      date: day1,
      goal: ExerciseGoal(
        days: const [],
        sets: 2,
        value: 30,
        measuredIn: MeasuredIn.seconds,
      ),
    );
    expect(lastWrittenEvent()['data'], {
      'exercise_id': hang.id,
      'date': day1,
      'days': <int>[],
      'sets': 2,
      'seconds': 30,
    });
    final goal = (await logFromDisk()).goalOn(hang.id, day1)!;
    expect(goal.days, isEmpty);
    expect(goal.isPlannedOn(DateTime(2026, 11, 30)), isFalse);
    expect(goal.describe(), '2 × 30 s');
  });

  test(
    'changing the unit keeps old sets and goals in their own unit',
    () async {
      final hold = await createExercise('Hollow hold', MeasuredIn.reps);
      await addSets(hold, day1, 10, 1);
      await actions.setGoal(
        exerciseId: hold.id,
        date: day1,
        goal: ExerciseGoal(
          days: [1],
          sets: 3,
          value: 10,
          measuredIn: MeasuredIn.reps,
        ),
      );
      await actions.changeExercise(
        hold,
        name: 'Hollow hold',
        measuredIn: MeasuredIn.seconds,
        description: '',
      );
      var log = await logFromDisk();
      final changed = log.exercises[hold.id]!;
      expect(changed.measuredIn, MeasuredIn.seconds);
      await actions.recordSet(
        date: day2,
        exercise: changed,
        setNumber: 1,
        value: 30,
      );
      log = await logFromDisk();
      final old = log.setsOn(day1, hold.id).single;
      expect((old.value, old.measuredIn), (10, MeasuredIn.reps));
      expect(log.setsOn(day2, hold.id).single.measuredIn, MeasuredIn.seconds);
      expect(log.goalOn(hold.id, day2)!.measuredIn, MeasuredIn.reps);

      // Changing the old set keeps its field: reps, never seconds.
      await actions.setValue(old, 11);
      final data = lastWrittenEvent()['data'] as Map<String, Object?>;
      expect(data['changes'], {'reps': 11});
      // A set in another unit never counts toward the goal.
      final goal = ExerciseGoal(
        days: [1],
        sets: 1,
        value: 10,
        measuredIn: MeasuredIn.seconds,
      );
      expect(goal.setsReached([old]), 0);
    },
  );

  test('goal days are described in short', () {
    String days(List<int> numbers) => ExerciseGoal(
      days: numbers,
      sets: 1,
      value: 1,
      measuredIn: MeasuredIn.reps,
    ).describeDays();
    expect(days([1]), 'Mon');
    expect(days([1, 3, 5]), 'Mon, Wed, Fri');
    expect(days([6, 7]), 'Weekends');
    expect(days([1, 2, 3, 4, 5]), 'Weekdays');
    expect(days([1, 2, 3, 4, 5, 6, 7]), 'Every day');
  });

  test('exercises are listed in the order they were created', () async {
    await createExercise('Squat', MeasuredIn.reps);
    await createExercise('Plank', MeasuredIn.seconds);
    await createExercise('Dip', MeasuredIn.reps);

    final names = currentLog().activeExercises.map((exercise) => exercise.name);
    expect(names, ['Squat', 'Plank', 'Dip']);
  });

  test('unknown event types and fields are ignored', () async {
    // Events a newer version or another tool might write.
    final exercise = await createExercise('Box squat', MeasuredIn.reps);
    await appState.writeEvent(
      module: 'exercise',
      type: 'routine_created',
      data: {'name': 'Leg day'},
    );
    await appState.writeEvent(
      module: 'exercise',
      type: 'set_recorded',
      data: {
        'exercise_id': exercise.id,
        'date': day1,
        'set_number': 1,
        'reps': 8,
        'tempo': '3-1-1',
      },
    );

    final log = await logFromDisk();
    expect(log.invalidCount, 0);
    expect(log.activeExercises.single.name, 'Box squat');
    expect(log.setsOn(day1, exercise.id).single.value, 8);
  });

  test('invalid exercise data from other tools is counted', () async {
    await appState.writeEvent(
      module: 'exercise',
      type: 'exercise_created',
      data: {'name': 'No unit'},
    );
    await appState.writeEvent(
      module: 'exercise',
      type: 'set_recorded',
      data: {'exercise_id': 'x', 'date': day1, 'set_number': 1},
    );

    final log = await logFromDisk();
    expect(log.invalidCount, 2);
    expect(log.exercises, isEmpty);
  });

  test('steps: one count per day, changed in place', () async {
    await actions.saveSteps(date: day1, steps: 6000, existing: null);
    var log = await logFromDisk();
    await actions.saveSteps(
      date: day1,
      steps: 6500,
      existing: log.stepsOn(day1),
    );

    log = await logFromDisk();
    expect(log.steps.length, 1);
    expect(log.stepsOn(day1)!.steps, 6500);
    expect(log.stepsOn('2026-01-01'), isNull);

    const module = ExerciseModule();
    final now = DateTime.parse('${day1}T20:00:00');
    final tile = module.homeTile(appState, currentDay(now), now);
    expect(
      tile.rows.map((row) => '${row.label} ${row.value}'),
      contains('Steps 6,500'),
    );
    final row = module.weekRows(appState, currentDay(now)).single;
    expect(row.label, 'Steps (k)');
    expect(row.cells.last, '6.5');
  });

  test('home tile: sets of the plan, exercises done, steps', () async {
    const module = ExerciseModule();
    // A Wednesday evening.
    final now = DateTime(2026, 11, 18, 20);
    final day = currentDay(now);
    expect(
      describeTile(module.homeTile(appState, day, now)),
      '– No sets yet | Nothing planned today, Last workout none yet, '
      'Steps –',
    );

    final pushUp = await createExercise('Push-up', MeasuredIn.reps);
    final plank = await createExercise('Plank', MeasuredIn.seconds);
    await addSets(pushUp, '2026-11-16', 15, 1);
    await actions.saveSteps(date: '2026-11-16', steps: 8000, existing: null);
    expect(
      describeTile(module.homeTile(appState, day, now)),
      '– No sets yet | Nothing planned today, Last workout 2 days ago, '
      'Steps –',
    );

    // Sets without a plan: how many, and of how many exercises.
    await addSets(pushUp, '2026-11-18', 20, 1);
    await addSets(plank, '2026-11-18', 41, 1);
    await actions.saveSteps(date: '2026-11-18', steps: 10500, existing: null);
    expect(
      describeTile(module.homeTile(appState, day, now)),
      '2 sets | Nothing planned, Exercises done 2, Steps 10,500',
    );

    // Push-ups planned on Wednesdays, 3 × 20: one of three sets done.
    await actions.setGoal(
      exerciseId: pushUp.id,
      date: '2026-11-18',
      goal: ExerciseGoal(
        days: const [3],
        sets: 3,
        value: 20,
        measuredIn: MeasuredIn.reps,
      ),
    );
    await logFromDisk();
    expect(
      describeTile(module.homeTile(appState, day, now)),
      '1 of 3 sets | Exercises done 0 of 1, Steps 10,500',
    );
    await addSets(currentLog().exercises[pushUp.id]!, '2026-11-18', 18, 2);
    expect(
      describeTile(module.homeTile(appState, day, now)),
      '3 of 3 sets | Exercises done 1 of 1, Steps 10,500',
    );
    expect(module.weekRows(appState, day).first.cells, [
      null,
      null,
      null,
      null,
      '1',
      null,
      '2',
    ]);
  });
}

/// Writes a home tile as `value note | its note, then each row as
/// "label value"`, for comparing.
String describeTile(HomeTile tile) =>
    '${tile.value}${tile.valueNote == null ? '' : ' ${tile.valueNote}'} | '
    '${[if (tile.note != null) tile.note!, for (final row in tile.rows) '${row.label} ${row.value}'].join(', ')}';
