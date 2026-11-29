import 'package:juanjuan/enum/enum.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/glyph.dart';

@immutable
class NavigationItem {
  const NavigationItem({
    required this.glyph,
    required this.label,
    required this.builder,
  });

  final Glyph glyph;
  final PageLabel label;
  final WidgetBuilder builder;
}
