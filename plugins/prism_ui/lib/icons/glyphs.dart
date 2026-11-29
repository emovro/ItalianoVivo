// Lucide icons (https://lucide.dev, ISC License).
import 'package:flutter/foundation.dart' show kIsWeb, TargetPlatform;
import 'package:prism_ui/icons/glyph.dart';

/// Icons the components of this package draw themselves.
abstract final class Glyphs {
  static const arrowBack = Glyph([
    GlyphPath('m12 19-7-7 7-7', role: GlyphRole.line),
    GlyphPath('M19 12H5', role: GlyphRole.line),
  ], matchTextDirection: true);

  static const chevronBack = Glyph([
    GlyphPath('m15 18-6-6 6-6', role: GlyphRole.line),
  ], matchTextDirection: true);

  static const chevronForward = Glyph([
    GlyphPath('m9 18 6-6-6-6', role: GlyphRole.line),
  ], matchTextDirection: true);

  static const picker = Glyph([
    GlyphPath('m7 15 5 5 5-5', role: GlyphRole.line),
    GlyphPath('m7 9 5-5 5 5', role: GlyphRole.line),
  ]);

  static const close = Glyph([
    GlyphPath('M18 6 6 18', role: GlyphRole.line),
    GlyphPath('m6 6 12 12', role: GlyphRole.line),
  ]);

  static const clearField = Glyph([
    GlyphPath(
      'M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12Z',
      role: GlyphRole.line,
    ),
    GlyphPath('m15 9-6 6', role: GlyphRole.line),
    GlyphPath('m9 9 6 6', role: GlyphRole.line),
  ]);

  static const check = Glyph([
    GlyphPath('M20 6 9 17l-5-5', role: GlyphRole.line),
  ]);

  static const more = Glyph([
    GlyphPath('M11 12A1 1 0 1 0 13 12A1 1 0 1 0 11 12Z', role: GlyphRole.line),
    GlyphPath('M18 12A1 1 0 1 0 20 12A1 1 0 1 0 18 12Z', role: GlyphRole.line),
    GlyphPath('M4 12A1 1 0 1 0 6 12A1 1 0 1 0 4 12Z', role: GlyphRole.line),
  ]);

  static const search = Glyph([
    GlyphPath('m21 21-4.34-4.34', role: GlyphRole.line),
    GlyphPath('M3 11A8 8 0 1 0 19 11A8 8 0 1 0 3 11Z', role: GlyphRole.line),
  ]);

  static const copy = Glyph([
    GlyphPath(
      'M10 8H20A2 2 0 0 1 22 10V20A2 2 0 0 1 20 22H10A2 2 0 0 1 8 20V10A2 2 0 0 1 10 8Z',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2',
      role: GlyphRole.line,
    ),
  ]);

  static const cut = Glyph([
    GlyphPath('M3 6A3 3 0 1 0 9 6A3 3 0 1 0 3 6Z', role: GlyphRole.line),
    GlyphPath('M8.12 8.12 12 12', role: GlyphRole.line),
    GlyphPath('M20 4 8.12 15.88', role: GlyphRole.line),
    GlyphPath('M3 18A3 3 0 1 0 9 18A3 3 0 1 0 3 18Z', role: GlyphRole.line),
    GlyphPath('M14.8 14.8 20 20', role: GlyphRole.line),
  ]);

  static const paste = Glyph([
    GlyphPath('M11 14h10', role: GlyphRole.line),
    GlyphPath('M16 4h2a2 2 0 0 1 2 2v1.344', role: GlyphRole.line),
    GlyphPath('m17 18 4-4-4-4', role: GlyphRole.line),
    GlyphPath(
      'M8 4H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 1.793-1.113',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M9 2H15A1 1 0 0 1 16 3V5A1 1 0 0 1 15 6H9A1 1 0 0 1 8 5V3A1 1 0 0 1 9 2Z',
      role: GlyphRole.line,
    ),
  ]);

  static const selectAll = Glyph([
    GlyphPath('M13 5h8', role: GlyphRole.line),
    GlyphPath('M13 12h8', role: GlyphRole.line),
    GlyphPath('M13 19h8', role: GlyphRole.line),
    GlyphPath('m3 17 2 2 4-4', role: GlyphRole.line),
    GlyphPath('m3 7 2 2 4-4', role: GlyphRole.line),
  ]);

  static Glyph backFor(TargetPlatform platform) {
    if (kIsWeb) {
      return arrowBack;
    }
    return switch (platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => chevronBack,
      _ => arrowBack,
    };
  }
}
