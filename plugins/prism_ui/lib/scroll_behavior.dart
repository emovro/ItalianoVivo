import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/floating_card.dart';
import 'package:prism_ui/scroll.dart';
import 'package:prism_ui/scroll_foot_fade.dart';
import 'package:prism_ui/theme_data.dart';

bool isTouchPlatform(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => true,
  TargetPlatform.linux ||
  TargetPlatform.macOS ||
  TargetPlatform.windows => false,
};

class BaseScrollBehavior extends ScrollBehavior {
  const BaseScrollBehavior();

  @override
  TargetPlatform getPlatform(BuildContext context) =>
      Theme.of(context).visualPlatform;

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.mouse,
    PointerDeviceKind.unknown,
  };

  bool showScrollbar(BuildContext context) =>
      !isTouchPlatform(getPlatform(context));

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) == Axis.horizontal ||
        !showScrollbar(context)) {
      return child;
    }
    return Scrollbar(controller: details.controller, child: child);
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    final indicated = switch (getPlatform(context)) {
      TargetPlatform.android => StretchingOverscrollIndicator(
        axisDirection: details.direction,
        clipBehavior: details.decorationClipBehavior ?? Clip.hardEdge,
        child: child,
      ),
      TargetPlatform.fuchsia => GlowingOverscrollIndicator(
        axisDirection: details.direction,
        color: Theme.of(context).colorScheme.secondary,
        child: child,
      ),
      TargetPlatform.iOS ||
      TargetPlatform.linux ||
      TargetPlatform.macOS ||
      TargetPlatform.windows => child,
    };
    // On a floating card, what a list brings up from under the card's foot
    // comes up out of the card.
    return details.direction == AxisDirection.down &&
            FloatingCardScope.isIn(context)
        ? ScrollFootFade(child: indicated)
        : indicated;
  }
}

class ShowBarScrollBehavior extends BaseScrollBehavior {
  const ShowBarScrollBehavior();

  @override
  bool showScrollbar(BuildContext context) => true;
}

mixin ScrubbableScrollPosition on ScrollPosition {
  bool isScrubbing = false;
}

/// Lays a list out in its first frame at an offset given past its end, as
/// one opening at its newest item asks with double.maxFinite. Flutter keeps
/// that offset through the first layout, which builds no item, and springs
/// back to the end a frame later, the first frame a pushed page moves in.
mixin InitialPixelsInRange on ScrollPosition {
  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    if (!hasContentDimensions && hasPixels) {
      final inRange = clampDouble(pixels, minScrollExtent, maxScrollExtent);
      if (inRange != pixels) {
        correctPixels(inRange);
        return false;
      }
    }
    return super.applyContentDimensions(minScrollExtent, maxScrollExtent);
  }
}

/// Drags move the sheet until it opens fully, so a scrollbar hides till then.
mixin SheetScrollController on ScrollController {
  ValueListenable<bool> get sheetOpen;
}
