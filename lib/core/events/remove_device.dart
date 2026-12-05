// SPDX-License-Identifier: GPL-3.0-or-later

/// "Remove device", from Settings › Devices: takes every event an old
/// install wrote (a phone given away, a test install) out of the event
/// file, keeping them whole in `backups/removed-devices/`.
///
/// Its events are copied to `backups/removed-devices/<device id>.jsonl`
/// first, and only then is `events/events.jsonl` rewritten without them.
/// From then on the copy's name is the record of the removal: gathering
/// (see `gatherEventFiles`) leaves out events of a device with a file
/// there, so a sync tool's conflict copy cannot bring them back.
///
/// To undo it, append the copy's lines to `events/events.jsonl` and
/// delete the copy. See "Removing a device" in `docs/data-format.md`.
library;

import 'dart:convert';

import '../storage/data_folder.dart';
import 'event_files.dart';
import 'event_log_reader.dart';
import 'monthly_backup.dart';

/// The folder in `backups/` that keeps the events of removed devices,
/// one file per device.
const String removedDevicesFolder = '$backupsFolderName/removed-devices';

/// The ids of the devices removed so far: one per file in
/// [removedDevicesFolder]. Throws [DataFolderException] if the folder
/// cannot be read.
Future<Set<String>> removedDeviceIds(DataFolder dataFolder) async {
  final names = await dataFolder.listFileNames(removedDevicesFolder);
  return {
    for (final name in names)
      if (!name.startsWith('.') && name.endsWith('.jsonl'))
        name.substring(0, name.length - '.jsonl'.length),
  };
}

/// Moves every event of the device [deviceId] out of the event file into
/// `backups/removed-devices/<device id>.jsonl`. Returns how many events
/// were moved (0 if it had none, and then nothing is written).
///
/// Lines that are not events stay in the event file: only lines known
/// to be the device's move. Throws [DataFolderException] if something
/// cannot be read or written; the event file is only rewritten once the
/// copy is made, so a problem never loses an event.
Future<int> removeDeviceEvents(DataFolder dataFolder, String deviceId) async {
  if (deviceId.isEmpty || deviceId.contains('/')) {
    throw ArgumentError('Not a device id: $deviceId');
  }
  final path = '$eventsFolderName/$eventsFileName';
  final names = await dataFolder.listFileNames(eventsFolderName);
  if (!names.contains(eventsFileName)) {
    return 0;
  }
  final kept = StringBuffer();
  final moved = StringBuffer();
  var count = 0;
  for (final line in const LineSplitter().convert(
    await dataFolder.readTextFile(path),
  )) {
    if (deviceIdOf(line) == deviceId) {
      moved.writeln(line);
      count++;
    } else {
      kept.writeln(line);
    }
  }
  if (count == 0) {
    return 0;
  }
  // The copy first: if the app stops here, the events are in both
  // places, and nothing is lost.
  await dataFolder.appendToTextFile(
    '$removedDevicesFolder/$deviceId.jsonl',
    moved.toString(),
  );
  await dataFolder.replaceTextFile(path, kept.toString());
  return count;
}

/// The `device_id` of the event on [line], or null if the line is not a
/// JSON object with a text device id.
String? deviceIdOf(String line) {
  if (line.trim().isEmpty) {
    return null;
  }
  try {
    final json = jsonDecode(line);
    if (json is Map && json['device_id'] is String) {
      return json['device_id'] as String;
    }
  } on FormatException {
    return null;
  }
  return null;
}
