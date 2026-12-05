// SPDX-License-Identifier: GPL-3.0-or-later

/// Reading every device's event file from the data folder.
library;

import '../storage/data_folder.dart';
import 'event_file_parser.dart';
import 'event_log.dart';

/// The folder inside the data folder that holds the event files.
const String eventsFolderName = 'events';

/// Reads all event files in the data folder and merges them.
///
/// Every non-hidden file in `events/` is read, whatever its name. That
/// includes conflict copies made by sync tools, so no event is lost;
/// duplicates are removed by id. Hidden files (starting with `.`) are
/// skipped, because sync tools use them for unfinished downloads.
///
/// [now] is the current time; tests pass a fixed one. Throws
/// [DataFolderException] if the folder or a file cannot be read at all.
/// Damaged lines inside a file do not throw; they are listed in
/// [EventLog.problems].
Future<EventLog> readEventLog(DataFolder dataFolder, {DateTime? now}) async =>
    eventLogFrom(await readEventFiles(dataFolder), now: now ?? DateTime.now());

/// The text of every event file, by file name, without hidden files.
/// Kept apart from parsing, so a caller can see that nothing changed
/// since the last read and skip the parsing (see `AppState`).
Future<Map<String, String>> readEventFiles(DataFolder dataFolder) async {
  final texts = <String, String>{};
  for (final fileName in await dataFolder.listFileNames(eventsFolderName)) {
    if (!fileName.startsWith('.')) {
      texts[fileName] = await dataFolder.readTextFile(
        '$eventsFolderName/$fileName',
      );
    }
  }
  return texts;
}

/// The event log of the files [texts] (from [readEventFiles]).
EventLog eventLogFrom(Map<String, String> texts, {required DateTime now}) =>
    buildEventLog([
      for (final MapEntry(key: name, value: text) in texts.entries)
        parseEventFile(name, text),
    ], now: now);
