// SPDX-License-Identifier: GPL-3.0-or-later

/// The entry point of the Zutsumi app.
///
/// It finds the settings file, starts the app, then loads the settings
/// and the data folder in the background.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_state.dart';
import 'core/dates.dart';
import 'core/home_screen.dart';
import 'core/storage/data_folder.dart';
import 'core/storage/settings_file.dart';
import 'core/system_colors.dart';
import 'core/theme.dart';
import 'core/iso_palette.dart' show defaultSecondaryColor;
import 'core/ui/app_theme.dart';
import 'core/ui/screen_header.dart' show LandscapeBackdrop;
import 'core/units.dart';
import 'core/widgets/sky_header.dart' show landscapeMoves;

/// Starts the app.
Future<void> main() async {
  // Needed before talking to Android (to find the settings folder).
  WidgetsFlutterBinding.ensureInitialized();
  // Draw behind the system navigation bar, so the app's own colors run
  // to the bottom edge instead of stopping at a black band.
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final SettingsFile settingsFile;
  try {
    settingsFile = await SettingsFile.forThisPlatform();
  } on DataFolderException catch (error) {
    runApp(StartupErrorApp(message: error.message));
    return;
  }

  final appState = AppState(
    settingsFile: settingsFile,
    isAndroid: Platform.isAndroid,
    defaultDeviceName: _defaultDeviceName(),
    systemAccentColor: await readSystemAccentColor(),
  );
  runApp(ZutsumiApp(appState: appState));
  await appState.load();
}

/// A first guess at this device's name, which the user can change in
/// settings. It stays on this device and in the user's own data.
String _defaultDeviceName() {
  if (Platform.isAndroid) {
    return 'Android device';
  }
  return Platform.localHostname;
}

/// The root widget of the app.
class ZutsumiApp extends StatefulWidget {
  /// Creates the root widget, showing [appState].
  const ZutsumiApp({super.key, required this.appState});

  /// The app-wide state, shared by every screen.
  final AppState appState;

  @override
  State<ZutsumiApp> createState() => _ZutsumiAppState();
}

class _ZutsumiAppState extends State<ZutsumiApp> {
  late final AppLifecycleListener _lifecycle;

  // The themes built last, and what they were built from. Building a
  // theme takes a moment, so it is only done again when the color or
  // mode changes, not on every save.
  ({bool trueBlack, Color? accent, Color secondary})? _themeKey;
  ThemeData? _lightTheme;
  ThemeData? _darkTheme;

  @override
  void initState() {
    super.initState();
    // Coming back to the app: read the data folder again, so entries
    // synced from other devices show without doing anything.
    _lifecycle = AppLifecycleListener(onResume: widget.appState.reloadEvents);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _updateThemes() {
    final settings = widget.appState.settings;
    final trueBlack = settings?.usesTrueBlack ?? false;
    // The user's color, once they chose one; until then the designed
    // accent (null here).
    final saved = settings?.accentColor;
    final accent = saved == null
        ? null
        : chooseAccentColor(saved, widget.appState.systemAccentColor);
    final secondary =
        parseHexColor(settings?.secondaryColor) ?? defaultSecondaryColor;
    // Compared as values, never as text: a release build strips the
    // colors' toString, so as text every color would read the same.
    final key = (trueBlack: trueBlack, accent: accent, secondary: secondary);
    if (key == _themeKey) {
      return;
    }
    _themeKey = key;
    _lightTheme = buildAppTheme(
      Brightness.light,
      accent: accent,
      secondary: secondary,
    );
    _darkTheme = buildAppTheme(
      Brightness.dark,
      trueBlack: trueBlack,
      accent: accent,
      secondary: secondary,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Redraw when the settings change, so a new theme or accent color
    // shows at once.
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        _updateThemes();
        final uses12Hours = widget.appState.settings?.uses12HourClock ?? false;
        // Every screen shows times in the chosen style (see dates.dart).
        showTimesIn24Hours = !uses12Hours;
        // Body measurements in the chosen units (see units.dart).
        showImperialUnits =
            widget.appState.settings?.usesImperialUnits ?? false;
        // Waves across the landscape, or a still one (see sky_header.dart).
        landscapeMoves = widget.appState.settings?.movesLandscape ?? true;
        return MaterialApp(
          title: 'Zutsumi',
          theme: _lightTheme,
          darkTheme: _darkTheme,
          themeMode: parseThemeMode(widget.appState.settings?.themeMode),
          // The pickers' language. Both read dates as "Wed 18 Nov", as
          // the app writes them, and start weeks on Monday. British
          // English has a 24-hour clock picker; Australian English the
          // same with a 12-hour one. The app's text is English either way.
          locale: uses12Hours ? _englishWith12Hours : _englishWith24Hours,
          supportedLocales: const [_englishWith24Hours, _englishWith12Hours],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(alwaysUse24HourFormat: !uses12Hours),
            // A clear system navigation bar, with icons that suit the
            // current light or dark theme.
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: _systemBarsFor(Theme.of(context).brightness),
              // One landscape behind every screen, so it never moves
              // or starts over when the screen changes.
              child: LandscapeBackdrop(child: child!),
            ),
          ),
          home: HomeScreen(appState: widget.appState),
        );
      },
    );
  }
}

/// The pickers' language with a 24-hour clock.
const Locale _englishWith24Hours = Locale('en', 'GB');

/// The pickers' language with a 12-hour clock.
const Locale _englishWith12Hours = Locale('en', 'AU');

/// See-through system bars, with dark icons on a light theme and light
/// icons on a dark one.
SystemUiOverlayStyle _systemBarsFor(Brightness brightness) {
  final iconBrightness = brightness == Brightness.dark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: iconBrightness,
    systemNavigationBarContrastEnforced: false,
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: iconBrightness,
  );
}

/// Shown instead of the app if it cannot even find its settings folder.
class StartupErrorApp extends StatelessWidget {
  /// Creates the error screen with [message].
  const StartupErrorApp({super.key, required this.message});

  /// What went wrong.
  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zutsumi',
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Zutsumi could not start.\n\n$message'),
          ),
        ),
      ),
    );
  }
}
