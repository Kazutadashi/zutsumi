// SPDX-License-Identifier: GPL-3.0-or-later

/// The event file, and gathering every other event file into it.
///
/// All events are in one file in `events/`, shared by every device:
/// `events.jsonl`. (Things changed in place, such as the food list, are
/// object tables in `tables/`: see `lib/core/tables/object_table.dart`.)
/// See "Files and folders" in `docs/data-format.md`.
///
/// Any other file in `events/` is gathered in: a sync tool's conflict
/// copy (two devices wrote at the same time), or a file of an earlier
/// layout (one file per device, or `foods.jsonl`). Its events that
/// `events.jsonl` lacks are appended to it, then the file is copied to
/// `backups/` and removed from `events/`. Nothing is ever overwritten,
/// and the original file stays in the backups. Events of a removed
/// device (see `remove_device.dart`) are not gathered in again.
library;

import 'dart:convert';

import '../dates.dart';
import '../storage/data_folder.dart';
import 'event_log_reader.dart';
import 'monthly_backup.dart';
import 'remove_device.dart';

/// The event file.
const String eventsFileName = 'events.jsonl';

/// The file (in `events/`) an event of [module] and [type] goes to: the
/// one event file, for every event.
String eventFileFor(String module, String type) => eventsFileName;

/// Gathers every other file in `events/` into the event file (see
/// the library comment). Hidden files (a sync tool's unfinished ones)
/// are left alone. Returns how many events were added.
///
/// Safe to stop at any moment: an event already in the event file is
/// never added again, and a file is only removed after its copy is in
/// `backups/`. Throws [DataFolderException] if the folder cannot be read
/// or written.
Future<int> gatherEventFiles(DataFolder dataFolder, DateTime now) async {
  final names = await dataFolder.listFileNames(eventsFolderName);
  final others = [
    for (final name in names)
      if (!name.startsWith('.') && name != eventsFileName) name,
  ];
  if (others.isEmpty) {
    return 0;
  }
  // The ids already in the event file, and whether it ends mid-line.
  final mainPath = '$eventsFolderName/$eventsFileName';
  final known = <String>{};
  var endsMidLine = false;
  if (names.contains(eventsFileName)) {
    final text = await dataFolder.readTextFile(mainPath);
    known.addAll(_idsIn(text));
    endsMidLine = text.isNotEmpty && !text.endsWith('\n');
  }

  final removed = await removedDeviceIds(dataFolder);

  String two(int number) => number.toString().padLeft(2, '0');
  final stamp =
      '${formatDate(now)}-${two(now.hour)}${two(now.minute)}${two(now.second)}';
  var added = 0;
  for (final name in others) {
    final text = await dataFolder.readTextFile('$eventsFolderName/$name');
    final missing = StringBuffer();
    for (final line in const LineSplitter().convert(text)) {
      final id = _idOf(line);
      // A line that is not an event stays only in the backup copy.
      if (id == null || removed.contains(deviceIdOf(line)) || !known.add(id)) {
        continue;
      }
      missing.writeln(line);
      added++;
    }
    if (missing.isNotEmpty) {
      // A file that ends mid-line (an interrupted write) gets a new line
      // first, so the added lines do not join on to the broken one.
      await dataFolder.appendToTextFile(
        mainPath,
        endsMidLine ? '\n$missing' : missing.toString(),
      );
      endsMidLine = false;
    }
    // The original, whole, goes to the backups before it leaves events/.
    await dataFolder.appendToTextFile(
      '$backupsFolderName/gathered-$stamp/$name',
      text,
    );
    await dataFolder.deleteFile('$eventsFolderName/$name');
  }
  return added;
}

/// The id of the event on [line], or null if the line is not a JSON
/// object with a text id (a blank or broken line).
String? _idOf(String line) {
  if (line.trim().isEmpty) {
    return null;
  }
  try {
    final json = jsonDecode(line);
    if (json is Map && json['id'] is String) {
      return json['id'] as String;
    }
  } on FormatException {
    return null;
  }
  return null;
}

/// The event ids of the lines in [text], skipping lines without one.
Iterable<String> _idsIn(String text) sync* {
  for (final line in const LineSplitter().convert(text)) {
    final id = _idOf(line);
    if (id != null) {
      yield id;
    }
  }
}
