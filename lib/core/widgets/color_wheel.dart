// SPDX-License-Identifier: GPL-3.0-or-later

/// Picking any color from a square (strength across, brightness down)
/// and a strip of hues, for when none of the preset colors is right. A square, not a wheel: the app
/// has no round shapes.
library;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'color_circles.dart';

/// Opens a window with a color wheel, starting at [initial]. Returns the
/// chosen color, or null if canceled. Its preview shows the color
/// picked, and beside it the color as [asShown] turns it, when the app
/// will show it differently.
Future<Color?> showColorWheel(
  BuildContext context, {
  required Color initial,
  required Color Function(Color) asShown,
}) {
  return showDialog<Color>(
    context: context,
    builder: (context) => _ColorWheelDialog(initial: initial, asShown: asShown),
  );
}

/// The last circle in a row of color circles: a rainbow that opens the
/// color wheel. When [color] (a color not among the presets) is the
/// chosen one, it shows that color with a tick instead.
class CustomColorCircle extends StatelessWidget {
  /// Creates the circle.
  const CustomColorCircle({
    super.key,
    required this.color,
    required this.purpose,
    required this.onPicked,
    required this.asShown,
  });

  /// The chosen color if it is a custom one, or null.
  final Color? color;

  /// What the color is for, read out by screen readers.
  final String purpose;

  /// Called with the color picked on the wheel.
  final ValueChanged<Color> onPicked;

  /// Turns a picked color into the one the app shows (see
  /// [accentAsShown] and [habitColorAsShown]), so the circle and the
  /// wheel's preview match what the app will look like.
  final Color Function(Color) asShown;

  Future<void> _open(BuildContext context) async {
    final picked = await showColorWheel(
      context,
      initial: color ?? Theme.of(context).colorScheme.primary,
      asShown: asShown,
    );
    if (picked != null) {
      onPicked(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final picked = color;
    // The chosen color as the app shows it.
    final chosen = picked == null ? null : asShown(picked);
    return Semantics(
      label: 'Other $purpose: pick from a color wheel',
      selected: chosen != null,
      button: true,
      child: ColorSwatchButton(
        isSelected: chosen != null,
        onTap: () => _open(context),
        // A rainbow until a custom color is chosen.
        swatch: chosen == null
            ? const BoxDecoration(gradient: LinearGradient(colors: _hueColors))
            : BoxDecoration(color: chosen),
        mark: Icon(
          chosen == null ? Icons.palette_outlined : Icons.check,
          size: 20,
          color: chosen == null || _isDark(chosen)
              ? Colors.white
              : Colors.black,
        ),
      ),
    );
  }
}

/// Whether [color] is dark enough to need white marks on it.
bool _isDark(Color color) =>
    ThemeData.estimateBrightnessForColor(color) == Brightness.dark;

/// Every hue around the wheel, red at the start and the end.
const List<Color> _hueColors = [
  Color(0xFFFF0000),
  Color(0xFFFFFF00),
  Color(0xFF00FF00),
  Color(0xFF00FFFF),
  Color(0xFF0000FF),
  Color(0xFFFF00FF),
  Color(0xFFFF0000),
];

/// How wide the square is: as wide as fits in a dialog on a small phone.
const double _wheelSide = 220;

/// How tall the hue strip under the square is.
const double _stripHeight = 28;

/// The picker: a square for the chosen hue, its strength (saturation)
/// from gray at the left to full at the right, and its brightness from
/// full at the top to dark at the bottom; under it a strip of every hue.
/// The usual layout of color pickers, so both are where people look.
class _ColorWheelDialog extends StatefulWidget {
  const _ColorWheelDialog({required this.initial, required this.asShown});

  final Color initial;

  /// Turns the picked color into the one the app shows, for the second
  /// preview.
  final Color Function(Color) asShown;

  @override
  State<_ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<_ColorWheelDialog> {
  late HSVColor _color = HSVColor.fromColor(widget.initial);

  /// Picks the strength and brightness under [position] in the square.
  /// A point outside it picks the nearest edge.
  void _pickInSquare(Offset position) {
    final saturation = (position.dx / _wheelSide).clamp(0.0, 1.0);
    final brightness = 1 - (position.dy / _wheelSide).clamp(0.0, 1.0);
    setState(() {
      _color = _color.withSaturation(saturation).withValue(brightness);
    });
  }

  /// Picks the hue under [position] in the strip.
  void _pickHue(Offset position) {
    final hue = (position.dx / _wheelSide).clamp(0.0, 1.0) * 359.9;
    setState(() => _color = _color.withHue(hue));
  }

  @override
  Widget build(BuildContext context) {
    final color = _color.toColor();
    final shown = widget.asShown(color);
    // The app adjusts some colors to stay readable (an accent is lighter
    // in dark mode): then the preview shows that too, beside the color
    // picked.
    final isAdjusted = contrastRatio(color, shown) > 1.1;
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Pick a color'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed sizes: dialogs measure their content first, which a
          // size taken from the space available would not allow.
          Semantics(
            label: 'Strength across, brightness down',
            child: GestureDetector(
              onPanDown: (details) => _pickInSquare(details.localPosition),
              onPanUpdate: (details) => _pickInSquare(details.localPosition),
              child: SizedBox.square(
                dimension: _wheelSide,
                child: CustomPaint(painter: _SquarePainter(_color)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'Hue',
            child: GestureDetector(
              onPanDown: (details) => _pickHue(details.localPosition),
              onPanUpdate: (details) => _pickHue(details.localPosition),
              child: SizedBox(
                width: _wheelSide,
                height: _stripHeight,
                child: CustomPaint(painter: _HueStripPainter(_color.hue)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Preview(color: color),
              const SizedBox(width: 12),
              Text(accentColorToHex(color), style: textTheme.titleMedium),
              if (isAdjusted) ...[
                const Spacer(),
                Text('In the app', style: textTheme.labelMedium),
                const SizedBox(width: 8),
                _Preview(color: shown),
              ],
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(color),
          child: const Text('Choose'),
        ),
      ],
    );
  }
}

/// A square of [color], edged so a very light or dark one still shows.
class _Preview extends StatelessWidget {
  const _Preview({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
    );
  }
}

/// Draws the square for [color]'s hue: gray to full strength across,
/// bright to dark down, and a square frame where [color] is on it.
class _SquarePainter extends CustomPainter {
  _SquarePainter(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final pure = HSVColor.fromAHSV(1, color.hue, 1, 1).toColor();
    // White to the pure hue across...
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [Colors.white, pure])
            .createShader(rect),
    );
    // ...darkened toward black down.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(rect),
    );
    _drawMarker(
      canvas,
      Offset(color.saturation * size.width, (1 - color.value) * size.height),
    );
  }

  @override
  bool shouldRepaint(_SquarePainter oldDelegate) => oldDelegate.color != color;
}

/// Draws every hue across, and a square frame at [hue].
class _HueStripPainter extends CustomPainter {
  _HueStripPainter(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(colors: _hueColors).createShader(rect),
    );
    _drawMarker(canvas, Offset(hue / 360 * size.width, size.height / 2));
  }

  @override
  bool shouldRepaint(_HueStripPainter oldDelegate) => oldDelegate.hue != hue;
}

/// A square frame centered on [at], white with a thin dark edge, so it
/// shows on any color.
void _drawMarker(Canvas canvas, Offset at) {
  canvas
    ..drawRect(
      Rect.fromCenter(center: at, width: 18, height: 18),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    )
    ..drawRect(
      Rect.fromCenter(center: at, width: 22, height: 22),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black54,
    );
}
