// Lucide icons (https://lucide.dev, ISC License) and Tabler Icons v3.35.0
// (https://tabler.io/icons, MIT License), traced as strokes by GlyphPath.
import 'package:prism_ui/icons/glyph.dart';

abstract final class AppGlyphs {
  static const profiles = Glyph([
    GlyphPath('M18 21a8 8 0 0 0-16 0', role: GlyphRole.line),
    GlyphPath('M5 8A5 5 0 1 0 15 8A5 5 0 1 0 5 8Z', role: GlyphRole.line),
    GlyphPath(
      'M22 20c0-3.37-2-6.5-4-8a5 5 0 0 0-.45-8.3',
      role: GlyphRole.line,
    ),
  ]);

  static const clock = Glyph([
    GlyphPath(
      'M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12Z',
      role: GlyphRole.line,
    ),
    GlyphPath('M12 6v6l4 2', role: GlyphRole.line),
  ]);

  static const target = Glyph([
    GlyphPath(
      'M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12Z',
      role: GlyphRole.line,
    ),
    GlyphPath('M6 12A6 6 0 1 0 18 12A6 6 0 1 0 6 12Z', role: GlyphRole.line),
    GlyphPath('M10 12A2 2 0 1 0 14 12A2 2 0 1 0 10 12Z', role: GlyphRole.line),
  ]);

  static const languages = Glyph([
    GlyphPath('m5 8 6 6', role: GlyphRole.line),
    GlyphPath('m4 14 6-6 2-3', role: GlyphRole.line),
    GlyphPath('M2 5h12', role: GlyphRole.line),
    GlyphPath('M7 2h1', role: GlyphRole.line),
    GlyphPath('m22 22-5-10-5 10', role: GlyphRole.line),
    GlyphPath('M14 18h6', role: GlyphRole.line),
  ]);

  static const chevronForward = Glyph([
    GlyphPath('m9 18 6-6-6-6', role: GlyphRole.line),
  ]);

  static const refresh = Glyph([
    GlyphPath('M20 11a8.1 8.1 0 0 0 -15.5 -2m-.5 -4v4h4', role: GlyphRole.line),
    GlyphPath('M4 13a8.1 8.1 0 0 0 15.5 2m.5 4v-4h-4', role: GlyphRole.line),
  ]);

  /// Lucide's undo-2: a step back.
  static const undo = Glyph([
    GlyphPath('M9 14 4 9l5-5', role: GlyphRole.line),
    GlyphPath(
      'M4 9h10.5a5.5 5.5 0 0 1 5.5 5.5a5.5 5.5 0 0 1-5.5 5.5H11',
      role: GlyphRole.line,
    ),
  ], matchTextDirection: true);

  static const reset = Glyph([
    GlyphPath(
      'M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8',
      role: GlyphRole.line,
    ),
    GlyphPath('M3 3v5h5', role: GlyphRole.line),
  ]);

  static const export = Glyph([
    GlyphPath('M12 3v12', role: GlyphRole.line),
    GlyphPath('m17 8-5-5-5 5', role: GlyphRole.line),
    GlyphPath(
      'M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4',
      role: GlyphRole.line,
    ),
  ]);

  static const add = Glyph([
    GlyphPath('M5 12h14', role: GlyphRole.line),
    GlyphPath('M12 5v14', role: GlyphRole.line),
  ]);

  static const addCircle = Glyph([
    GlyphPath(
      'M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12Z',
      role: GlyphRole.line,
    ),
    GlyphPath('M8 12h8', role: GlyphRole.line),
    GlyphPath('M12 8v8', role: GlyphRole.line),
  ]);

  static const close = Glyph([
    GlyphPath('M18 6l-12 12', role: GlyphRole.line),
    GlyphPath('M6 6l12 12', role: GlyphRole.line),
  ]);

  static const checkCircle = Glyph([
    GlyphPath(
      'M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12Z',
      role: GlyphRole.line,
    ),
    GlyphPath('m16 9-5.5 5.5L8 12', role: GlyphRole.line),
  ]);

  static const info = Glyph([
    GlyphPath('M3 12a9 9 0 1 0 18 0a9 9 0 0 0 -18 0', role: GlyphRole.line),
    GlyphPath('M12 9h.01', role: GlyphRole.line),
    GlyphPath('M11 12h1v4h1', role: GlyphRole.line),
  ]);

  static const warning = Glyph([
    GlyphPath(
      'm21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3',
      role: GlyphRole.line,
    ),
    GlyphPath('M12 9v4', role: GlyphRole.line),
    GlyphPath('M12 17h.01', role: GlyphRole.line),
  ]);

  static const edit = Glyph([
    GlyphPath(
      'M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z',
      role: GlyphRole.line,
    ),
    GlyphPath('m15 5 4 4', role: GlyphRole.line),
  ]);

  static const delete = Glyph([
    GlyphPath('M10 11v6', role: GlyphRole.line),
    GlyphPath('M14 11v6', role: GlyphRole.line),
    GlyphPath('M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6', role: GlyphRole.line),
    GlyphPath('M3 6h18', role: GlyphRole.line),
    GlyphPath('M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2', role: GlyphRole.line),
  ]);

  static const paste = Glyph([
    GlyphPath(
      'M9 5h-2a2 2 0 0 0 -2 2v12a2 2 0 0 0 2 2h10a2 2 0 0 0 2 -2v-12a2 2 0 0 0 -2 -2h-2',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M9 3m0 2a2 2 0 0 1 2 -2h2a2 2 0 0 1 2 2v0a2 2 0 0 1 -2 2h-2a2 2 0 0 1 -2 -2z',
      role: GlyphRole.line,
    ),
  ]);

  static const selectAll = Glyph([
    GlyphPath(
      'M8 8m0 1a1 1 0 0 1 1 -1h6a1 1 0 0 1 1 1v6a1 1 0 0 1 -1 1h-6a1 1 0 0 1 -1 -1z',
      role: GlyphRole.line,
    ),
    GlyphPath('M12 20v.01', role: GlyphRole.line),
    GlyphPath('M16 20v.01', role: GlyphRole.line),
    GlyphPath('M8 20v.01', role: GlyphRole.line),
    GlyphPath('M4 20v.01', role: GlyphRole.line),
    GlyphPath('M4 16v.01', role: GlyphRole.line),
    GlyphPath('M4 12v.01', role: GlyphRole.line),
    GlyphPath('M4 8v.01', role: GlyphRole.line),
    GlyphPath('M4 4v.01', role: GlyphRole.line),
    GlyphPath('M8 4v.01', role: GlyphRole.line),
    GlyphPath('M12 4v.01', role: GlyphRole.line),
    GlyphPath('M16 4v.01', role: GlyphRole.line),
    GlyphPath('M20 4v.01', role: GlyphRole.line),
    GlyphPath('M20 8v.01', role: GlyphRole.line),
    GlyphPath('M20 12v.01', role: GlyphRole.line),
    GlyphPath('M20 16v.01', role: GlyphRole.line),
    GlyphPath('M20 20v.01', role: GlyphRole.line),
  ]);

  static const deselect = Glyph([
    GlyphPath('M12 8h3a1 1 0 0 1 1 1v3', role: GlyphRole.line),
    GlyphPath('M16 16h-7a1 1 0 0 1 -1 -1v-7', role: GlyphRole.line),
    GlyphPath('M12 20v.01', role: GlyphRole.line),
    GlyphPath('M16 20v.01', role: GlyphRole.line),
    GlyphPath('M8 20v.01', role: GlyphRole.line),
    GlyphPath('M4 20v.01', role: GlyphRole.line),
    GlyphPath('M4 16v.01', role: GlyphRole.line),
    GlyphPath('M4 12v.01', role: GlyphRole.line),
    GlyphPath('M4 8v.01', role: GlyphRole.line),
    GlyphPath('M8 4v.01', role: GlyphRole.line),
    GlyphPath('M12 4v.01', role: GlyphRole.line),
    GlyphPath('M16 4v.01', role: GlyphRole.line),
    GlyphPath('M20 4v.01', role: GlyphRole.line),
    GlyphPath('M20 8v.01', role: GlyphRole.line),
    GlyphPath('M20 12v.01', role: GlyphRole.line),
    GlyphPath('M20 16v.01', role: GlyphRole.line),
    GlyphPath('M3 3l18 18', role: GlyphRole.line),
  ]);

  static const importFile = Glyph([
    GlyphPath('M12 15V3', role: GlyphRole.line),
    GlyphPath(
      'M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4',
      role: GlyphRole.line,
    ),
    GlyphPath('m7 10 5 5 5-5', role: GlyphRole.line),
  ]);

  static const link = Glyph([
    GlyphPath(
      'M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71',
      role: GlyphRole.line,
    ),
  ]);

  static const settings = Glyph([
    GlyphPath(
      'M9.671 4.136a2.34 2.34 0 0 1 4.659 0 2.34 2.34 0 0 0 3.319 1.915 2.34 2.34 0 0 1 2.33 4.033 2.34 2.34 0 0 0 0 3.831 2.34 2.34 0 0 1-2.33 4.033 2.34 2.34 0 0 0-3.319 1.915 2.34 2.34 0 0 1-4.659 0 2.34 2.34 0 0 0-3.32-1.915 2.34 2.34 0 0 1-2.33-4.033 2.34 2.34 0 0 0 0-3.831A2.34 2.34 0 0 1 6.35 6.051a2.34 2.34 0 0 0 3.319-1.915',
      role: GlyphRole.line,
    ),
    GlyphPath('M9 12A3 3 0 1 0 15 12A3 3 0 1 0 9 12Z', role: GlyphRole.line),
  ]);

  static const sparkle = Glyph([
    GlyphPath(
      'M11.017 2.814a1 1 0 0 1 1.966 0l1.051 5.558a2 2 0 0 0 1.594 1.594l5.558 1.051a1 1 0 0 1 0 1.966l-5.558 1.051a2 2 0 0 0-1.594 1.594l-1.051 5.558a1 1 0 0 1-1.966 0l-1.051-5.558a2 2 0 0 0-1.594-1.594l-5.558-1.051a1 1 0 0 1 0-1.966l5.558-1.051a2 2 0 0 0 1.594-1.594z',
      role: GlyphRole.line,
    ),
    GlyphPath('M20 2v4', role: GlyphRole.line),
    GlyphPath('M22 4h-4', role: GlyphRole.line),
    GlyphPath('M2 20A2 2 0 1 0 6 20A2 2 0 1 0 2 20Z', role: GlyphRole.line),
  ]);

  static const layers = Glyph([
    GlyphPath(
      'M12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83z',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M2 12a1 1 0 0 0 .58.91l8.6 3.91a2 2 0 0 0 1.65 0l8.58-3.9A1 1 0 0 0 22 12',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M2 17a1 1 0 0 0 .58.91l8.6 3.91a2 2 0 0 0 1.65 0l8.58-3.9A1 1 0 0 0 22 17',
      role: GlyphRole.line,
    ),
  ]);

  static const sun = Glyph([
    GlyphPath('M8 12A4 4 0 1 0 16 12A4 4 0 1 0 8 12Z', role: GlyphRole.line),
    GlyphPath('M12 2v2', role: GlyphRole.line),
    GlyphPath('M12 20v2', role: GlyphRole.line),
    GlyphPath('m4.93 4.93 1.41 1.41', role: GlyphRole.line),
    GlyphPath('m17.66 17.66 1.41 1.41', role: GlyphRole.line),
    GlyphPath('M2 12h2', role: GlyphRole.line),
    GlyphPath('M20 12h2', role: GlyphRole.line),
    GlyphPath('m6.34 17.66-1.41 1.41', role: GlyphRole.line),
    GlyphPath('m19.07 4.93-1.41 1.41', role: GlyphRole.line),
  ]);

  static const palette = Glyph([
    GlyphPath(
      'M12 22a1 1 0 0 1 0-20 10 9 0 0 1 10 9 5 5 0 0 1-5 5h-2.25a1.75 1.75 0 0 0-1.4 2.8l.3.4a1.75 1.75 0 0 1-1.4 2.8z',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M13 6.5A0.5 0.5 0 1 0 14 6.5A0.5 0.5 0 1 0 13 6.5Z',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M17 10.5A0.5 0.5 0 1 0 18 10.5A0.5 0.5 0 1 0 17 10.5Z',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M6 12.5A0.5 0.5 0 1 0 7 12.5A0.5 0.5 0 1 0 6 12.5Z',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M8 7.5A0.5 0.5 0 1 0 9 7.5A0.5 0.5 0 1 0 8 7.5Z',
      role: GlyphRole.line,
    ),
  ]);

  static const eyedropper = Glyph([
    GlyphPath(
      'm12 9-8.414 8.414A2 2 0 0 0 3 18.828v1.344a2 2 0 0 1-.586 1.414A2 2 0 0 1 3.828 21h1.344a2 2 0 0 0 1.414-.586L15 12',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'm18 9 .4.4a1 1 0 1 1-3 3l-3.8-3.8a1 1 0 1 1 3-3l.4.4 3.4-3.4a1 1 0 1 1 3 3z',
      role: GlyphRole.line,
    ),
    GlyphPath('m2 22 .414-.414', role: GlyphRole.line),
  ]);

  static const motion = Glyph([
    GlyphPath('M12.8 19.6A2 2 0 1 0 14 16H2', role: GlyphRole.line),
    GlyphPath('M17.5 8a2.5 2.5 0 1 1 2 4H2', role: GlyphRole.line),
    GlyphPath('M9.8 4.4A2 2 0 1 1 11 8H2', role: GlyphRole.line),
  ]);

  static const liquidGlass = Glyph([
    GlyphPath(
      'M5.116 4.104A1 1 0 0 1 6.11 3h11.78a1 1 0 0 1 .994 1.105L17.19 20.21A2 2 0 0 1 15.2 22H8.8a2 2 0 0 1-2-1.79z',
      role: GlyphRole.line,
    ),
    GlyphPath('M6 12a5 5 0 0 1 6 0 5 5 0 0 0 6 0', role: GlyphRole.line),
  ]);

  static const photos = Glyph([
    GlyphPath(
      'm22 11-1.296-1.296a2.4 2.4 0 0 0-3.408 0L11 16',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M4 8a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2',
      role: GlyphRole.line,
    ),
    GlyphPath('M12 7A1 1 0 1 0 14 7A1 1 0 1 0 12 7Z', role: GlyphRole.line),
    GlyphPath(
      'M10 2H20A2 2 0 0 1 22 4V14A2 2 0 0 1 20 16H10A2 2 0 0 1 8 14V4A2 2 0 0 1 10 2Z',
      role: GlyphRole.line,
    ),
  ]);

  static const camera = Glyph([
    GlyphPath(
      'M13.997 4a2 2 0 0 1 1.76 1.05l.486.9A2 2 0 0 0 18.003 7H20a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2h1.997a2 2 0 0 0 1.759-1.048l.489-.904A2 2 0 0 1 10.004 4z',
      role: GlyphRole.line,
    ),
    GlyphPath('M9 13A3 3 0 1 0 15 13A3 3 0 1 0 9 13Z', role: GlyphRole.line),
  ]);

  static const swap = Glyph([
    GlyphPath('M7 10h14l-4 -4', role: GlyphRole.line),
    GlyphPath('M17 14h-14l4 4', role: GlyphRole.line),
  ]);

  static const statistics = Glyph([
    GlyphPath('M3 3v16a2 2 0 0 0 2 2h16', role: GlyphRole.line),
    GlyphPath('M18 17V9', role: GlyphRole.line),
    GlyphPath('M13 17V5', role: GlyphRole.line),
    GlyphPath('M8 17v-3', role: GlyphRole.line),
  ]);

  static const pronunciation = Glyph([
    GlyphPath(
      'M11 4.702a.705.705 0 0 0-1.203-.498L6.413 7.587A1.4 1.4 0 0 1 5.416 8H3a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h2.416a1.4 1.4 0 0 1 .997.413l3.383 3.384A.705.705 0 0 0 11 19.298z',
      role: GlyphRole.line,
    ),
    GlyphPath('M16 9a5 5 0 0 1 0 6', role: GlyphRole.line),
    GlyphPath('M19.364 18.364a9 9 0 0 0 0-12.728', role: GlyphRole.line),
  ]);

  static const broom = Glyph([
    GlyphPath('m16 22-1-4', role: GlyphRole.line),
    GlyphPath(
      'M19 14a1 1 0 0 0 1-1v-1a2 2 0 0 0-2-2h-3a1 1 0 0 1-1-1V4a2 2 0 0 0-4 0v5a1 1 0 0 1-1 1H6a2 2 0 0 0-2 2v1a1 1 0 0 0 1 1',
      role: GlyphRole.line,
    ),
    GlyphPath(
      'M19 14H5l-1.973 6.767A1 1 0 0 0 4 22h16a1 1 0 0 0 .973-1.233z',
      role: GlyphRole.line,
    ),
    GlyphPath('m8 22 1-4', role: GlyphRole.line),
  ]);
}
