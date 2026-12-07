// SPDX-License-Identifier: GPL-3.0-or-later

/// The goals card at the top of Home: how much of the day's goals is
/// done, and, once every one is met, a gold finish for the whole page.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../day_goal.dart';
import '../iso_palette.dart';
import '../theme.dart';
import 'section_card.dart';
import 'iso_block_border.dart';

/// The gold of a full day: the bar, and the accent Home takes on.
const Color fullDayGold = Color(0xFFE0A82E);

/// The day's goals as a small card on Home: one ring per goal that
/// counts on the day (see [DayGoal]), its icon inside, filling as the
/// goal gets done and turning solid once met; then how many are met and
/// a chevron. Pressing it calls [onPressed] (the Day goals screen). With
/// no goal set, it says "Set day goals".
///
/// When every goal is met the card turns pale gold and says "All done",
/// and the first time that happens for a day, sparkles fly across it,
/// once.
class DayGoalsBar extends StatefulWidget {
  /// Creates the bar.
  const DayGoalsBar({
    super.key,
    required this.goals,
    required this.date,
    required this.onPressed,
  });

  /// The day's goals; only those that count are drawn.
  final List<DayGoal> goals;

  /// The day shown, `YYYY-MM-DD`: each day celebrates once.
  final String date;

  /// Called when the bar is pressed.
  final VoidCallback onPressed;

  @override
  State<DayGoalsBar> createState() => _DayGoalsBarState();
}

/// How long the celebration takes.
const Duration _celebration = Duration(milliseconds: 2200);

class _DayGoalsBarState extends State<DayGoalsBar>
    with SingleTickerProviderStateMixin {
  /// The days that have had their celebration since the app started, so
  /// coming back to Home does not play it again. Kept in memory only: it
  /// is a moment on screen, not data.
  static final Set<String> _celebrated = {};

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _celebration,
  );

  @override
  void initState() {
    super.initState();
    _celebrateIfNew();
  }

  @override
  void didUpdateWidget(DayGoalsBar old) {
    super.didUpdateWidget(old);
    _celebrateIfNew();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Plays the celebration if the day shown just became full and has
  /// not had it yet.
  void _celebrateIfNew() {
    if (!isFullDay(widget.goals) || _celebrated.contains(widget.date)) {
      return;
    }
    _celebrated.add(widget.date);
    // Someone who asked the phone for less motion gets the gold without
    // the movement.
    final reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (!reduceMotion) {
      _controller.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final counting = widget.goals.where((goal) => goal.counts).toList();
    final isFull = isFullDay(widget.goals);
    final met = counting.where((goal) => goal.isMet).length;
    final label = counting.isEmpty
        ? 'Day goals, none set'
        : isFull
        ? 'Day goals, all ${counting.length} met'
        : 'Day goals, $met of ${counting.length} met';
    final textStyle = theme.textTheme.titleSmall?.copyWith(
      color: isFull ? _deepGold : colors.onSurface,
    );
    return Semantics(
      // Its own item for screen readers, not merged with the date below.
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      // A small card, clearly a control: a ring per goal filling as it
      // gets done, how many are met, and a chevron to open the goals.
      // A block of the isometric world, standing on the land.
      child: Material(
        color: isFull ? const Color(0xFFFFF4D8) : colors.surfaceContainer,
        shape: (isoBlock(context).shape as IsoBlockBorder).copyWith(
          side: BorderSide(color: isFull ? fullDayGold : colors.outlineVariant),
        ),
        child: InkWell(
          onTap: widget.onPressed,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => CustomPaint(
              foregroundPainter: _SparklePainter(
                celebration: _controller.isAnimating ? _controller.value : null,
              ),
              child: child,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _cardHeight),
              child: Padding(
                padding: const EdgeInsets.only(left: Spacing.medium, right: 4),
                child: Row(
                  children: [
                    if (counting.isEmpty)
                      Expanded(child: Text('Set day goals', style: textStyle))
                    else ...[
                      // The rings shrink a little rather than push the
                      // words off the card with very large text.
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              children: [
                                for (final goal in counting) ...[
                                  _GoalRing(goal: goal, isFull: isFull),
                                  const SizedBox(width: Spacing.small),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      Text(
                        isFull ? 'All done' : '$met of ${counting.length}',
                        style: textStyle,
                      ),
                    ],
                    Icon(
                      Icons.chevron_right,
                      color: isFull ? _deepGold : colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The height of the goals card.
const double _cardHeight = 44;

/// A deeper gold, readable as text and icons on the pale gold card.
const Color _deepGold = Color(0xFF8A5A00);

/// One goal: its icon in a square that fills from the bottom as the goal
/// gets done, solid once it is met. (Squares, not rings: the app has no
/// round shapes.)
class _GoalRing extends StatelessWidget {
  const _GoalRing({required this.goal, required this.isFull});

  final DayGoal goal;
  final bool isFull;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = isFull ? fullDayGold : colors.primary;
    final isMet = goal.isMet;
    return SizedBox.square(
      dimension: 30,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The empty square: an outline.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: isMet ? accent : colors.outlineVariant,
                  width: 2,
                ),
              ),
            ),
          ),
          // How much is done, filling up from the bottom.
          Positioned.fill(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: isMet ? 1 : (goal.progress ?? 0).clamp(0, 1),
                widthFactor: 1,
                child: ColoredBox(
                  color: isMet ? accent : accent.withValues(alpha: 0.28),
                ),
              ),
            ),
          ),
          IconTheme(
            data: IconThemeData(
              size: 16,
              // On a filled square, dark or light, whichever reads on
              // the fill (white was lost on silver and gold).
              color: isMet ? _iconOn(accent) : colors.onSurfaceVariant,
            ),
            child: goal.icon,
          ),
        ],
      ),
    );
  }
}

/// Black or white, whichever reads on [fill].
Color _iconOn(Color fill) =>
    ThemeData.estimateBrightnessForColor(fill) == Brightness.light
    ? Colors.black87
    : Colors.white;

/// The celebration: sparkles flying out of the card and fading, once.
class _SparklePainter extends CustomPainter {
  _SparklePainter({required this.celebration});

  /// How far the celebration is, 0 to 1, or null when it is not playing.
  final double? celebration;

  @override
  void paint(Canvas canvas, Size size) {
    final t = celebration;
    if (t == null) {
      return;
    }
    // The same each time (a fixed seed), so the picture is steady.
    final random = Random(7);
    final fade = 1 - Curves.easeIn.transform(t);
    final travel = Curves.easeOut.transform(t);
    for (var index = 0; index < 34; index++) {
      final x = random.nextDouble() * size.width;
      final up = random.nextBool() ? -1 : 1;
      final distance = 8 + random.nextDouble() * 20;
      final start = random.nextDouble() * 0.3;
      if (t < start) {
        continue;
      }
      final center = Offset(
        x + (random.nextDouble() - 0.5) * 30 * travel,
        size.height / 2 + up * (size.height / 2 * travel + distance * travel),
      );
      _sparkle(
        canvas,
        center,
        3 + random.nextDouble() * 4,
        Color.lerp(
          fullDayGold,
          Colors.white,
          random.nextDouble() * 0.5,
        )!.withValues(alpha: fade),
      );
    }
  }

  /// A small four-pointed star at [center].
  void _sparkle(Canvas canvas, Offset center, double size, Color color) {
    final thin = size * 0.3;
    final path = Path()
      ..moveTo(center.dx, center.dy - size)
      ..lineTo(center.dx + thin, center.dy - thin)
      ..lineTo(center.dx + size, center.dy)
      ..lineTo(center.dx + thin, center.dy + thin)
      ..lineTo(center.dx, center.dy + size)
      ..lineTo(center.dx - thin, center.dy + thin)
      ..lineTo(center.dx - size, center.dy)
      ..lineTo(center.dx - thin, center.dy - thin)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.celebration != celebration;
}

/// The theme of a full day: [base] with gold as its accent, so every
/// accent on the page (tile icons, the week grid's highlight, buttons)
/// turns gold, and the cards get a thin gold edge.
ThemeData fullDayTheme(ThemeData base) {
  final key = (base.brightness, base.colorScheme.surface.toARGB32());
  final cached = _fullDayThemes[key];
  if (cached != null) {
    return cached;
  }
  final gold = buildTheme(
    fullDayGold,
    base.brightness,
    secondary: base.extension<IsoPalette>()?.secondary ?? defaultSecondaryColor,
    trueBlack: base.colorScheme.surface == Colors.black,
  );
  final themed = gold.copyWith(
    // The page's own text styles (already fitted to the language), so
    // the fade to gold only changes colors.
    textTheme: base.textTheme,
    primaryTextTheme: base.primaryTextTheme,
    // The same block, its edge gold.
    cardTheme: gold.cardTheme.copyWith(
      shape: (gold.cardTheme.shape! as OutlinedBorder).copyWith(
        side: BorderSide(color: fullDayGold.withValues(alpha: 0.55)),
      ),
    ),
  );
  _fullDayThemes[key] = themed;
  return themed;
}

/// The full-day themes built so far, by brightness and page color:
/// building one takes a moment, and Home redraws often.
final Map<(Brightness, int), ThemeData> _fullDayThemes = {};
