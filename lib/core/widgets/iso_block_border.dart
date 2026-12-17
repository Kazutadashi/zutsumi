// SPDX-License-Identifier: GPL-3.0-or-later

/// The shape of cards and buttons: a flat slab seen in the isometric
/// style of the launcher icon and the Home header, its face the card
/// itself, with a thin side and bottom showing below and to the right.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../iso_palette.dart';

/// A sharp-cornered border that also draws the slab's two visible
/// faces outside the card: its right side and its bottom, [depth] deep,
/// running down to the right at 30 degrees, as the faces of the
/// isometric blocks do.
///
/// The faces are drawn outside the card's own rectangle, so leave at
/// least [depth] of room below and to the right of it (the gap between
/// cards is enough), and do not clip a card of this shape
/// (`clipBehavior`): the clip is the card's face alone, and would cut
/// the faces off, leaving the card flat beside the others.
class IsoBlockBorder extends OutlinedBorder {
  /// Creates the border.
  const IsoBlockBorder({
    super.side,
    required this.depth,
    required this.sideColor,
    required this.bottomColor,
  });

  /// How deep the slab is, in logical pixels.
  final double depth;

  /// The color of the right face, the darker one (away from the light).
  final Color sideColor;

  /// The color of the bottom face.
  final Color bottomColor;

  /// The step from a front corner to the back one: down and to the
  /// right at 30 degrees.
  Offset get _extrude =>
      Offset(depth * math.cos(math.pi / 6), depth * math.sin(math.pi / 6));

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (depth > 0) {
      final e = _extrude;
      canvas.drawPath(
        Path()..addPolygon([
          rect.topRight,
          rect.topRight + e,
          rect.bottomRight + e,
          rect.bottomRight,
        ], true),
        Paint()..color = sideColor,
      );
      canvas.drawPath(
        Path()..addPolygon([
          rect.bottomLeft,
          rect.bottomRight,
          rect.bottomRight + e,
          rect.bottomLeft + e,
        ], true),
        Paint()..color = bottomColor,
      );
    }
    if (side.style != BorderStyle.none && side.width > 0) {
      canvas.drawRect(rect.deflate(side.width / 2), side.toPaint());
    }
  }

  @override
  IsoBlockBorder copyWith({BorderSide? side}) => IsoBlockBorder(
    side: side ?? this.side,
    depth: depth,
    sideColor: sideColor,
    bottomColor: bottomColor,
  );

  @override
  ShapeBorder scale(double t) => IsoBlockBorder(
    side: side.scale(t),
    depth: depth * t,
    sideColor: sideColor,
    bottomColor: bottomColor,
  );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) {
    if (a is IsoBlockBorder) {
      return IsoBlockBorder(
        side: BorderSide.lerp(a.side, side, t),
        depth: a.depth + (depth - a.depth) * t,
        sideColor: Color.lerp(a.sideColor, sideColor, t)!,
        bottomColor: Color.lerp(a.bottomColor, bottomColor, t)!,
      );
    }
    return super.lerpFrom(a, t);
  }

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) {
    if (b is IsoBlockBorder) {
      return b.lerpFrom(this, t);
    }
    return super.lerpTo(b, t);
  }

  @override
  bool operator ==(Object other) =>
      other is IsoBlockBorder &&
      other.side == side &&
      other.depth == depth &&
      other.sideColor == sideColor &&
      other.bottomColor == bottomColor;

  @override
  int get hashCode => Object.hash(side, depth, sideColor, bottomColor);
}

/// A block of the isometric world as a box decoration: [color] (the
/// theme's card color if not given) for its face, [edge] for its
/// outline, and its bottom and right edges [depth] deep in the world's
/// block colors. For containers that are not [Card]s, such as the day
/// bar and the exercise blocks.
ShapeDecoration isoBlock(
  BuildContext context, {
  Color? color,
  Color? edge,
  double edgeWidth = 1,
  double depth = 4,
}) {
  final iso = IsoPalette.of(context);
  final colors = Theme.of(context).colorScheme;
  return ShapeDecoration(
    color: color ?? colors.surfaceContainer,
    shape: IsoBlockBorder(
      side: BorderSide(color: edge ?? colors.outlineVariant, width: edgeWidth),
      depth: depth,
      sideColor: iso.blockSide,
      bottomColor: iso.blockBottom,
    ),
  );
}
