// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for CSV and object tables (`lib/core/tables/`).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/storage/local_data_folder.dart';
import 'package:zutsumi/core/tables/csv.dart';
import 'package:zutsumi/core/tables/object_table.dart';

const TableSpec spec = TableSpec(
  fileName: 'things.csv',
  module: 'test',
  idColumn: 'thing_id',
  columns: ['name', 'size'],
);

Map<String, String> row(String id, String name, String updatedAt) => {
  'thing_id': id,
  'name': name,
  'size': '',
  'deleted': 'false',
  'created_at': '2026-11-01T08:00:00.000+01:00',
  'updated_at': updatedAt,
  'updated_by': 'device',
};

void main() {
  group('CSV', () {
    test('quotes only what must be, and reads it back', () {
      final records = [
        ['id', 'name', 'note'],
        ['1', 'Crackers, cheddar', 'He said "crunchy"'],
        ['2', 'Two\nlines', ''],
      ];
      final text = formatCsv(records);
      expect(text, startsWith('id,name,note\n1,"Crackers, cheddar",'));
      expect(text, contains('"He said ""crunchy"""'));
      expect(parseCsv(text), records);
    });

    test(
      'reads \\r\\n line ends, skips blank lines, needs no last line end',
      () {
        expect(parseCsv('a,b\r\n\r\n1,2'), [
          ['a', 'b'],
          ['1', '2'],
        ]);
      },
    );
  });

  group('table', () {
    test('keeps columns it does not know, and writes them back', () {
      final table = ObjectTable.parse(
        spec,
        'thing_id,name,size,colour,deleted,created_at,updated_at,updated_by\n'
        'a,Box,,red,false,,,\n',
      );
      expect(table.header, contains('colour'));
      expect(table.rows['a']!['colour'], 'red');
      expect(table.toCsv(), contains('a,Box,,false,,,,red'));
    });

    test('a merge keeps every row, the one changed last of each', () {
      final mine = ObjectTable.empty(spec)
          .withRow(row('a', 'Old', '2026-11-02T08:00:00.000+01:00'))
          .withRow(row('b', 'Mine', '2026-11-05T08:00:00.000+01:00'));
      final theirs = ObjectTable.empty(spec)
          .withRow(row('a', 'New', '2026-11-03T08:00:00.000+01:00'))
          .withRow(row('b', 'Theirs', '2026-11-04T08:00:00.000+01:00'))
          .withRow(row('c', 'Only theirs', '2026-11-04T08:00:00.000+01:00'));
      final merged = mine.mergedWith(theirs);
      expect(merged.rows['a']!['name'], 'New');
      expect(merged.rows['b']!['name'], 'Mine');
      expect(merged.rows['c']!['name'], 'Only theirs');
    });

    test('a row stamps its times and keeps when it was made', () {
      final first = stampRow(
        {'thing_id': 'a', 'name': 'Box'},
        before: null,
        now: DateTime(2026, 12, 1, 9),
        deviceId: 'phone',
      );
      expect(first['deleted'], 'false');
      expect(first['created_at'], first['updated_at']);
      final changed = stampRow(
        {'thing_id': 'a', 'name': 'Crate'},
        before: first,
        now: DateTime(2026, 12, 2, 9),
        deviceId: 'desktop',
      );
      expect(changed['created_at'], first['created_at']);
      expect(changed['updated_by'], 'desktop');
      expect(changed['name'], 'Crate');
    });
  });

  group('file', () {
    late Directory folder;
    late LocalDataFolder dataFolder;
    final now = DateTime(2026, 12, 1, 9, 30);

    setUp(() {
      folder = Directory.systemTemp.createTempSync('zutsumi_tables_');
      dataFolder = LocalDataFolder(folder.path);
    });

    tearDown(() => folder.deleteSync(recursive: true));

    File file(String path) => File('${folder.path}/$path');

    test('saving backs up once a day and leaves no draft', () async {
      var table = ObjectTable.empty(spec)
          .withRow(row('a', 'Box', '2026-12-01T09:00:00.000+01:00'));
      await saveObjectTable(dataFolder, table, now: now);
      table = table.withRow(row('a', 'Crate', '2026-12-01T09:10:00.000+01:00'));
      await saveObjectTable(dataFolder, table, now: now);
      table = table.withRow(row('a', 'Chest', '2026-12-01T09:20:00.000+01:00'));
      await saveObjectTable(dataFolder, table, now: now);

      expect(file('tables/things.csv').readAsStringSync(), contains('Chest'));
      // The day's backup is the file as it was before the day's first
      // change saved over it.
      final backup = file('backups/tables/2026-12-01-things.csv');
      expect(backup.readAsStringSync(), contains('Box'));
      expect(Directory('${folder.path}/tables').listSync(), hasLength(1));
    });

    test('a conflict copy and a draft are merged in, then moved', () async {
      Directory('${folder.path}/tables').createSync();
      file('tables/things.csv').writeAsStringSync(
        ObjectTable.empty(spec)
            .withRow(row('a', 'Box', '2026-12-01T09:00:00.000+01:00'))
            .toCsv(),
      );
      file('tables/things.sync-conflict-20261201-091500-AB.csv')
          .writeAsStringSync(
            ObjectTable.empty(spec)
                .withRow(row('b', 'Bag', '2026-12-01T09:05:00.000+01:00'))
                .toCsv(),
          );
      file('tables/.things.csv.draft').writeAsStringSync(
        ObjectTable.empty(spec)
            .withRow(row('a', 'Crate', '2026-12-01T09:10:00.000+01:00'))
            .toCsv(),
      );

      final table = await readObjectTable(dataFolder, spec, now: now);

      expect(table.rows['a']!['name'], 'Crate');
      expect(table.rows['b']!['name'], 'Bag');
      expect(
        Directory('${folder.path}/tables')
            .listSync()
            .map((entry) => entry.path.split('/').last),
        ['things.csv'],
      );
      final kept = Directory(
        '${folder.path}/backups/gathered-2026-12-01-093000',
      ).listSync().map((entry) => entry.path.split('/').last);
      expect(kept, hasLength(2));
    });
  });
}
