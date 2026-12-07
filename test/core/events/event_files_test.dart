// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for gathering stray event files into the two data files.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/events/event_files.dart';
import 'package:zutsumi/core/events/event_log_reader.dart';
import 'package:zutsumi/core/storage/local_data_folder.dart';

/// An event line with [id], [module] and [type].
String line(String id, String module, String type) =>
    '{"format_version":1,"id":"$id","recorded_at":"2026-11-17T08:00:00.000+01:00",'
    '"device_id":"01900000-0000-7000-8000-000000000001","device_name":"my-phone",'
    '"module":"$module","type":"$type","data":{}}';

void main() {
  late Directory folder;
  late LocalDataFolder dataFolder;
  final now = DateTime(2026, 12, 1, 9, 30, 5);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('zutsumi_gather_');
    dataFolder = LocalDataFolder(folder.path);
    Directory('${folder.path}/events').createSync();
  });

  tearDown(() => folder.deleteSync(recursive: true));

  File events(String name) => File('${folder.path}/events/$name');

  test('older per-device files are gathered into the event file', () async {
    const a = '01900000-0000-7000-8000-0000000000a1';
    const b = '01900000-0000-7000-8000-0000000000b2';
    const food = '01900000-0000-7000-8000-0000000000f3';
    events('$a.jsonl').writeAsStringSync(
      '${line(a, 'habits', 'habit_created')}\n'
      '${line(food, 'food', 'food_created')}\n'
      'not an event\n',
    );
    events('02-old-desktop.jsonl')
        .writeAsStringSync('${line(b, 'food', 'food_entry_recorded')}\n');

    expect(await gatherEventFiles(dataFolder, now), 3);

    final names = folder
        .listSync()
        .whereType<Directory>()
        .map((dir) => dir.path.split('/').last)
        .toSet();
    expect(names, contains('backups'));
    expect(
      Directory('${folder.path}/events')
          .listSync()
          .map((file) => file.path.split('/').last),
      ['events.jsonl'],
    );
    expect(events('events.jsonl').readAsStringSync(), contains(food));
    expect(events('events.jsonl').readAsStringSync(), contains(a));
    expect(events('events.jsonl').readAsStringSync(), contains(b));
    // The originals, whole (even the line that is not an event), are in
    // the backups.
    final kept = File(
      '${folder.path}/backups/gathered-2026-12-01-093005/$a.jsonl',
    ).readAsStringSync();
    expect(kept, contains('not an event'));

    final log = await readEventLog(dataFolder, now: now);
    expect(log.events, hasLength(3));
  });

  test('a conflict copy adds only what is missing, once', () async {
    const a = '01900000-0000-7000-8000-0000000000a1';
    const b = '01900000-0000-7000-8000-0000000000b2';
    events('events.jsonl').writeAsStringSync('${line(a, 'habits', 'x')}\n');
    events('events.sync-conflict-20261201-090000-ABC.jsonl').writeAsStringSync(
      '${line(a, 'habits', 'x')}\n${line(b, 'habits', 'y')}\n',
    );

    expect(await gatherEventFiles(dataFolder, now), 1);
    expect(await gatherEventFiles(dataFolder, now), 0);
    final text = events('events.jsonl').readAsStringSync();
    expect(RegExp(a).allMatches(text), hasLength(1));
    expect(text, contains(b));
  });

  test('a main file cut off mid-line keeps the broken line apart', () async {
    const b = '01900000-0000-7000-8000-0000000000b2';
    events('events.jsonl').writeAsStringSync('{"format_version":1,"id":"01');
    events('stray.jsonl').writeAsStringSync('${line(b, 'habits', 'y')}\n');

    await gatherEventFiles(dataFolder, now);
    final lines = events('events.jsonl').readAsLinesSync();
    expect(lines.first, '{"format_version":1,"id":"01');
    expect(lines[1], contains(b));
  });

  test('hidden files are left alone', () async {
    events('.syncthing.partial.tmp').writeAsStringSync('garbage');
    expect(await gatherEventFiles(dataFolder, now), 0);
    expect(events('.syncthing.partial.tmp').existsSync(), isTrue);
  });
}
