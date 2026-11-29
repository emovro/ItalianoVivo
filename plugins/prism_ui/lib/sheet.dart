import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/l10n.dart';
import 'package:prism_ui/color.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/inherited.dart';
import 'package:prism_ui/shape.dart';

import 'side_sheet.dart';
import 'snap_sheet.dart';

enum SheetType {
  page,
  bottomSheet,
  sideSheet;

  bool get isCompact => this == bottomSheet;
}

/// A sheet shrinks back about its top behind a sheet that rises over it, and
/// shows this much of itself above that one, as iOS 27's do.
const stackedSheetPeek = 10.0;
const stackedSheetScale = 0.9204;

const _sheetCorner = 38.0;

const sheetFloatInset = 8.0;

/// A foot rounder than a square display's corners would show beside it;
/// where the platform reports no corners, a floating foot matches the top.
BorderRadius floatingSheetRadius(BorderRadius? display, double float) {
  final corners = display ?? BorderRadius.zero;
  Radius top(Radius corner) => Radius.circular(
    corner.x > 0 ? math.min(corner.x, _sheetCorner) : AppCorner.xxl,
  );
  Radius foot(Radius corner) => Radius.circular(
    lerpDouble(
      math.min(corner.x, _sheetCorner),
      corner.x > 0 ? _sheetCorner : AppCorner.xxl,
      float,
    )!,
  );
  return BorderRadius.only(
    topLeft: top(corners.topLeft),
    topRight: top(corners.topRight),
    bottomLeft: foot(corners.bottomLeft),
    bottomRight: foot(corners.bottomRight),
  );
}

BorderRadius bottomSheetRadiusOf(BuildContext context) =>
    floatingSheetRadius(MediaQuery.displayCornerRadiiOf(context), 0);

class SheetCornersScope
    extends InheritedNotifier<ValueListenable<BorderRadius>> {
  const SheetCornersScope({
    super.key,
    required ValueListenable<BorderRadius> corners,
    required super.child,
  }) : super(notifier: corners);
}

/// A bottom sheet nine tenths of the screen tall on a phone, else a side
/// sheet.
Future<T?> showSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  if (context.isMobileView) {
    return _showBottomSheet<T>(context, builder: builder);
  }
  return _showSideSheet<T>(context, builder: builder);
}

Future<T?> _showBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(context);
  return navigator.push(
    SnapSheetRoute<T>(
      builder: (sheetContext, _) => builder(sheetContext),
      detents: const [0.9],
      sheetBarrierColor: context.colorScheme.modalScrim,
      barrierLabel: UiLocalizations.of(context).close,
    ),
  );
}

Future<T?> _showSideSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalSideSheet<T>(
    context: context,
    barrierColor: context.colorScheme.modalScrim,
    builder: (sheetContext) {
      return SheetProvider(
        type: SheetType.sideSheet,
        child: builder(sheetContext),
      );
    },
  );
}
