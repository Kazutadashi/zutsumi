// SPDX-License-Identifier: GPL-3.0-or-later

/// Object tables: things kept as one row each in a CSV file in
/// `tables/`, such as the food list in `tables/foods.csv`. The file is
/// the source of truth for those things; events (what was eaten) refer
/// to a row by its id.
///
/// Unlike the event log, a table is changed in place: editing a food
/// replaces its row. So the file stays one clean row per thing, easy to
/// open in a spreadsheet and to share. Safety comes from three rules:
///
/// - Before the first change of each day, the file is copied to
///   `backups/tables/`.
/// - A change is first written to a hidden draft beside the file, then
///   to the file, then the draft is removed. A draft left by an app
///   stopped midway is merged back in on the next read.
/// - A sync tool's conflict copy (two devices changed the file at once)
///   is merged in by id, the newer change of each row winning
///   (`updated_at`), then moved to `backups/`.
///
/// See "Object tables" in `docs/data-format.md`.
library;

import '../dates.dart';
import '../events/monthly_backup.dart';
import '../events/timestamp.dart';
import '../storage/data_folder.dart';
import 'csv.dart';

/// The folder inside the data folder that holds the object tables.
const String tablesFolderName = 'tables';

/// The columns every table ends with, kept by the app: whether the row
/// is deleted (`true` or `false`; a deleted thing keeps its row, so what
/// referred to it still finds it), when it was created and last changed
/// (RFC 3339 timestamps with offset), and the id of the device that made
/// the last change.
const List<String> rowInfoColumns = [
  'deleted',
  'created_at',
  'updated_at',
  'updated_by',
];

/// What a module's table is: its file and its columns.
class TableSpec {
  /// Creates a description of a table.
  const TableSpec({
    required this.fileName,
    required this.module,
    required this.idColumn,
    required this.columns,
  });

  /// The file's name in `tables/`, such as `foods.csv`.
  final String fileName;

  /// The module the table belongs to, such as `food`.
  final String module;

  /// The column holding each row's id, such as `food_id`.
  final String idColumn;

  /// The module's own columns, in order, after the id and before
  /// [rowInfoColumns].
  final List<String> columns;

  /// The file's path inside the data folder.
  String get path => '$tablesFolderName/$fileName';

  /// Every column the app writes, in order.
  List<String> get allColumns => [idColumn, ...columns, ...rowInfoColumns];
}

/// A table's rows, by id, in the order they were first added. Each row
/// maps a column to its text; an empty or missing value is not known.
/// Never changed in place: [withRow] and [mergedWith] return new tables.
class ObjectTable {
  /// Creates a table.
  ObjectTable({required this.spec, required this.header, required this.rows});

  /// An empty table of [spec].
  factory ObjectTable.empty(TableSpec spec) =>
      ObjectTable(spec: spec, header: spec.allColumns, rows: const {});

  /// Reads the CSV [text] of a table of [spec]. Rows without an id are
  /// skipped. Columns the app does not know (from a newer version, or
  /// added by hand) are kept, and written back as they were.
  factory ObjectTable.parse(TableSpec spec, String text) {
    final records = parseCsv(text);
    if (records.isEmpty) {
      return ObjectTable.empty(spec);
    }
    final fileHeader = records.first;
    final rows = <String, Map<String, String>>{};
    for (final record in records.skip(1)) {
      final row = <String, String>{
        for (var index = 0; index < fileHeader.length; index++)
          fileHeader[index]: index < record.length ? record[index] : '',
      };
      final id = row[spec.idColumn] ?? '';
      if (id.isNotEmpty) {
        rows[id] = row;
      }
    }
    return ObjectTable(
      spec: spec,
      header: _headerWith(spec.allColumns, fileHeader),
      rows: rows,
    );
  }

  /// What the table is.
  final TableSpec spec;

  /// The columns, in file order: the app's own, then any others.
  final List<String> header;

  /// The rows, by id.
  final Map<String, Map<String, String>> rows;

  /// A copy with [row] added, or replacing the row of the same id. Its
  /// columns not in [header] are added at the end.
  ObjectTable withRow(Map<String, String> row) {
    final id = row[spec.idColumn] ?? '';
    if (id.isEmpty) {
      throw ArgumentError('A row needs its ${spec.idColumn}.');
    }
    return ObjectTable(
      spec: spec,
      header: _headerWith(header, row.keys),
      rows: {...rows, id: row},
    );
  }

  /// This table and [other] together: every row of both, and of a row in
  /// both, the one changed last (by `updated_at`; this table's on a tie).
  ObjectTable mergedWith(ObjectTable other) {
    final merged = {...rows};
    for (final entry in other.rows.entries) {
      final mine = merged[entry.key];
      if (mine == null || _isNewer(entry.value, mine)) {
        merged[entry.key] = entry.value;
      }
    }
    return ObjectTable(
      spec: spec,
      header: _headerWith(header, other.header),
      rows: merged,
    );
  }

  /// The table as CSV text: the header, then one line per row.
  String toCsv() => formatCsv([
    header,
    for (final row in rows.values)
      [for (final column in header) row[column] ?? ''],
  ]);
}

/// [first], then the columns of [more] that it lacks, in their order.
List<String> _headerWith(List<String> first, Iterable<String> more) => [
  ...first,
  for (final column in more)
    if (!first.contains(column)) column,
];

/// Whether [row] was changed after [than], by their `updated_at`. A row
/// with no readable time is older than any with one.
bool _isNewer(Map<String, String> row, Map<String, String> than) {
  final time = parseTimestamp(row['updated_at'] ?? '');
  final thanTime = parseTimestamp(than['updated_at'] ?? '');
  if (time == null) {
    return false;
  }
  return thanTime == null || time.isAfter(thanTime);
}

/// The hidden draft a table is written to first.
String _draftPath(TableSpec spec) =>
    '$tablesFolderName/.${spec.fileName}.draft';

/// Reads the table of [spec] from the data folder, gathering in a draft
/// left by an interrupted save and any sync conflict copy (files in
/// `tables/` named like the table's file, such as
/// `foods.sync-conflict-….csv`). If anything was gathered, the merged
/// table is saved and the copies moved to `backups/`.
///
/// Throws [DataFolderException] if the folder cannot be read or written.
Future<ObjectTable> readObjectTable(
  DataFolder dataFolder,
  TableSpec spec, {
  required DateTime now,
}) async {
  final names = await dataFolder.listFileNames(tablesFolderName);
  var table = names.contains(spec.fileName)
      ? ObjectTable.parse(spec, await dataFolder.readTextFile(spec.path))
      : ObjectTable.empty(spec);
  final baseName = spec.fileName.split('.').first;
  final draftName = _draftPath(spec).split('/').last;
  final others = [
    for (final name in names)
      if (name == draftName ||
          (!name.startsWith('.') &&
              name != spec.fileName &&
              name.startsWith(baseName) &&
              name.toLowerCase().endsWith('.csv')))
        name,
  ];
  if (others.isEmpty) {
    return table;
  }
  final texts = <String, String>{};
  for (final name in others) {
    final text = await dataFolder.readTextFile('$tablesFolderName/$name');
    texts[name] = text;
    table = table.mergedWith(ObjectTable.parse(spec, text));
  }
  await saveObjectTable(dataFolder, table, now: now);
  final folder = '$backupsFolderName/gathered-${formatStamp(now)}';
  for (final entry in texts.entries) {
    // The copy keeps its name, shown (not hidden) in the backups.
    final name = entry.key.startsWith('.') ? entry.key.substring(1) : entry.key;
    await dataFolder.appendToTextFile('$folder/$name', entry.value);
    await dataFolder.deleteFile('$tablesFolderName/${entry.key}');
  }
  return table;
}

/// Saves [table] to its file: first a copy of the file as it was to
/// `backups/tables/`, once a day; then the hidden draft; then the file;
/// then the draft is removed.
///
/// Throws [DataFolderException] if something cannot be written; the file
/// is then either as it was, or the draft holds the new table.
Future<void> saveObjectTable(
  DataFolder dataFolder,
  ObjectTable table, {
  required DateTime now,
}) async {
  final spec = table.spec;
  final names = await dataFolder.listFileNames(tablesFolderName);
  if (names.contains(spec.fileName)) {
    final backupFolder = '$backupsFolderName/$tablesFolderName';
    final backupName = '${formatDate(now)}-${spec.fileName}';
    final made = await dataFolder.listFileNames(backupFolder);
    if (!made.contains(backupName)) {
      await dataFolder.appendToTextFile(
        '$backupFolder/$backupName',
        await dataFolder.readTextFile(spec.path),
      );
    }
  }
  final text = table.toCsv();
  await dataFolder.replaceTextFile(_draftPath(spec), text);
  await dataFolder.replaceTextFile(spec.path, text);
  await dataFolder.deleteFile(_draftPath(spec));
}

/// The row info of a row changed at [now] by [deviceId]: [fields] with
/// `updated_at` and `updated_by` set, `created_at` kept (or set, for a
/// new row) and `deleted` kept (or `false`).
Map<String, String> stampRow(
  Map<String, String> fields, {
  required Map<String, String>? before,
  required DateTime now,
  required String deviceId,
}) {
  final stamp = formatTimestamp(now);
  return {
    ...?before,
    ...fields,
    'deleted': fields['deleted'] ?? before?['deleted'] ?? 'false',
    'created_at': before?['created_at'] ?? stamp,
    'updated_at': stamp,
    'updated_by': deviceId,
  };
}
