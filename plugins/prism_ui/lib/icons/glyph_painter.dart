import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/glyph.dart';

const _grid = Rect.fromLTWH(0, 0, Glyph.size, Glyph.size);
const _fillStart = Glyph.strokeWidth / 2;

// Lines have nothing to fill, so they gain weight instead and hold their own
// beside filled bodies.
const _filledLineWidth = 2.8;

class GlyphPainter extends CustomPainter {
  const GlyphPainter({
    required this.glyph,
    required this.fill,
    required this.color,
  });

  final Glyph glyph;
  final double fill;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final opaque = color.withValues(alpha: 1);
    final stroke = _stroke(opaque, Glyph.strokeWidth);
    final lineWidth = lerpDouble(
      Glyph.strokeWidth,
      _filledLineWidth,
      fill.clamp(0, 1),
    )!;
    final line = _stroke(opaque, lineWidth);

    canvas.save();
    canvas.scale(size.shortestSide / Glyph.size);
    // Opaque strokes under one alpha keep a translucent color even on overlaps.
    if (color.a < 1) {
      canvas.saveLayer(
        _grid,
        Paint()..color = Color.fromRGBO(0, 0, 0, color.a),
      );
    } else {
      canvas.save();
    }
    for (final shape in glyph.shapes) {
      if (shape.role == GlyphRole.body) {
        _paintFill(canvas, shape.path, opaque);
      }
    }
    for (final shape in glyph.shapes) {
      canvas.drawPath(shape.path, shape.role == GlyphRole.line ? line : stroke);
    }
    canvas.restore();
    canvas.restore();
  }

  void _paintFill(Canvas canvas, Path body, Color color) {
    if (fill <= 0) {
      return;
    }
    if (fill >= 1) {
      canvas.drawPath(body, Paint()..color = color);
      return;
    }
    final depth = body.getBounds().shortestSide / 2;
    final reach = _fillStart + (depth - _fillStart) * fill;
    canvas.save();
    canvas.clipPath(body);
    canvas.drawPath(body, _stroke(color, reach * 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(GlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph ||
      fill != oldDelegate.fill ||
      color != oldDelegate.color;
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;
