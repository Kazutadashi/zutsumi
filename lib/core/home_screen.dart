// SPDX-License-Identifier: GPL-3.0-or-later

/// The app's frame: a bar at the bottom with Home and one tab per
/// module. Settings opens from a gear on Home.
library;

import 'package:material_ui/material_ui.dart';

import '../modules/all_modules.dart';
import 'app_state.dart';
import 'charts/charts_screen.dart';
import 'settings/settings_screen.dart';
import 'today_screen.dart';
import 'ui/tokens.dart';

/// The app's frame. The tabs are, in order: Home, then each module from
/// `lib/modules/all_modules.dart`. Android recommends at most five tabs,
/// so Settings is not one; it opens from Home.
///
/// The app opens on Home. Every tab keeps its state (for example the day
/// shown) while another tab is open.
class HomeScreen extends StatefulWidget {
  /// Creates the frame for [appState].
  const HomeScreen({super.key, required this.appState});

  /// The app-wide state.
  final AppState appState;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// The open tab: 0 is Home, 1 the first module, and so on.
  int _selectedTab = 0;

  void _openCharts() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ChartsScreen(appState: widget.appState),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SettingsScreen(appState: widget.appState),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        if (widget.appState.isLoading) {
          return const Scaffold(
            body: Center(
              child: SizedBox(width: 120, child: LinearProgressIndicator()),
            ),
          );
        }
        final hasDataFolder = widget.appState.dataFolder != null;
        final folderProblem = widget.appState.folderProblem;
        // Without a folder: the welcome, or, if the saved folder could not
        // be found, what went wrong, so missing data never looks gone.
        final Widget chooseFolderFirst = folderProblem == null
            ? _ChooseDataFolderFirst(
                onOpenSettings: _openSettings,
                onTryDemo: () => startDemo(widget.appState),
              )
            : _FolderMissing(
                problem: folderProblem,
                onTryAgain: widget.appState.retryDataFolder,
                onOpenSettings: _openSettings,
              );
        // IndexedStack keeps every tab alive, so each keeps its state.
        final tabs = IndexedStack(
          index: _selectedTab,
          children: [
            hasDataFolder
                ? TodayScreen(
                    appState: widget.appState,
                    onOpenSettings: _openSettings,
                    onOpenCharts: _openCharts,
                    // Home is the first tab; the modules come after it.
                    onOpenModule: (index) =>
                        setState(() => _selectedTab = index + 1),
                  )
                : chooseFolderFirst,
            for (final module in allModules)
              hasDataFolder
                  ? module.buildScreen(widget.appState)
                  : chooseFolderFirst,
          ],
        );
        // While the demo runs, a strip above the tabs says so on every
        // screen, with the way out.
        final demoStrip = widget.appState.isDemo
            ? _DemoStrip(onLeave: widget.appState.endDemo)
            : (hasDataFolder && folderProblem != null)
            // A folder that cannot be read right now (a drive taken out,
            // access taken back): said on every tab, until it can be.
            ? _FolderProblemStrip(onOpenSettings: _openSettings)
            : null;
        // Each tab's icon, in outline, and its name.
        final destinations = <(Widget, String)>[
          (const Icon(Icons.home_outlined), 'Home'),
          for (final module in allModules)
            (module.buildOutlinedIcon(), module.title),
        ];
        // On a wide window (a desktop or a tablet on its side), and on
        // any phone on its side, the tabs go down the left side: a bar
        // along the bottom would take too much of a short screen. Screens
        // keep a readable width instead of stretching across the window.
        final size = MediaQuery.sizeOf(context);
        final isPhoneOnItsSide =
            size.width > size.height && size.height < _shortForBar;
        if (size.width >= _wideWindow || isPhoneOnItsSide) {
          return Scaffold(
            bottomNavigationBar: demoStrip,
            body: Row(
              children: [
                // On a panel of its own, so the page (and Home's
                // landscape) starts at a clear edge beside it.
                // Its colors are the bottom bar's (see the theme).
                NavigationRail(
                  selectedIndex: _selectedTab,
                  onDestinationSelected: (index) =>
                      setState(() => _selectedTab = index),
                  // On a short screen (a small phone on its side), only
                  // the open tab's label, so all five tabs fit.
                  labelType: size.height < _shortForRail
                      ? NavigationRailLabelType.selected
                      : NavigationRailLabelType.all,
                  destinations: [
                    for (final (icon, label) in destinations)
                      NavigationRailDestination(icon: icon, label: Text(label)),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: _maxWidth),
                      // The tabs see the size they really have, beside
                      // the rail, not the whole window's: their top bars
                      // choose their layout by it.
                      child: LayoutBuilder(
                        builder: (context, constraints) => MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(size: constraints.biggest),
                          child: tabs,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        // The same outlined icon whether open or not: the open tab is
        // told by the accent and the line above it, not by a fill.
        final navigationBar = NavigationBar(
          selectedIndex: _selectedTab,
          onDestinationSelected: (index) =>
              setState(() => _selectedTab = index),
          destinations: [
            for (final (icon, label) in destinations)
              NavigationDestination(icon: icon, label: label),
          ],
        );
        final palette = Palette.of(context);
        return Scaffold(
          body: tabs,
          // On the page's own color, set off by one hairline: no raised
          // slab, no shadow, as every section on the page.
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.page,
              border: Border(top: BorderSide(color: palette.line)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?demoStrip,
                _OpenTabLine(
                  index: _selectedTab,
                  count: destinations.length,
                  child: navigationBar,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// From this width on (in logical pixels), the tabs move to the side.
/// It is Material's "expanded" window size.
const double _wideWindow = 840;

/// The widest a screen gets on a wide window, so lines stay readable on
/// a desktop. A phone or small tablet on its side uses its whole width,
/// so Home's landscape is never cut off short of the edge.
const double _maxWidth = 1080;

/// A window wider than tall and shorter than this is a phone on its
/// side: it gets the side rail, as a bottom bar would take too much of
/// its height. (A small desktop window, wider than tall but taller than
/// this, keeps the bottom bar.)
const double _shortForBar = 500;

/// Shorter than this, the side rail shows only the open tab's label:
/// five labelled tabs need about 360 points.
const double _shortForRail = 420;

/// Shown while no data folder is chosen, leading to Settings.
class _ChooseDataFolderFirst extends StatelessWidget {
  const _ChooseDataFolderFirst({
    required this.onOpenSettings,
    required this.onTryDemo,
  });

  final VoidCallback onOpenSettings;

  /// Starts the demo, to look around before choosing a folder.
  final VoidCallback onTryDemo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Welcome to Zutsumi',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              // What a data folder is, since nothing works without one:
              // a new user picks an empty folder, a second device picks
              // the synced folder that already has the data.
              const Text(
                'Zutsumi keeps everything you log as plain files in a folder '
                'you choose. Pick an empty folder to start fresh, or the '
                'folder your other device uses to carry on from there.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onOpenSettings,
                child: const Text('Choose a data folder'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onTryDemo,
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Or look around with example data'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown instead of the welcome when the saved data folder cannot be
/// found: what went wrong, a way to try again (after connecting a
/// drive), and Settings to choose another folder. Nothing is lost.
class _FolderMissing extends StatelessWidget {
  const _FolderMissing({
    required this.problem,
    required this.onTryAgain,
    required this.onOpenSettings,
  });

  final String problem;
  final VoidCallback onTryAgain;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Zutsumi cannot reach your data folder.',
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(problem, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text(
                'Your data is not lost. If the folder is on a drive or card '
                'that is not connected, connect it and try again.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onTryAgain,
                child: const Text('Try again'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onOpenSettings,
                child: const Text('Choose the folder in Settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The strip shown above the tabs while the data folder cannot be read:
/// in the theme's colors for problems, saying what is shown, with
/// Settings for the details.
class _FolderProblemStrip extends StatelessWidget {
  const _FolderProblemStrip({required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.labelMedium;
    return Material(
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'The data folder cannot be read. Shown as last read.',
                style: small?.copyWith(color: colors.onErrorContainer),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: colors.onErrorContainer,
                textStyle: small,
              ),
              onPressed: onOpenSettings,
              child: const Text('Details'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip shown above the tabs during the demo: a quiet line saying
/// what it is, and a small button to leave. It uses the bar's own colors
/// and small text, so it does not pull the eye (screen recordings of the
/// demo stay about the app, not the strip).
class _DemoStrip extends StatelessWidget {
  const _DemoStrip({required this.onLeave});

  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final small = TypeScale.of(context).small;
    // On the tab bar's own ground, a hairline under it: one quiet line
    // of text, so screen recordings of the demo stay about the app.
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.x16, 0, Space.x8, 0),
        child: Row(
          children: [
            Expanded(child: Text('Example data, not saved', style: small)),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: palette.text2,
                textStyle: small,
                minimumSize: const Size(48, 40),
              ),
              onPressed: onLeave,
              child: const Text('Leave'),
            ),
          ],
        ),
      ),
    );
  }
}

/// [child], the tab bar, with a 2 px line in the accent along the top of
/// the open tab: it slides to the tab opened, so the change is easy to
/// follow.
class _OpenTabLine extends StatelessWidget {
  const _OpenTabLine({
    required this.index,
    required this.count,
    required this.child,
  });

  /// The open tab.
  final int index;

  /// How many tabs there are, side by side in equal widths.
  final int count;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth / count;
        return Stack(
          children: [
            child,
            AnimatedPositioned(
              duration: Motion.move,
              curve: Curves.easeOutCubic,
              top: 0,
              left: width * index + width * 0.25,
              width: width * 0.5,
              height: 2,
              child: ColoredBox(color: Palette.of(context).accent),
            ),
          ],
        );
      },
    );
  }
}
