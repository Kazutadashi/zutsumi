// SPDX-License-Identifier: GPL-3.0-or-later

/// The shared food list in `foods/` works in Zutsumi: copied into a data
/// folder's `tables/` beside its own list, it is gathered in, and every
/// food reads as a valid food.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/storage/local_data_folder.dart';
import 'package:zutsumi/core/tables/object_table.dart';
import 'package:zutsumi/modules/food/food_table.dart';

void main() {
  test('the shared foods are gathered in, each a valid food', () async {
    final shared = File('foods/foods.csv');
    final count = shared.readAsLinesSync().where((line) => line.isNotEmpty);
    final folder = Directory.systemTemp.createTempSync('zutsumi_shared_');
    addTearDown(() => folder.deleteSync(recursive: true));
    Directory('${folder.path}/tables').createSync();
    shared.copySync('${folder.path}/tables/foods-shared.csv');

    final table = await readObjectTable(
      LocalDataFolder(folder.path),
      foodTableSpec,
      now: DateTime(2026, 12, 2),
    );

    expect(File('${folder.path}/tables/foods.csv').existsSync(), isTrue);
    // Every line but the header is a food.
    expect(table.rows, hasLength(count.length - 1));
    expect(table.rows.values.map(foodFromRow), everyElement(isNotNull));
  });
}
