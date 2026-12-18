// SPDX-License-Identifier: GPL-3.0-or-later

/// How much room the data takes, for the Data folder section of
/// Settings.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../events/data_usage.dart';
import '../ui/section.dart';

/// How much room the data takes, as three rows: the event files, the
/// backups, and both together. The sizes sit at the right, so they line
/// up like a sum on paper.
///
/// It measures the folder when it first appears, and again whenever the
/// data was read again or something new was saved.
class DataUsageRow extends StatefulWidget {
  /// Creates the rows for [appState]'s data folder.
  const DataUsageRow({super.key, required this.appState});

  /// The app-wide state, holding the data folder.
  final AppState appState;

  @override
  State<DataUsageRow> createState() => _DataUsageRowState();
}

class _DataUsageRowState extends State<DataUsageRow> {
  Future<DataUsage>? _usage;

  /// What the last measurement was taken for: the event log and how many
  /// events it had. When either changes, the folder has changed too.
  Object? _measuredFor;

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final dataFolder = appState.dataFolder;
    if (dataFolder == null) {
      return const SizedBox.shrink();
    }
    final eventLog = appState.eventLog;
    final state = (eventLog, eventLog?.events.length);
    if (_usage == null || state != _measuredFor) {
      _measuredFor = state;
      _usage = measureDataUsage(dataFolder);
    }
    return FutureBuilder(
      future: _usage,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const ListRow(
            name: 'Could not measure the data folder',
            isMuted: true,
          );
        }
        final usage = snapshot.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SizeRow(name: 'Events', bytes: usage?.eventBytes),
            const RowDivider(),
            _SizeRow(name: 'Backups', bytes: usage?.backupBytes),
            const RowDivider(),
            _SizeRow(
              name: 'Space used',
              bytes: usage?.totalBytes,
              isTotal: true,
            ),
          ],
        );
      },
    );
  }
}

/// One size: its name at the left, the size at the right.
class _SizeRow extends StatelessWidget {
  const _SizeRow({
    required this.name,
    required this.bytes,
    this.isTotal = false,
  });

  final String name;

  /// The size, or null while it is being measured (an em dash).
  final int? bytes;

  /// Whether this is the sum: its figure bright, the parts' quiet.
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    // "4.6 MB": the number, then the unit.
    final parts = bytes == null ? null : formatBytes(bytes).split(' ');
    return ListRow(
      name: name,
      trailing: Figure(
        number: parts?.first,
        unit: parts?.last,
        isQuiet: !isTotal,
      ),
    );
  }
}
