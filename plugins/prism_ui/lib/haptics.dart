import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/semantics.dart' show LongPressSemanticsEvent;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Touch feedback in one place, so that every control answers a touch the same
/// way. The system's own setting for touch feedback still decides whether any
/// of it is felt.
abstract final class Haptics {
  static void controlTap(BuildContext context) {
    Feedback.forTap(context);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      SystemSound.play(SystemSoundType.click);
    }
    tap();
  }

  static void longPress(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      context.findRenderObject()?.sendSemanticsEvent(const LongPressSemanticsEvent());
      HapticFeedback.vibrate();
    } else {
      Feedback.forLongPress(context);
    }
  }

  /// A press on a button, a row or a card.
  static void tap() => HapticFeedback.lightImpact();

  /// A choice moving from one value to another, or a line being crossed: a
  /// switch, a segment, a card pulled far enough to count.
  static void select() => HapticFeedback.selectionClick();

  /// A decision taken: a verdict given on a card.
  static void confirm() => HapticFeedback.mediumImpact();

  /// Something that finished well: two beats, the second softer.
  static void success() {
    HapticFeedback.mediumImpact();
    Future<void>.delayed(
      const Duration(milliseconds: 90),
      HapticFeedback.lightImpact,
    );
  }

  /// Something that failed.
  static void error() => HapticFeedback.vibrate();
}
