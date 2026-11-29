import 'package:flutter/widgets.dart';

extension TextStyleExtension on TextStyle {
  TextStyle get toTabular =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
