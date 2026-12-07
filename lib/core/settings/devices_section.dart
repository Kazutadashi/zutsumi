// SPDX-License-Identifier: GPL-3.0-or-later

/// The part of the settings screen that lists devices and when each was
/// last seen, plus any problems found while reading the data.
library;

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../dates.dart';
import '../events/event_log.dart';
import '../storage/data_folder.dart';
import '../widgets/section_card.dart';

/// Shows every device that has written events, with the time of its
/// latest event, so the user can tell whether sync has caught up. (The
/// Refresh button is in the card's header, on the settings screen.)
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
    if (appState.dataFolder == null) {
      return const NoteText('Choose a data folder first.');
    }
    if (eventLog == null) {
      return const NoteText('Reading the data folder…');
    }

    final thisDeviceId = appState.settings?.deviceId;
    final devices = eventLog.lastSeenByDevice.values.toList()
      // Most recently seen first.
      ..sort(
        (first, second) =>
            second.latestRecordedAtUtc.compareTo(first.latestRecordedAtUtc),
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (devices.isEmpty) const NoteText('No events yet, from any device.'),
        for (final device in devices)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InfoText(
                        label: device.deviceId == thisDeviceId
                            ? 'This device'
                            : 'Other device',
                        text: device.deviceName,
                      ),
                    ),
                    // Only another device can be removed: an old install
                    // or a test one. This one is where the app runs.
                    if (device.deviceId != thisDeviceId)
                      TextButton(
                        onPressed: () => _remove(
                          device.deviceId,
                          device.deviceName,
                          eventLog,
                        ),
                        child: const Text('Remove…'),
                      ),
                  ],
                ),
                NoteText(
                  'Last event '
                  '${formatDateAndTime(device.latestRecordedAtUtc)}',
                ),
                // A device marked as no longer in use (from Home's
                // warning) says so, with a way to undo it.
                if (appState.settings?.unusedDeviceIds.contains(
                      device.deviceId,
                    ) ??
                    false)
                  Row(
                    children: [
                      const Expanded(child: NoteText('No longer in use.')),
                      TextButton(
                        onPressed: () => appState.setDeviceUnused(
                          device.deviceId,
                          isUnused: false,
                        ),
                        child: const Text('Still in use'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        NoteText('${eventLog.events.length} events in total.'),
        ..._warnings(eventLog),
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

  /// Warnings the user should know about. Nothing is ever hidden: every
  /// skipped line can be listed.
  List<Widget> _warnings(EventLog eventLog) {
    final problemCount = eventLog.problems.length;
    return [
      if (eventLog.newerVersionEventCount > 0)
        _spaced(
          ProblemText(
            '${eventLog.newerVersionEventCount} events were written by a '
            'newer version of Zutsumi. Update this app to see them.',
          ),
        ),
      if (eventLog.futureEventCount > 0)
        _spaced(
          ProblemText(
            '${eventLog.futureEventCount} events are dated in the future. '
            "One of your devices' clocks may be wrong.",
          ),
        ),
      if (problemCount > 0) ...[
        _spaced(
          ProblemText(
            problemCount == 1
                ? '1 line could not be read and was skipped. The file was '
                      'not changed.'
                : '$problemCount lines could not be read and were skipped. '
                      'The files were not changed.',
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            // No inner padding, so the button lines up with the text.
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 48),
            ),
            onPressed: () =>
                setState(() => _isShowingProblems = !_isShowingProblems),
            child: Text(_isShowingProblems ? 'Hide details' : 'Show details'),
          ),
        ),
        if (_isShowingProblems)
          for (final problem in eventLog.problems)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: NoteText(problem.toString()),
            ),
      ],
    ];
  }
}

/// Puts a little space above a warning.
Widget _spaced(Widget child) =>
    Padding(padding: const EdgeInsets.only(top: 12), child: child);
