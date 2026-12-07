// SPDX-License-Identifier: GPL-3.0-or-later

/// The settings screen: data folder, backing up and clearing, appearance,
/// this device, and the list of devices with when each was last seen.
library;

import 'package:material_ui/material_ui.dart';

import '../../modules/all_modules.dart';
import '../about_screen.dart';
import '../app_state.dart';
import '../widgets/section_card.dart';
import 'appearance_section.dart';
import 'backup_section.dart';
import 'data_usage_row.dart';
import 'devices_section.dart';
import '../widgets/buttons.dart';
import '../widgets/settings_rows.dart';

/// The settings screen.
class SettingsScreen extends StatelessWidget {
  /// Creates the settings screen for [appState].
  const SettingsScreen({super.key, required this.appState});

  /// The app-wide state to show and change.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      // Rebuild whenever the app state changes, for example after the
      // data folder was read again.
      body: ListenableBuilder(
        listenable: appState,
        builder: (context, _) => ListView(
          padding: belowNavigationBar(
            context,
            const EdgeInsets.fromLTRB(16, 4, 16, 24),
          ),
          children: [
            if (appState.errorMessage != null)
              _ErrorBanner(message: appState.errorMessage!),
            // Grouped like the phone's own Settings: a small title, then
            // one card of rows.
            SettingsGroup(
              title: 'Data folder',
              children: [
                Padding(
                  padding: const EdgeInsets.all(Spacing.medium),
                  child: _DataFolderSection(appState: appState),
                ),
                if (appState.dataFolder != null) ...[
                  BackupSection(appState: appState),
                  ClearDataSection(appState: appState),
                ],
              ],
            ),
            // Rows that modules add, such as Food's body details.
            if (appState.dataFolder != null && _moduleRows().isNotEmpty)
              SettingsGroup(title: 'Body', children: _moduleRows()),
            SettingsGroup(
              title: 'Appearance',
              children: [
                Padding(
                  padding: const EdgeInsets.all(Spacing.medium),
                  child: AppearanceSection(appState: appState),
                ),
              ],
            ),
            SettingsGroup(
              title: 'Devices',
              children: [
                Padding(
                  // The same margin all round as the other cards, so
                  // the header's button lines up with theirs.
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.medium,
                    Spacing.small,
                    Spacing.medium,
                    Spacing.medium,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CardHeader(
                        icon: Icons.smartphone,
                        title: 'This device',
                        action: appState.settings == null
                            ? null
                            : ActionButton(
                                icon: Icons.edit_outlined,
                                label: 'Edit',
                                onPressed: () => _renameDevice(context),
                              ),
                      ),
                      _ThisDeviceSection(appState: appState),
                    ],
                  ),
                ),
                Padding(
                  // The same margin all round as the other cards, so
                  // the header's button lines up with theirs.
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.medium,
                    Spacing.small,
                    Spacing.medium,
                    Spacing.medium,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CardHeader(
                        icon: Icons.devices,
                        title: 'All devices',
                        action: appState.dataFolder == null
                            ? null
                            : ActionButton(
                                icon: Icons.refresh,
                                label: 'Refresh',
                                onPressed: appState.reloadEvents,
                              ),
                      ),
                      DevicesSection(appState: appState),
                    ],
                  ),
                ),
              ],
            ),
            SettingsGroup(
              title: 'More',
              children: [
                _DemoSection(appState: appState),
                SettingsRow(
                  icon: Icons.info_outline,
                  title: 'About Zutsumi',
                  opensScreen: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const AboutScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The Settings rows the modules add, in the order of the tabs.
  List<Widget> _moduleRows() {
    final cards = <Widget>[];
    for (final module in allModules) {
      final card = module.buildSettingsCard(appState);
      if (card != null) {
        cards.add(card);
      }
    }
    return cards;
  }

  /// Asks for a new device name, then saves it. A problem (such as an
  /// empty name) is shown at the bottom of the screen.
  Future<void> _renameDevice(BuildContext context) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (context) =>
          _RenameDialog(currentName: appState.settings?.deviceName ?? ''),
    );
    if (newName == null) {
      return;
    }
    final problem = await appState.renameDevice(newName);
    if (problem != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Not saved: $problem')));
    }
  }
}

/// Shows the data folder and lets the user choose another one.
class _DataFolderSection extends StatefulWidget {
  const _DataFolderSection({required this.appState});

  final AppState appState;

  @override
  State<_DataFolderSection> createState() => _DataFolderSectionState();
}

class _DataFolderSectionState extends State<_DataFolderSection> {
  late final TextEditingController _pathField = TextEditingController(
    text: widget.appState.settings?.linuxDataFolderPath ?? '',
  );
  String? _problem;

  @override
  void dispose() {
    _pathField.dispose();
    super.dispose();
  }

  Future<void> _useTypedPath() async {
    final problem = await widget.appState.chooseLinuxDataFolder(
      _pathField.text,
    );
    setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final hasFolder = appState.dataFolderDescription != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoText(
          label: 'Current folder',
          text: appState.dataFolderDescription ?? 'None chosen yet',
        ),
        // How much room the files take, so a full sync quota or phone
        // is never a mystery.
        if (hasFolder) ...[
          const SizedBox(height: 12),
          DataUsageRow(appState: appState),
        ],
        const SizedBox(height: 16),
        // On Linux, the user types or pastes the folder's path.
        if (!appState.isAndroid) ...[
          TextField(
            controller: _pathField,
            decoration: InputDecoration(
              labelText: 'Folder path, for example /path/to/data',
              errorText: _problem,
            ),
            onSubmitted: (_) => _useTypedPath(),
          ),
          const SizedBox(height: 12),
        ],
        // The main button the first time. Once a folder is in use,
        // changing it is rare, so the button is quieter.
        if (hasFolder)
          FilledButton.tonalIcon(
            onPressed: appState.isAndroid
                ? appState.chooseAndroidDataFolder
                : _useTypedPath,
            icon: const Icon(Icons.folder_open),
            label: Text(
              appState.isAndroid ? 'Change folder' : 'Use this folder instead',
            ),
          )
        else
          FilledButton.icon(
            onPressed: appState.isAndroid
                ? appState.chooseAndroidDataFolder
                : _useTypedPath,
            icon: const Icon(Icons.folder_open),
            label: Text(
              appState.isAndroid ? 'Choose folder' : 'Use this folder',
            ),
          ),
      ],
    );
  }
}

/// This device's name, id and event file, as information.
class _ThisDeviceSection extends StatelessWidget {
  const _ThisDeviceSection({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final settings = appState.settings;
    if (settings == null) {
      return const NoteText('Settings could not be loaded.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InfoText(label: 'Name', text: settings.deviceName),
        const SizedBox(height: 12),
        InfoText(
          label: 'Device id',
          text: settings.deviceId,
          isSelectable: true,
          isSmallPrint: true,
        ),
      ],
    );
  }
}

/// A small window for typing a new device name. Closes with the name, or
/// with nothing if canceled.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.currentName});

  final String currentName;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _nameField = TextEditingController(
    text: widget.currentName,
  );

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Device name'),
      content: TextField(
        controller: _nameField,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Name',
          helperText: 'Shown next to this device\'s data.',
        ),
        onSubmitted: (name) => Navigator.of(context).pop(name),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_nameField.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

/// A box at the top of the screen showing the latest error.
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(message, style: TextStyle(color: colors.onErrorContainer)),
      ),
    );
  }
}

/// Starting and leaving the demo.
class _DemoSection extends StatelessWidget {
  const _DemoSection({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    if (appState.isDemo) {
      return SettingsRow(
        icon: Icons.logout,
        title: 'Back to my data',
        onTap: appState.endDemo,
      );
    }
    return SettingsRow(
      icon: Icons.science_outlined,
      title: 'Show example data',
      onTap: () async {
        await startDemo(appState);
        if (context.mounted) {
          // Straight to Home, to see it.
          Navigator.of(context).pop();
        }
      },
    );
  }
}
