import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A line of text on a pressed card, as it shows there: its words, style,
/// scaling and place on screen, and what tells the card it is away, so that
/// the card leaves its place empty while a page carries it.
///
/// A card that lies in a stack of cards, each over the one before as a
/// wallet's are, also has [pocket], how far down it the card over it begins
/// (null for the last card, which nothing covers), and [out], true while the
/// card itself is out of its place, so that it leaves the place empty for the
/// page going back into it. [look] is the card's decoration, which that page
/// takes on as it goes back.
typedef PressedText = ({
  String text,
  TextStyle style,
  TextScaler textScaler,
  Rect rect,
  ValueNotifier<bool>? away,
  double? pocket,
  ValueNotifier<bool>? out,
  Decoration? look,
});

/// A press, as [PressOrigin.take] hands it to the page it opens.
typedef PressedAt = ({
  Rect rect,
  ValueNotifier<Offset>? lift,
  PressedText? text,
  double? radius,
  Color? tint,
});

/// Where the last press landed, so that a page it opens can grow out of the
/// very thing that was pressed, as a popup menu grows out of its button.
abstract final class PressOrigin {
  /// How long a press stays the origin of what it opens.
  static const _freshFor = Duration(seconds: 5);

  static PressedAt? _last;
  static final _since = Stopwatch();

  /// Remembers where the widget at [context] lies on screen, and the [lift]
  /// that moves it, through which a page it opens makes the control itself
  /// rise past its place and settle as the page returns into it, as a popup
  /// menu's control does.
  ///
  /// A card pressed with [carry], the key of a [Text] on it, opens its page by
  /// growing from its own shape, corners of [radius], and carries that text to
  /// the page's [FloatingCardTitle] and back; see [FloatingCardRoute]. [away]
  /// is true while the text is off the card. A card in a stack also gives
  /// [pocket] and [out] (see [PressedText]): its page then goes back into it
  /// as a card into a wallet, down into its place from above and behind the
  /// card over it.
  ///
  /// A control filled with a see-through [tint] over the card it sits on
  /// gives it, so that a page dropping out of it starts in the colour it
  /// shows, and melts back into that colour, rather than the card's.
  static void record(
    BuildContext context, {
    ValueNotifier<Offset>? lift,
    GlobalKey? carry,
    ValueNotifier<bool>? away,
    double? radius,
    double? pocket,
    ValueNotifier<bool>? out,
    Color? tint,
  }) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) {
      return;
    }
    final paragraph = carry?.currentContext?.findRenderObject();
    _last = (
      rect: _onScreen(box),
      lift: lift,
      text:
          paragraph is RenderParagraph &&
              paragraph.attached &&
              paragraph.hasSize
          ? (
              text: paragraph.text.toPlainText(),
              style: paragraph.text.style ?? const TextStyle(),
              textScaler: paragraph.textScaler,
              rect: _onScreen(paragraph),
              away: away,
              pocket: pocket,
              out: out,
              look: _lookOf(box),
            )
          : null,
      radius: radius,
      tint: tint,
    );
    _since
      ..reset()
      ..start();
  }

  /// The decoration a pressed card is drawn with: its own box's, or that of
  /// the first one down through boxes that only wrap it (semantics, a
  /// listener), each of which lies just where the card does.
  static Decoration? _lookOf(RenderBox box) {
    RenderObject? node = box;
    while (node is RenderProxyBox) {
      if (node is RenderDecoratedBox) {
        return node.decoration;
      }
      node = node.child;
    }
    return null;
  }

  static Rect _onScreen(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  /// The last press, once: a page opened later without one, or long after
  /// it, has no origin.
  static PressedAt? take() {
    final last = _last;
    _last = null;
    if (last == null || last.rect.isEmpty || _since.elapsed > _freshFor) {
      return null;
    }
    return last;
  }
}
