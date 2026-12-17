// SPDX-License-Identifier: GPL-3.0-or-later

/// The top of every screen: the landscape, its title and buttons over
/// the open sky, and the day bar; the land fading into the page below,
/// so no text ever sits on the terrain.
library;

import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../widgets/sky_header.dart';
import 'tokens.dart';

/// The landscape behind a header: the sky, then the land rising below
/// it, fading into the page at its foot. [contentHeight] is kept as open
/// sky for the header's text (under the status bar); [landHeight] of
/// land shows under it before the page.
class LandscapeHeader extends StatelessWidget {
  /// Creates the header with [child] over its open sky.
  const LandscapeHeader({
    super.key,
    required this.contentHeight,
    this.landHeight = 56,
    required this.child,
  });

  /// The height kept for the header's text, under the status bar.
  final double contentHeight;

  /// How much land shows under the text before it fades into the page.
  final double landHeight;

  /// The header's text and buttons.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final page = Palette.of(context).page;
    final height = topInset + contentHeight + landHeight;
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: SkyHeader(
              phase: SkyPhase.of(DateTime.now()),
              skyHeight: height,
              clearTop: topInset + contentHeight,
              seed: SkyHeader.seedFor(today()),
            ),
          ),
          // The land fades into the page, so the page under it starts
          // on a plain ground.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [(topInset + contentHeight) / height, 1],
                  colors: [page.withValues(alpha: 0), page],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: topInset),
            child: SizedBox(height: contentHeight, child: child),
          ),
        ],
      ),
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
  });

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

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    final day = this.day;
    final action = this.action;
    return LandscapeHeader(
      contentHeight: titleHeight + (day == null ? 0 : DayBar.height),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: titleHeight,
            child: Row(
              children: [
                const SizedBox(width: Space.x16),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: type.title.copyWith(color: _onSky),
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
      ),
    );
  }
}

/// Text and icons on the sky: always light, as the sky is always dark.
const Color _onSky = Color(0xFFF2F4F8);

/// A quieter light, for what is secondary on the sky.
const Color _onSkyQuiet = Color(0xB3F2F4F8);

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
      color: _onSky,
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
            color: _onSky,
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
                      style: type.body.copyWith(
                        color: _onSky,
                        fontWeight: FontWeight.w500,
                      ),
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
                ? Center(
                    child: Text(
                      'TODAY',
                      style: type.label.copyWith(color: _onSkyQuiet),
                    ),
                  )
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
            color: _onSky,
            disabledColor: _onSky.withValues(alpha: 0.25),
            icon: const Icon(Icons.chevron_right),
            onPressed: isToday ? null : () => onChanged(addDays(day, 1)),
          ),
          const SizedBox(width: Space.x4),
        ],
      ),
    );
  }
}
