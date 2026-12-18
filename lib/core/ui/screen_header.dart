// SPDX-License-Identifier: GPL-3.0-or-later

/// The top of every screen: the landscape, its title and buttons over
/// the open sky, and the day bar; the land fading into the page below,
/// so no text ever sits on the terrain.
library;

import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../widgets/sky_header.dart';
import 'tokens.dart';

/// A screen in the landscape: the land behind the whole screen, open
/// sky under the [header], and under the [body] a veil of the page's
/// color, nearly opaque, so the land shows only faintly through it and
/// never hinders reading. [headerHeight] is the header's height under
/// the status bar.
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

  /// The title and the day bar, on the open sky.
  final Widget header;

  /// The screen's content, scrolling under the header.
  final Widget body;

  /// How much of the page's color veils the land under the content:
  /// enough that every text keeps its contrast on the brightest land.
  static const double veil = 0.86;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final page = Palette.of(context).page;
    final top = topInset + headerHeight;
    return ColoredBox(
      color: page,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SkyHeader(
            phase: SkyPhase.of(DateTime.now()),
            skyHeight: top + 48,
            clearTop: top,
            seed: SkyHeader.seedFor(today()),
          ),
          // The veil: eased in over the header's last [_veilFade], so
          // the land does not stop at a hard edge, and full from where
          // the content starts, so no text sits on bright land.
          Padding(
            padding: EdgeInsets.only(top: top - _veilFade),
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: _veilFade,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            page.withValues(alpha: 0),
                            page.withValues(alpha: veil),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ColoredBox(color: page.withValues(alpha: veil)),
                  ),
                ],
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: topInset),
              SizedBox(height: headerHeight, child: header),
              Expanded(child: body),
            ],
          ),
        ],
      ),
    );
  }
}

/// Over how much of a header's foot the veil eases in.
const double _veilFade = 32;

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
