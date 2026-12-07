// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for "Remove device": an old install's events leave the event
/// file for `backups/removed-devices/`, and are not gathered back in.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/events/event_files.dart';
import 'package:zutsumi/core/events/remove_device.dart';
import 'package:zutsumi/core/storage/local_data_folder.dart';

const String phone = '01900000-0000-7000-8000-000000000001';
const String oldPhone = '01900000-0000-7000-8000-000000000002';

/// An event line with [id], written by [device].
String line(String id, String device) =>
    '{"format_version":1,"id":"$id","recorded_at":"2026-11-17T08:00:00.000+01:00",'
    '"device_id":"$device","device_name":"a-device",'
    '"module":"habits","type":"habit_created","data":{}}';

void main() {
  late Directory folder;
  late LocalDataFolder dataFolder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('zutsumi_remove_');
    dataFolder = LocalDataFolder(folder.path);
    Directory('${folder.path}/events').createSync();
  });

  tearDown(() => folder.deleteSync(recursive: true));

  File file(String path) => File('${folder.path}/$path');

  test('moves only that device\'s events, keeping the rest', () async {
    file('events/events.jsonl').writeAsStringSync(
      '${line('e1', phone)}\n'
      '${line('e2', oldPhone)}\n'
      'not an event\n'
      '${line('e3', phone)}\n'
      '${line('e4', oldPhone)}\n',
    );

    expect(await removeDeviceEvents(dataFolder, oldPhone), 2);

    expect(
      file('events/events.jsonl').readAsStringSync(),
      '${line('e1', phone)}\nnot an event\n${line('e3', phone)}\n',
    );
    expect(
      file('backups/removed-devices/$oldPhone.jsonl').readAsStringSync(),
      '${line('e2', oldPhone)}\n${line('e4', oldPhone)}\n',
    );
    expect(await removedDeviceIds(dataFolder), {oldPhone});
  });

  test('a device without events changes nothing', () async {
    file('events/events.jsonl').writeAsStringSync('${line('e1', phone)}\n');

    expect(await removeDeviceEvents(dataFolder, oldPhone), 0);

    expect(file('backups/removed-devices').existsSync(), isFalse);
    expect(await removedDeviceIds(dataFolder), isEmpty);
  });

  test('a conflict copy does not bring a removed device back', () async {
    file('events/events.jsonl')
        .writeAsStringSync('${line('e1', phone)}\n${line('e2', oldPhone)}\n');
    await removeDeviceEvents(dataFolder, oldPhone);
    // Another device had not synced the removal yet.
    file('events/events.sync-conflict-1.jsonl').writeAsStringSync(
      '${line('e1', phone)}\n${line('e2', oldPhone)}\n${line('e5', phone)}\n',
    );

    expect(await gatherEventFiles(dataFolder, DateTime(2026, 12, 5)), 1);

    final text = file('events/events.jsonl').readAsStringSync();
    expect(text, isNot(contains('"e2"')));
    expect(text, contains('"e5"'));
  });

  test('a path is never taken for a device id', () {
    expect(
      () => removeDeviceEvents(dataFolder, '../events'),
      throwsArgumentError,
    );
  });
}
