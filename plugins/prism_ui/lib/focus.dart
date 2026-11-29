import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'focus_moved_by_key.dart';
part 'focus_traversal.dart';

class PageFocusScope extends StatefulWidget {
  final Widget child;

  const PageFocusScope({super.key, required this.child});

  @override
  State<PageFocusScope> createState() => _PageFocusScopeState();
}

class _PageFocusScopeState extends State<PageFocusScope> {
  final FocusScopeNode _node = FocusScopeNode()
    ..traversalEdgeBehavior = TraversalEdgeBehavior.parentScope
    ..directionalTraversalEdgeBehavior = TraversalEdgeBehavior.parentScope;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusScope.withExternalFocusNode(
      focusScopeNode: _node,
      child: widget.child,
    );
  }
}

// Keys that press the focused control.
final _selectKeys = {
  LogicalKeyboardKey.select,
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.gameButtonA,
};

/// Keeps [FocusMovedByKey] listening for as long as it stands.
class KeyFocusTracker extends StatefulWidget {
  final Widget child;

  const KeyFocusTracker({super.key, required this.child});

  @override
  State<KeyFocusTracker> createState() => _KeyFocusTrackerState();
}

class _KeyFocusTrackerState extends State<KeyFocusTracker> {
  @override
  void initState() {
    super.initState();
    FocusMovedByKey.instance._attach();
  }

  @override
  void dispose() {
    FocusMovedByKey.instance._detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
