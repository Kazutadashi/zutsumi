// SPDX-License-Identifier: GPL-3.0-or-later

/// The settings screen: data folder, backing up and clearing, appearance,
/// this device, and the list of devices with when each was last seen.
library;

import 'package:material_ui/material_ui.dart';

import '../../modules/all_modules.dart';
import '../about_screen.dart';
import '../app_state.dart';
import '../ui/screen_header.dart';
import '../ui/section.dart';
import '../ui/tokens.dart';
import '../widgets/section_card.dart';
import 'appearance_section.dart';
import 'backup_section.dart';
import 'data_usage_row.dart';
import 'devices_section.dart';

/// The settings screen: sections of rows, like every other screen.
class SettingsScreen extends StatelessWidget {
  /// Creates the settings screen for [appState].
  const SettingsScreen({super.key, required this.appState});

  /// The app-wide state to show and change.
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final hasFolder = appState.dataFolder != null;
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(title: 'Settings', hasBack: true),
        // Rebuild whenever the app state changes, for example after the
        // data folder was read again.
        body: ListenableBuilder(
          listenable: appState,
          builder: (context, _) => ListView(
            padding: belowNavigationBar(
              context,
              const EdgeInsets.only(bottom: Space.x32),
            ),
            children: [
              if (appState.errorMessage != null)
                ProblemRow(appState.errorMessage!),
              _DataFolderSection(appState: appState),
              if (hasFolder)
                Section(
                  label: 'Backups',
                  children: [
                    BackupSection(appState: appState),
                    ClearDataSection(appState: appState),
                  ],
                ),
              // Rows that modules add, such as Food's body details.
              if (hasFolder && _moduleRows().isNotEmpty)
                Section(label: 'Body', children: _moduleRows()),
              AppearanceSection(appState: appState),
              _ThisDeviceSection(
                appState: appState,
                onRename: () => _renameDevice(context),
              ),
              DevicesSection(appState: appState),
              Section(
                label: 'More',
                children: [
                  _DemoRow(appState: appState),
                  ListRow(
                    icon: Icons.info_outline,
                    name: 'About Zutsumi',
                    opens: true,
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

/// The Data folder section: the folder in use, a way to choose
/// another, and how much room the data takes.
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
    final folder = appState.dataFolderDescription;
    final String chooseWord;
    if (appState.isAndroid) {
      chooseWord = folder == null ? 'Choose folder' : 'Change folder';
    } else {
      chooseWord = folder == null
          ? 'Use this folder'
          : 'Use this folder instead';
    }
    return Section(
      label: 'Data folder',
      isFirst: true,
      children: [
        ListRow(
          icon: Icons.folder_outlined,
          name: folder ?? 'None chosen yet',
          isMuted: folder == null,
        ),
        // On Linux, the user types or pastes the folder's path.
        if (!appState.isAndroid)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.x16,
              Space.x4,
              Space.x16,
              Space.x8,
            ),
            child: TextField(
              controller: _pathField,
              decoration: InputDecoration(
                labelText: 'Folder path, for example /path/to/data',
                errorText: _problem,
              ),
              onSubmitted: (_) => _useTypedPath(),
            ),
          ),
        ListRow.action(
          icon: Icons.folder_open,
          name: chooseWord,
          onTap: appState.isAndroid
              ? appState.chooseAndroidDataFolder
              : _useTypedPath,
        ),
        // How much room the files take, so a full sync quota or phone
        // is never a mystery.
        if (folder != null) DataUsageRow(appState: appState),
      ],
    );
  }
}

/// The This device section: its name (pressed, renamed) and its id,
/// which can be selected and copied.
class _ThisDeviceSection extends StatelessWidget {
  const _ThisDeviceSection({required this.appState, required this.onRename});

  final AppState appState;

  /// Called when the name is pressed.
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final settings = appState.settings;
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    return Section(
      label: 'This device',
      children: [
        if (settings == null)
          const ListRow(name: 'Settings could not be loaded', isMuted: true)
        else ...[
          ListRow(
            name: 'Name',
            onTap: onRename,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(settings.deviceName, style: type.body),
                const SizedBox(width: Space.x8),
                Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: palette.text3,
                  semanticLabel: 'Rename',
                ),
              ],
            ),
          ),
          // A long id: on a line of its own under its name, wrapping
          // rather than shrinking, and selectable to copy.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.x16,
              vertical: Space.x12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Device id', style: type.body),
                const SizedBox(height: Space.x4),
                SelectableText(
                  settings.deviceId,
                  style: type.mono.copyWith(color: palette.text2),
                ),
              ],
            ),
          ),
        ],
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

/// Starting and leaving the demo.
class _DemoRow extends StatelessWidget {
  const _DemoRow({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    if (appState.isDemo) {
      return ListRow(
        icon: Icons.logout,
        name: 'Back to my data',
        onTap: appState.endDemo,
      );
    }
    return ListRow(
      icon: Icons.science_outlined,
      name: 'Show example data',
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
