// SPDX-License-Identifier: GPL-3.0-or-later

/// The part of the settings screen that lists devices and when each was
/// last seen, plus any problems found while reading the data.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../dates.dart';
import '../events/event_log.dart';
import '../storage/data_folder.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';

/// The Devices section: every device that has written events, with the
/// time of its latest event, so the user can tell whether sync has
/// caught up; any problems found while reading; and a row to read the
/// folder again.
class DevicesSection extends StatefulWidget {
  /// Creates the section.
  const DevicesSection({super.key, required this.appState});

  /// The app-wide state to show.
  final AppState appState;

  @override
  State<DevicesSection> createState() => _DevicesSectionState();
}

class _DevicesSectionState extends State<DevicesSection> {
  /// Whether the list of unreadable lines is open.
  bool _isShowingProblems = false;

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final eventLog = appState.eventLog;
    if (appState.dataFolder == null || eventLog == null) {
      return Section(
        label: 'Devices',
        children: [
          ListRow(
            name: appState.dataFolder == null
                ? 'Choose a data folder first'
                : 'Reading the data folder…',
            isMuted: true,
          ),
        ],
      );
    }

    final thisDeviceId = appState.settings?.deviceId;
    final unused = appState.settings?.unusedDeviceIds ?? const <String>{};
    final devices = eventLog.lastSeenByDevice.values.toList()
      // Most recently seen first.
      ..sort(
        (first, second) =>
            second.latestRecordedAtUtc.compareTo(first.latestRecordedAtUtc),
      );
    final count = eventLog.events.length;

    return Section(
      label: 'Devices',
      figure: '$count ${count == 1 ? 'event' : 'events'}',
      children: [
        if (devices.isEmpty)
          const ListRow(name: 'No events yet', isMuted: true),
        for (final device in devices)
          ListRow(
            icon: device.deviceId == thisDeviceId
                ? Icons.smartphone
                : Icons.devices_other,
            name: device.deviceName,
            detail: [
              if (device.deviceId == thisDeviceId) 'This device',
              'Last ${formatDateAndTime(device.latestRecordedAtUtc)}',
              if (unused.contains(device.deviceId)) 'not in use',
            ].join('  ·  '),
            // Only another device can be removed: an old install or a
            // test one. This one is where the app runs. A device marked
            // as no longer in use (from Home's warning) can be marked
            // back.
            trailing: device.deviceId == thisDeviceId
                ? null
                : unused.contains(device.deviceId)
                ? TextButton(
                    onPressed: () => appState.setDeviceUnused(
                      device.deviceId,
                      isUnused: false,
                    ),
                    child: const Text('Still in use'),
                  )
                : TextButton(
                    onPressed: () =>
                        _remove(device.deviceId, device.deviceName, eventLog),
                    child: const Text('Remove…'),
                  ),
          ),
        ..._warnings(eventLog),
        ListRow.action(
          icon: Icons.refresh,
          name: 'Read the folder again',
          onTap: appState.reloadEvents,
        ),
      ],
    );
  }

  /// Asks, then takes the device's events out of the event file into
  /// `backups/removed-devices/` (see `AppState.removeDevice`).
  Future<void> _remove(String deviceId, String name, EventLog eventLog) async {
    final count = eventLog.events
        .where((event) => event.deviceId == deviceId)
        .length;
    final colors = Theme.of(context).colorScheme;
    final isSure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove $name?'),
        content: Text(
          'Its ${count == 1 ? '1 entry' : '$count entries'} will leave the '
          'app, the charts and the exports, on every device once synced.\n\n'
          'They are kept in your data folder, in '
          'backups/removed-devices/$deviceId.jsonl. To bring them back, '
          'add that file\'s lines to events/events.jsonl and delete it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: colors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (isSure != true || !mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      final moved = await widget.appState.removeDevice(deviceId);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Removed $name: ${moved == 1 ? '1 entry' : '$moved entries'} '
            'moved to backups.',
          ),
        ),
      );
    } on DataFolderException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not remove $name: ${error.message}')),
      );
    }
  }

  /// Warnings the user should know about, one row each, in the error
  /// color. Nothing is ever hidden: every skipped line can be listed.
  List<Widget> _warnings(EventLog eventLog) {
    final problemCount = eventLog.problems.length;
    return [
      if (eventLog.newerVersionEventCount > 0)
        ProblemRow(
          '${eventLog.newerVersionEventCount} events from a newer version '
          'of Zutsumi: update to see them',
        ),
      if (eventLog.futureEventCount > 0)
        ProblemRow(
          '${eventLog.futureEventCount} events dated in the future: a '
          "device's clock may be wrong",
        ),
      if (problemCount > 0) ...[
        ProblemRow(
          problemCount == 1
              ? '1 line could not be read and was skipped; the file was '
                    'not changed'
              : '$problemCount lines could not be read and were skipped; '
                    'the files were not changed',
        ),
        ListRow.action(
          icon: _isShowingProblems ? Icons.expand_less : Icons.expand_more,
          name: _isShowingProblems ? 'Hide the lines' : 'Show the lines',
          onTap: () => setState(() => _isShowingProblems = !_isShowingProblems),
        ),
        if (_isShowingProblems)
          for (final problem in eventLog.problems)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.x16,
                vertical: Space.x8,
              ),
              child: Text(
                problem.toString(),
                style: TypeScale.of(context).mono,
              ),
            ),
      ],
    ];
  }
}
