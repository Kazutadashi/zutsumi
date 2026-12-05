// SPDX-License-Identifier: GPL-3.0-or-later

/// Writing new events to the shared event file.
library;

import '../build_info.dart';
import '../storage/data_folder.dart';
import 'event.dart';
import 'event_files.dart';
import 'event_log_reader.dart';
import 'timestamp.dart';
import 'uuid_v7.dart';

/// Adds new events to the end of the event file every device shares,
/// `events/events.jsonl` (see `event_files.dart`).
///
/// If two devices write before their sync tool catches up, the tool
/// keeps one file and saves the other as a conflict copy; the copy is
/// gathered back in by `gatherEventFiles`, so nothing is lost. This class
/// never changes or removes anything already in a file.
class EventWriter {
  /// Creates a writer for the device with [deviceId] and [deviceName].
  ///
  /// [deviceId] must be a lowercase UUID, because it becomes the file
  /// name. [now] gives the current time; tests pass a fixed clock.
  /// Throws [ArgumentError] if [deviceId] is not a UUID.
  EventWriter({
    required this.dataFolder,
    required this.deviceId,
    required this.deviceName,
    this.timeZone,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    if (!isValidUuid(deviceId)) {
      throw ArgumentError.value(deviceId, 'deviceId', 'must be a UUID');
    }
  }

  /// Where the events are written.
  final DataFolder dataFolder;

  /// This device's id, stored in each event.
  final String deviceId;

  /// This device's name, stored in each event for display.
  final String deviceName;

  /// Gives the device's IANA time zone (such as `Europe/Paris`) at the
  /// moment of writing, or null if not known. Asked for each event, since
  /// the zone changes when the user travels. Null for none.
  final String? Function()? timeZone;

  final DateTime Function() _now;

  // The moment of the last event this writer made. See [_nextMoment].
  DateTime? _lastMoment;

  // Writes are done one at a time, in order. Each new write waits for the
  // one before it. Without this, two quick taps could both check the end
  // of the file before either has written.
  Future<void> _previousWrite = Future<void>.value();

  // The files already checked for ending with a newline. Each is only
  // checked once: after that, every line we write ends with one.
  final Set<String> _checkedFiles = {};

  /// The path inside the data folder of the file an event of [module]
  /// and [type] is written to.
  String filePathFor(String module, String type) =>
      '$eventsFolderName/${eventFileFor(module, type)}';

  /// Creates an event and appends it to this device's file.
  ///
  /// Returns the event that was written. Throws [DataFolderException] if
  /// the file cannot be written; the event is then not saved.
  Future<Event> write({
    required String module,
    required String type,
    required Map<String, Object?> data,
  }) {
    final moment = _nextMoment();
    final recordedAt = formatTimestamp(moment);
    final event = Event(
      formatVersion: currentFormatVersion,
      id: generateUuidV7(now: moment),
      recordedAt: recordedAt,
      // Read the moment back from the text, which keeps only milliseconds,
      // so this event sorts exactly as it will after being read from disk.
      recordedAtUtc: parseTimestamp(recordedAt)!,
      deviceId: deviceId,
      deviceName: deviceName,
      appVersion: appVersion,
      timeZone: timeZone?.call(),
      module: module,
      type: type,
      data: data,
    );

    final thisWrite = _previousWrite.then((_) => _appendEvent(event));
    // The next write waits for this one, whether it succeeds or fails. A
    // failure is still reported to this caller through thisWrite.
    _previousWrite = thisWrite.then<void>((_) {}, onError: (Object _) {});
    return thisWrite.then((_) => event);
  }

  /// Runs [task] between writes: after every write already asked for,
  /// and before any asked for later. For a change that rewrites the event
  /// file ("Remove device"), so no event is appended while it is being
  /// rewritten, and lost.
  Future<T> betweenWrites<T>(Future<T> Function() task) {
    final thisTask = _previousWrite.then((_) => task());
    _previousWrite = thisTask.then<void>((_) {}, onError: (Object _) {});
    return thisTask;
  }

  /// Returns the current time, but always at least one millisecond after
  /// the previous event from this writer.
  ///
  /// Events are ordered by time. If two events from this device had the
  /// same millisecond, they would be ordered by their random ids, and
  /// "habit changed" could land before "habit created". Moving the second
  /// one a millisecond later keeps the order they were made in.
  DateTime _nextMoment() {
    // Whole milliseconds only, because that is all the timestamp keeps.
    final now = _now();
    var moment = now.subtract(Duration(microseconds: now.microsecond));
    final lastMoment = _lastMoment;
    if (lastMoment != null && !moment.isAfter(lastMoment)) {
      moment = lastMoment.add(const Duration(milliseconds: 1));
    }
    _lastMoment = moment;
    return moment;
  }

  Future<void> _appendEvent(Event event) async {
    final filePath = filePathFor(event.module, event.type);
    var text = '${event.toJsonLine()}\n';
    if (_checkedFiles.add(filePath)) {
      if (await _fileEndsWithoutNewline(filePath)) {
        // The app was probably stopped in the middle of a write. Start on
        // a fresh line so the damaged line stays separate; readers skip
        // it and tell the user.
        text = '\n$text';
      }
    }
    await dataFolder.appendToTextFile(filePath, text);
  }

  Future<bool> _fileEndsWithoutNewline(String filePath) async {
    final fileNames = await dataFolder.listFileNames(eventsFolderName);
    if (!fileNames.contains(filePath.split('/').last)) {
      return false;
    }
    final existingText = await dataFolder.readTextFile(filePath);
    return existingText.isNotEmpty && !existingText.endsWith('\n');
  }
}
