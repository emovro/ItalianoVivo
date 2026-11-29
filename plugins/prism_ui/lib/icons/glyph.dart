import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

/// A body is a closed outline that fills as the glyph does; a line has
/// nothing to fill and grows heavier instead.
enum GlyphRole { body, line }

class Glyph {
  const Glyph(this.shapes, {this.matchTextDirection = false});

  final List<GlyphPath> shapes;
  final bool matchTextDirection;

  static const size = 24.0;
  static const strokeWidth = 2.4;
}

/// SVG path data on the glyph grid. It traces the center of the stroke, not
/// an outline to fill.
class GlyphPath {
  const GlyphPath(this.data, {this.role = GlyphRole.body});

  final String data;
  final GlyphRole role;

  static final _parsed = Expando<Path>();

  Path get path => _parsed[this] ??= _parse(data);

  static Path _parse(String data) {
    final writer = _PathWriter();
    writeSvgPathDataToPath(data, writer);
    return writer.path;
  }
}

class _PathWriter implements PathProxy {
  final path = Path();

  @override
  void moveTo(double x, double y) => path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => path.lineTo(x, y);

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => path.close();
}
