// SPDX-License-Identifier: GPL-3.0-or-later

/// The one door to the disk.
///
/// All of Zutsumi's file access goes through a [DataFolder]. To see exactly
/// what the app can read and write, an auditor only needs to read this
/// folder (`lib/core/storage/`) and its Android half,
/// `android/app/src/main/kotlin/org/zutsumi/zutsumi/StorageBridge.kt`.
///
/// A data folder only offers seven operations: list files, list folders,
/// read a file, append to a file, replace a file, delete a file, and
/// measure how much room files take. There is no way to rename a file.
/// The event log is append-only; replacing is used for two things only,
/// each after a copy in `backups/`: an object table such as `foods.csv`
/// (one row per food, changed in place: see `lib/core/tables/`), and
/// "Remove device" in Settings, which the user confirms, taking an old
/// install's events out of the event file (see `removeDeviceEvents`).
/// Deleting is used for two things only, each after a copy is made in
/// `backups/`: "Clear all data" in Settings, which the user confirms,
/// and gathering a sync tool's conflict copy (or an older per-device
/// file) into the two data files (see `gatherEventFiles`).
library;

/// The folder the user picked for their Zutsumi data.
///
/// Every path given to these methods is relative to that folder and uses
/// `/` between folder names, for example `events/my-device.jsonl`. Paths
/// that could reach outside the folder are refused; see [checkRelativePath].
///
/// If the data folder itself is gone (on a drive that is not connected,
/// say), every method throws [DataFolderException]: a missing folder is
/// never read as an empty one, nor made again.
abstract class DataFolder {
  /// Returns the names of the files directly inside [folderPath], sorted.
  ///
  /// Sub-folders are not included. Returns an empty list if [folderPath]
  /// does not exist yet. Throws [DataFolderException] if it cannot be read.
  Future<List<String>> listFileNames(String folderPath);

  /// Returns the names of the folders directly inside [folderPath],
  /// sorted, without hidden ones (starting with `.`). Returns an empty
  /// list if [folderPath] does not exist. Used to list the backups.
  /// Throws [DataFolderException] if it cannot be read.
  Future<List<String>> listFolderNames(String folderPath);

  /// Returns the full contents of the file at [filePath] as UTF-8 text.
  ///
  /// Throws [DataFolderException] if the file is missing or unreadable.
  Future<String> readTextFile(String filePath);

  /// Adds [text] to the end of the file at [filePath].
  ///
  /// Creates the file, and any missing folders above it, if needed.
  /// Existing content is never changed. Throws [DataFolderException] if
  /// the file cannot be written.
  Future<void> appendToTextFile(String filePath, String text);

  /// Replaces the whole file at [filePath] with [text], creating it (and
  /// any missing folders above it) if needed.
  ///
  /// Only object tables (see `saveObjectTable`) and "Remove device" (see
  /// `removeDeviceEvents`) use this, after copying to `backups/`. Throws [DataFolderException] if the file
  /// cannot be written.
  Future<void> replaceTextFile(String filePath, String text);

  /// Deletes the file at [filePath]. Never deletes a folder.
  ///
  /// Only "Clear all data" (see `clearAllEvents`) and gathering stray
  /// event files (see `gatherEventFiles`) use this, each after copying
  /// the file to `backups/`. Does nothing
  /// if the file does not exist. Throws [DataFolderException] if it
  /// cannot be deleted.
  Future<void> deleteFile(String filePath);

  /// Returns how many bytes the file at [path] takes, or, for a folder,
  /// all the files inside it and its sub-folders together. Hidden files
  /// and folders (whose names start with `.`), such as a sync tool's own,
  /// are left out, as when reading events.
  ///
  /// Returns 0 if nothing is at [path]. Only sizes are read, never what
  /// is in the files. Settings uses this to show how much room the data
  /// takes. Throws [DataFolderException] if the sizes cannot be read.
  Future<int> sizeInBytes(String path);
}

/// An error while reading or writing the data folder.
///
/// The [message] is meant to be shown to the user.
class DataFolderException implements Exception {
  /// Creates an exception with a message for the user.
  DataFolderException(this.message);

  /// What went wrong, in plain words.
  final String message;

  @override
  String toString() => 'DataFolderException: $message';
}

/// Checks that [path] is a safe path inside the data folder.
///
/// A safe path is not empty, does not start or end with `/`, and none of
/// its parts are empty, `.` or `..`, or contain `\` (a Windows-style
/// separator that could hide a `..`). This keeps every read and write
/// inside the folder the user chose.
///
/// Throws [DataFolderException] if the path is not safe.
void checkRelativePath(String path) {
  final parts = path.split('/');
  final hasBadPart = parts.any(
    (part) =>
        part.isEmpty || part == '.' || part == '..' || part.contains('\\'),
  );
  if (path.isEmpty || hasBadPart) {
    throw DataFolderException(
      'Not a safe path inside the data folder: "$path"',
    );
  }
}
