// SPDX-License-Identifier: GPL-3.0-or-later

/// Set up before every test file (Flutter runs this file first).
library;

import 'dart:async';

import 'package:zutsumi/core/widgets/sky_header.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // The landscape breathes all the time, so a test waiting for the
  // screen to settle would never end: it stays still, except in its own
  // tests (sky_header_test.dart).
  landscapeAlwaysStill = true;
  await testMain();
}
