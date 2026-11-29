import 'package:flutter/foundation.dart';
import 'package:prism_ui/color.dart' show ColorStyle;

@immutable
class ThemeColorsSelectorState {
  const ThemeColorsSelectorState({
    required this.primaryColor,
    required this.primaryColors,
    required this.colorStyle,
    required this.isDefault,
  });

  final int? primaryColor;
  final List<int> primaryColors;
  final ColorStyle colorStyle;
  final bool isDefault;

  @override
  bool operator ==(Object other) =>
      other is ThemeColorsSelectorState &&
      other.primaryColor == primaryColor &&
      listEquals(other.primaryColors, primaryColors) &&
      other.colorStyle == colorStyle &&
      other.isDefault == isDefault;

  @override
  int get hashCode => Object.hash(
    primaryColor,
    Object.hashAll(primaryColors),
    colorStyle,
    isDefault,
  );
}
