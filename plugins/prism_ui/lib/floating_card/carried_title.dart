part of '../floating_card.dart';

/// Whether a card grown out of a card on the page is carrying its page's
/// [FloatingCardTitle] in or back, and so drawing it itself.
class CardFlight extends ChangeNotifier {
  CardFlight._();

  bool _flying = false;

  bool get flying => _flying;

  /// The title the card carries the text to and from.
  _RenderCarriedTitle? _title;

  void _fly(bool value) {
    if (value == _flying) {
      return;
    }
    _flying = value;
    notifyListeners();
  }
}

/// The title of a page on a floating card that grew out of a card carrying a
/// line of text ([PressOrigin.record]'s carry): the card brings that line here
/// as it grows, moving it and turning it into this one, and takes it back as
/// it shrinks. Off such a card it is plain text.
///
/// It keeps to one line, shrunk to fit when the words are long, so that it is
/// the very line the card carries rather than two that turn into one; words
/// too long to shrink that far run on to more lines at the least size instead.
class FloatingCardTitle extends StatelessWidget {
  const FloatingCardTitle(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  /// The least a title is shrunk to keep it on one line.
  static const _leastScale = 0.6;

  @override
  Widget build(BuildContext context) {
    final flight = FloatingCardScope.flightOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final measuring = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final width = measuring.width;
        measuring.dispose();
        if (width * _leastScale > constraints.maxWidth) {
          return _CarriedTitle(
            flight: flight,
            child: Text(
              text,
              style: style.copyWith(
                fontSize: (style.fontSize ?? 14) * _leastScale,
              ),
            ),
          );
        }
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: _CarriedTitle(
            flight: flight,
            child: Text(text, style: style, maxLines: 1, softWrap: false),
          ),
        );
      },
    );
  }
}

class _CarriedTitle extends SingleChildRenderObjectWidget {
  const _CarriedTitle({required this.flight, super.child});

  final CardFlight? flight;

  @override
  _RenderCarriedTitle createRenderObject(BuildContext context) =>
      _RenderCarriedTitle(flight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCarriedTitle renderObject,
  ) {
    renderObject.flight = flight;
  }
}

/// Lays its text out where it rests and leaves the drawing to the card while
/// the card carries it.
class _RenderCarriedTitle extends RenderProxyBox {
  _RenderCarriedTitle(this._flight);

  CardFlight? _flight;

  set flight(CardFlight? value) {
    if (value == _flight) {
      return;
    }
    if (attached) {
      _leave();
      _flight = value;
      _join();
    } else {
      _flight = value;
    }
    markNeedsPaint();
  }

  void _join() {
    final flight = _flight;
    if (flight == null) {
      return;
    }
    flight
      .._title = this
      ..addListener(markNeedsPaint);
  }

  void _leave() {
    final flight = _flight;
    if (flight == null) {
      return;
    }
    if (identical(flight._title, this)) {
      flight._title = null;
    }
    flight.removeListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_flight?.flying ?? false) {
      return;
    }
    super.paint(context, offset);
  }
}

/// Draws the line a growing card carries, at [progress] of the growth: from
/// where it lay on the pressed card to where the page's title rests, at the
/// same place on the card's corner, baselines in line, its type growing from
/// the one to the other, then turning into the title's own.
class _CarriedText {
  TextPainter? _from;
  PressedText? _fromText;
  TextPainter? _to;
  InlineSpan? _toSpan;
  double? _toWidth;

  /// [card] is the morph the title's place is measured in; [anchor] is where
  /// the pressed card lies, on screen as [carried] is; [pageScale] is how
  /// large the page is drawn, as the back gesture left it.
  void paint(
    Canvas canvas,
    Offset offset, {
    required RenderBox card,
    required PressedText carried,
    required RenderParagraph title,
    required Rect anchor,
    required Rect platter,
    required double progress,
    required double pageScale,
  }) {
    final from = _fromPainter(carried);
    final to = _toPainter(title);
    const alphabetic = TextBaseline.alphabetic;
    final fromBaseline = from.computeDistanceToActualBaseline(alphabetic);
    final toBaseline = to.computeDistanceToActualBaseline(alphabetic);
    final fromAt =
        carried.rect.topLeft - anchor.topLeft + Offset(0, fromBaseline);
    final placed = title.getTransformTo(card);
    final toAt =
        MatrixUtils.transformPoint(placed, Offset(0, toBaseline)) * pageScale;
    final baseline = platter.topLeft + Offset.lerp(fromAt, toAt, progress)!;
    final fromSize = carried.textScaler.scale(carried.style.fontSize ?? 14);
    final toSize = title.textScaler.scale(title.text.style?.fontSize ?? 14);
    // How much the page shrinks its title to fit, for a long word: measured
    // on the title's width, as a shrink in the plane leaves depth's scale at
    // one, which is what the largest scale on any axis would give.
    final width = title.size.width;
    final shown = width <= 0
        ? 1.0
        : MatrixUtils.transformRect(placed, Offset.zero & title.size).width /
              width;
    // Of the page's type: the pressed card's at the start, at rest the
    // title's as the page shows it.
    final scale = lerpDouble(fromSize / toSize, shown * pageScale, progress)!;
    final restyle = _Grow.restyle.transform(progress.clamp(0.0, 1.0));

    void draw(TextPainter painter, double size, double base, double alpha) {
      if (alpha <= 0) {
        return;
      }
      final origin = offset + baseline - Offset(0, base * size);
      canvas
        ..save()
        ..translate(origin.dx, origin.dy)
        ..scale(size);
      if (alpha < 1) {
        canvas.saveLayer(
          (Offset.zero & painter.size).inflate(2),
          Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
        );
        painter.paint(canvas, Offset.zero);
        canvas.restore();
      } else {
        painter.paint(canvas, Offset.zero);
      }
      canvas.restore();
    }

    draw(from, scale * toSize / fromSize, fromBaseline, 1 - restyle);
    draw(to, scale, toBaseline, restyle);
  }

  /// The line as it lay on the pressed card, cut short as it was there.
  TextPainter _fromPainter(PressedText carried) {
    final cached = _from;
    if (cached != null && identical(carried, _fromText)) {
      return cached;
    }
    cached?.dispose();
    _fromText = carried;
    return _from = TextPainter(
      text: TextSpan(text: carried.text, style: carried.style),
      textDirection: TextDirection.ltr,
      textScaler: carried.textScaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: carried.rect.width + 1);
  }

  /// The page's title as it is laid out.
  TextPainter _toPainter(RenderParagraph title) {
    final width = title.size.width;
    final cached = _to;
    if (cached != null && _toSpan == title.text && _toWidth == width) {
      return cached;
    }
    cached?.dispose();
    _toSpan = title.text;
    _toWidth = width;
    return _to = TextPainter(
      text: title.text,
      textAlign: title.textAlign,
      textDirection: title.textDirection,
      textScaler: title.textScaler,
      maxLines: title.maxLines,
      locale: title.locale,
      strutStyle: title.strutStyle,
      textWidthBasis: title.textWidthBasis,
      textHeightBehavior: title.textHeightBehavior,
    )..layout(maxWidth: width + 1);
  }

  void dispose() {
    _from?.dispose();
    _to?.dispose();
  }
}
