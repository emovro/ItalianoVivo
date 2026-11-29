import 'package:flutter/foundation.dart';
import 'package:prism_ui/icons/icons.dart';

/// One action button: its glyph, what it does, and how it shows.
@immutable
class IconButtonData {
  const IconButtonData({
    required this.glyph,
    required this.onPressed,
    this.tooltip,
    this.badge = false,
  });

  final Glyph glyph;
  final VoidCallback? onPressed;
  final String? tooltip;

  /// A small dot on the glyph: there is something new behind the button.
  final bool badge;

  @override
  bool operator ==(Object other) =>
      other is IconButtonData &&
      other.glyph == glyph &&
      other.onPressed == onPressed &&
      other.tooltip == tooltip &&
      other.badge == badge;

  @override
  int get hashCode => Object.hash(glyph, onPressed, tooltip, badge, null);
}
