// SPDX-License-Identifier: GPL-3.0-or-later

/// The top of every screen: the landscape, its title and buttons over
/// the open sky, and the day bar; the land fading into the page below,
/// so no text ever sits on the terrain.
library;

import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../widgets/sky_header.dart';
import 'tokens.dart';

/// The landscape behind the whole app: one sky and one field of land,
/// under a veil of the page's color, nearly opaque and the same
/// everywhere, so the land shows only faintly and never hinders reading.
///
/// It sits above every screen's route (in `MaterialApp.builder`), and
/// every page is drawn see-through over it, so changing tabs or opening
/// a screen never moves the land or cuts its ripples short.
class LandscapeBackdrop extends StatelessWidget {
  /// Creates the backdrop behind [child], the app's screens.
  const LandscapeBackdrop({super.key, required this.child});

  /// The app's screens.
  final Widget child;

  /// How much of the page's color veils the land: enough that every
  /// text keeps its contrast on the brightest land.
  static const double veil = 0.89;

  /// How far the sky reaches under the status bar: the same on every
  /// screen, so nothing shifts between them.
  static const double skyHeight = 152;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final page = Palette.of(context).page;
    return ColoredBox(
      color: page,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SkyHeader(
            phase: SkyPhase.of(DateTime.now()),
            skyHeight: topInset + skyHeight,
            clearTop: topInset,
            seed: SkyHeader.seedFor(today()),
          ),
          IgnorePointer(
            child: ColoredBox(color: page.withValues(alpha: veil)),
          ),
          child,
        ],
      ),
    );
  }
}

/// A screen's layout over the [LandscapeBackdrop]: room for the status
/// bar, the [header] ([headerHeight] tall), then the [body], scrolling
/// under it. It draws no background of its own.
class LandscapePage extends StatelessWidget {
  /// Creates the page.
  const LandscapePage({
    super.key,
    required this.headerHeight,
    required this.header,
    required this.body,
  });

  /// The header's height under the status bar.
  final double headerHeight;

  /// The title and the day bar.
  final Widget header;

  /// The screen's content.
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: MediaQuery.paddingOf(context).top),
        SizedBox(height: headerHeight, child: header),
        Expanded(child: body),
      ],
    );
  }
}

/// A tab's header: its [title] and up to one [action] on the sky, and,
/// for a tab about one day, the [DayBar] under them. The same on every
/// tab, so switching tabs moves nothing.
class ScreenHeader extends StatelessWidget {
  /// Creates the header.
  const ScreenHeader({
    super.key,
    required this.title,
    this.action,
    this.day,
    this.onDayChanged,
    this.hasBack = false,
  });

  /// Whether a back arrow comes before the title: for a screen opened
  /// over another, such as Settings, rather than a tab.
  final bool hasBack;

  /// The screen's name.
  final String title;

  /// One button at the right of the title, if any (a [HeaderAction]).
  final Widget? action;

  /// The day shown, for a tab about one day.
  final DateTime? day;

  /// Called with a newly chosen day.
  final ValueChanged<DateTime>? onDayChanged;

  /// The height of the title's line.
  static const double titleHeight = 56;

  /// The header's height, with a day bar or without.
  static double heightFor({required bool hasDay}) =>
      titleHeight + (hasDay ? DayBar.height : 0);

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final day = this.day;
    final action = this.action;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: titleHeight,
          child: Row(
            children: [
              if (hasBack)
                BackButton(color: Palette.of(context).text1)
              else
                const SizedBox(width: Space.x16),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: type.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              ?action,
              const SizedBox(width: Space.x4),
            ],
          ),
        ),
        if (day != null) DayBar(day: day, onChanged: onDayChanged!),
      ],
    );
  }
}

/// A button on the sky at the right of a header's title: an icon, with
/// its name as a tooltip and for screen readers.
class HeaderAction extends StatelessWidget {
  /// Creates the button.
  const HeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  /// The button's icon.
  final IconData icon;

  /// What it opens or does.
  final String tooltip;

  /// What to do when pressed.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      color: Palette.of(context).text1,
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }
}

/// The day shown, as one line on the sky: back a day, the date (pressed,
/// the calendar), a slot that says "Today" or offers to go back to it,
/// and forward a day. The slot is always there, so nothing moves.
class DayBar extends StatelessWidget {
  /// Creates the bar for [day], calling [onChanged] with a new day.
  const DayBar({super.key, required this.day, required this.onChanged});

  /// The day shown.
  final DateTime day;

  /// Called with a newly chosen day.
  final ValueChanged<DateTime> onChanged;

  /// The bar's height.
  static const double height = 48;

  Future<void> _pickDay(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      // Only days that have been: there is no data ahead.
      lastDate: today(),
    );
    if (picked != null) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final palette = Palette.of(context);
    final isToday = day == today();
    return SizedBox(
      height: height,
      child: Row(
        children: [
          const SizedBox(width: Space.x4),
          IconButton(
            tooltip: 'Previous day',
            color: palette.text1,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onChanged(addDays(day, -1)),
          ),
          Expanded(
            child: Semantics(
              button: true,
              label: 'Pick a day, ${describeToday(day)} shown',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => _pickDay(context),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatShortDate(day),
                      style: type.body.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Today, said quietly; another day, the way back to today, in
          // the accent: logging to the wrong day is easy to miss.
          SizedBox(
            width: 88,
            child: isToday
                ? Center(child: Text('TODAY', style: type.label))
                : TextButton(
                    onPressed: () => onChanged(today()),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accent,
                    ),
                    child: const Text('Today'),
                  ),
          ),
          IconButton(
            tooltip: 'Next day',
            color: palette.text1,
            disabledColor: palette.text3,
            icon: const Icon(Icons.chevron_right),
            onPressed: isToday ? null : () => onChanged(addDays(day, 1)),
          ),
          const SizedBox(width: Space.x4),
        ],
      ),
    );
  }
}

/// Save, at the right of a form's header: the accent's word, like the
/// action rows; plain text color when there is nothing valid to save
/// ([onPressed] null), still readable. A form whose last step is not saving says what
/// it is instead ([label]), such as `Log 3 foods`.
class HeaderSaveButton extends StatelessWidget {
  /// Creates the button.
  const HeaderSaveButton({
    super.key,
    required this.onPressed,
    this.label = 'Save',
  });

  /// What to do when pressed.
  final VoidCallback? onPressed;

  /// The button's word.
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final type = TypeScale.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: palette.accent,
        disabledForegroundColor: palette.text2,
        textStyle: type.body.copyWith(fontWeight: FontWeight.w600),
        shape: const RoundedRectangleBorder(),
      ),
      child: Text(label),
    );
  }
}
