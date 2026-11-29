part of '../floating_card.dart';

/// Where the system's back gesture holds a card: shrunk about its middle and
/// moved off it.
@immutable
class _Held {
  const _Held(this.scale, this.shift);

  static const none = _Held(1, Offset.zero);

  final double scale;
  final Offset shift;

  bool get isNone => scale == 1 && shift == Offset.zero;

  /// [card] as held.
  Rect apply(Rect card) => Rect.fromCenter(
    center: card.center + shift,
    width: card.width * scale,
    height: card.height * scale,
  );

  /// What takes [card] to where it is held.
  Matrix4 transformOf(Rect card) {
    final middle = card.center;
    return Matrix4.translationValues(
        middle.dx + shift.dx,
        middle.dy + shift.dy,
        0,
      )
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-middle.dx, -middle.dy, 0, 1);
  }

  static _Held lerp(_Held a, _Held b, double t) => _Held(
    lerpDouble(a.scale, b.scale, t)!,
    Offset.lerp(a.shift, b.shift, t)!,
  );

  @override
  bool operator ==(Object other) =>
      other is _Held && other.scale == scale && other.shift == shift;

  @override
  int get hashCode => Object.hash(scale, shift);
}

/// Hands a resting card to the system's back gesture. As the finger comes in
/// from the screen's edge the card shrinks, leans away from that edge and
/// follows the finger up or down a little; let go, it goes back as for the
/// back button, from where the gesture left it; called off, it settles back
/// into place. Only the card on top takes the gesture.
class _BackGesture extends StatefulWidget {
  const _BackGesture({required this.route, required this.child});

  final FloatingCardRoute<dynamic> route;
  final Widget child;

  @override
  State<_BackGesture> createState() => _BackGestureState();
}

class _BackGestureState extends State<_BackGesture>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _edgeWidth = 24.0;
  static const _minimumFlingDistance = 20.0;
  static const _flingVelocity = 550.0;

  late final _settle = AnimationController(vsync: this, duration: _Back.settle)
    ..addListener(_settling);
  late final _EdgeBackRecognizer _edgeDrag;
  var _settlingFrom = _Held.none;
  Offset? _touchedAt;
  var _edgeDistance = 0.0;
  var _edgeCommitDistance = 1.0;
  bool _dragging = false;
  bool _dismissingKeyboard = false;

  ValueNotifier<_Held> get _held => widget.route._held;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _edgeDrag = _EdgeBackRecognizer(debugOwner: this)
      ..dragStartBehavior = DragStartBehavior.down
      ..onlyAcceptDragOnThreshold = true
      ..onStart = (details) {
        if (!_takes) {
          return;
        }
        _dragging = true;
        _edgeDistance = 0;
        _start(details.globalPosition);
      }
      ..onUpdate = (details) {
        if (!_dragging) {
          return;
        }
        final from = _touchedAt!;
        _edgeDistance =
            (details.globalPosition.dx - from.dx) * _edgeDrag.inward;
        if (!_dismissingKeyboard) {
          _follow(
            (_edgeDistance / _edgeCommitDistance).clamp(0.0, 1.0),
            details.globalPosition,
            _edgeDrag.inward,
          );
        }
      }
      ..onEnd = (details) {
        if (!_dragging) {
          return;
        }
        _dragging = false;
        final velocity = (details.primaryVelocity ?? 0) * _edgeDrag.inward;
        final commits = velocity >= _flingVelocity
            ? _edgeDistance >= _minimumFlingDistance
            : velocity > -_flingVelocity &&
                  _edgeDistance >= _edgeCommitDistance;
        if (_edgeDrag.wasCanceled || !commits || !_takes) {
          _letGo();
        } else if (_dismissingKeyboard) {
          FocusManager.instance.primaryFocus?.unfocus();
        } else {
          handleCommitBackGesture();
        }
      }
      ..onCancel = () {
        if (_dragging) {
          _dragging = false;
          _letGo();
        }
      };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _edgeDrag.dispose();
    _settle.dispose();
    super.dispose();
  }

  /// Whether the gesture is the card's: it rests on top, and so does every
  /// route the navigator it is in lies on.
  bool get _takes {
    final route = widget.route;
    if (!route.isCurrent || !route.popGestureEnabled) {
      return false;
    }
    var navigator = route.navigator;
    while (navigator != null && navigator.mounted) {
      final carrier = ModalRoute.of(navigator.context);
      if (carrier == null) {
        break;
      }
      if (!carrier.isCurrent) {
        return false;
      }
      navigator = carrier.navigator;
    }
    return true;
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_takes) {
      return false;
    }
    _start(backEvent.touchOffset);
    handleUpdateBackGestureProgress(backEvent);
    return true;
  }

  void _start(Offset? at) {
    _settle.stop();
    _touchedAt = at;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    _follow(
      backEvent.progress,
      backEvent.touchOffset,
      backEvent.swipeEdge == SwipeEdge.left ? 1.0 : -1.0,
    );
  }

  @override
  void handleCancelBackGesture() => _letGo();

  @override
  void handleCommitBackGesture() {
    final route = widget.route;
    final navigator = route.navigator;
    if (navigator == null) {
      _letGo();
      return;
    }
    // A page that will not go yet is let go of where it stands.
    navigator.maybePop().whenComplete(() {
      if (mounted &&
          route.isCurrent &&
          route.animation?.status == AnimationStatus.completed) {
        _letGo();
      }
    });
  }

  void _follow(double progress, Offset? at, double away) {
    final amount = Curves.easeOutCubic.transform(progress);
    final from = _touchedAt;
    final follow = from == null || at == null
        ? 0.0
        : ((at.dy - from.dy) * _Back.follow).clamp(
            -_Back.followMost,
            _Back.followMost,
          );
    _held.value = _Held(
      1 - _Back.shrink * amount,
      Offset(away * _Back.lean * amount, follow * amount),
    );
  }

  void _letGo() {
    _settlingFrom = _held.value;
    if (_settlingFrom.isNone) {
      return;
    }
    _settle.forward(from: 0);
  }

  void _settling() {
    _held.value = _Held.lerp(
      _settlingFrom,
      _Held.none,
      Curves.easeOutCubic.transform(_settle.value),
    );
  }

  void _trackEdge(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.touch ||
        _edgeDrag.isTracking ||
        !_takes) {
      return;
    }
    final width = MediaQuery.sizeOf(context).width;
    final x = event.position.dx;
    if (x > _edgeWidth && x < width - _edgeWidth) {
      return;
    }
    _edgeCommitDistance = width * 0.27;
    _dismissingKeyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    _edgeDrag.inward = x <= _edgeWidth ? 1 : -1;
    _edgeDrag.addPointer(event);
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      return widget.child;
    }
    return Listener(
      onPointerDown: _trackEdge,
      behavior: HitTestBehavior.translucent,
      child: widget.child,
    );
  }
}

class _EdgeBackRecognizer extends HorizontalDragGestureRecognizer {
  _EdgeBackRecognizer({super.debugOwner});

  double inward = 1;
  bool isTracking = false;
  bool wasCanceled = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    isTracking = true;
    wasCanceled = false;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) {
      wasCanceled = true;
    }
    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    isTracking = false;
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved * inward >
      computeHitSlop(pointerDeviceKind, gestureSettings);
}
