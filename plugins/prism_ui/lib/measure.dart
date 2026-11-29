import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/typography.dart';

typedef _TextMeasureKey = (String?, TextStyle?, int?, TextDirection?);

class Measure {
  static const _textMeasureCacheLimit = 512;

  final TextScaler _textScaler;
  final BuildContext context;
  final Map<_TextMeasureKey, Size> _textSizeCache = {};

  Measure.of(this.context, double textScaleFactor)
    : _textScaler = TextScaler.linear(textScaleFactor);

  Size computeTextSize(Text text) {
    final key = (text.data, text.style, text.maxLines, text.textDirection);
    final cached = _textSizeCache[key];
    if (cached != null) {
      return cached;
    }
    if (_textSizeCache.length >= _textMeasureCacheLimit) {
      _textSizeCache.clear();
    }
    final painter = TextPainter(
      text: TextSpan(text: text.data, style: text.style),
      maxLines: text.maxLines,
      textScaler: _textScaler,
      ellipsis: '...',
      locale: Localizations.localeOf(context),
      textDirection: text.textDirection ?? TextDirection.ltr,
    )..layout();
    try {
      return _textSizeCache[key] = painter.size;
    } finally {
      painter.dispose();
    }
  }

  final Map<AppTextStyle, double> _textHeights = {};

  double textHeight(AppTextStyle style) => _textHeights[style] ??=
      computeTextSize(Text('X', style: style.of(context))).height;

  double get listTitleHeight => textHeight(AppTextStyle.body);

  double get cardHeaderHeight => textHeight(AppTextStyle.headline);

  double get listRowHeight =>
      max(listRowMinHeight, listTitleHeight + 2 * listRowVerticalPadding);
}

class MeasureScope extends InheritedWidget {
  const MeasureScope({super.key, required this.measure, required super.child});

  final Measure measure;

  static Measure of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MeasureScope>();
    assert(scope != null, 'No MeasureScope found above $context.');
    return scope!.measure;
  }

  @override
  bool updateShouldNotify(MeasureScope oldWidget) =>
      measure != oldWidget.measure;
}
