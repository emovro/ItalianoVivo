part of 'focus.dart';

/// Once a page has no target in a direction, the search continues among the
/// nodes outside the page (sidebar, navigation bar) from the focused control's
/// own rect, so left lands on the sidebar item beside it instead of wrapping.
class PageTraversalPolicy extends ReadingOrderTraversalPolicy
    with _CrossScopeFocus {
  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final scope = currentNode.nearestScope;
    if (scope == null) {
      return super.inDirection(currentNode, direction);
    }
    if (super.inDirection(currentNode, direction)) {
      return true;
    }
    final found = _findOutside(scope, currentNode.rect, direction);
    if (found == null) {
      return false;
    }
    _focusAcross(scope, found, direction);
    return true;
  }

  FocusNode? _findOutside(
    FocusScopeNode scope,
    Rect from,
    TraversalDirection direction,
  ) {
    final root = FocusManager.instance.rootScope;
    for (
      var parent = scope.enclosingScope;
      parent != null && parent != root;
      parent = parent.enclosingScope
    ) {
      final level = parent;
      final candidates = level.traversalDescendants.where(
        (node) => node != scope && _isOutside(node, scope, level),
      );
      final found = _nearestInDirection(from, candidates, direction);
      if (found != null) {
        return found;
      }
    }
    return null;
  }

  static bool _isOutside(
    FocusNode node,
    FocusScopeNode scope,
    FocusScopeNode level,
  ) =>
      !node.ancestors.contains(scope) &&
      !scope.ancestors.contains(node) &&
      _isUncovered(node, level);
}

mixin _CrossScopeFocus on FocusTraversalPolicy {
  // Each policy keeps a history per scope so that reversing a move returns to
  // where it started; a jump between scopes would leave both histories stale.
  void _focusAcross(
    FocusScopeNode from,
    FocusNode target,
    TraversalDirection direction,
  ) {
    invalidateScopeData(from);
    final targetScope = target.nearestScope;
    if (targetScope != null) {
      FocusTraversalGroup.maybeOfNode(target)?.invalidateScopeData(targetScope);
    }
    requestFocusCallback(
      target,
      alignmentPolicy: switch (direction) {
        TraversalDirection.up || TraversalDirection.left =>
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        TraversalDirection.down || TraversalDirection.right =>
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      },
    );
  }
}

bool _isVertical(TraversalDirection direction) =>
    direction == TraversalDirection.up || direction == TraversalDirection.down;

bool _isAhead(Rect from, Rect rect, TraversalDirection direction) =>
    switch (direction) {
      TraversalDirection.up => rect.center.dy <= from.top,
      TraversalDirection.down => rect.center.dy >= from.bottom,
      TraversalDirection.left => rect.center.dx <= from.left,
      TraversalDirection.right => rect.center.dx >= from.right,
    };

bool _isInBand(Rect from, Rect rect, TraversalDirection direction) =>
    _isVertical(direction)
    ? rect.right > from.left && rect.left < from.right
    : rect.bottom > from.top && rect.top < from.bottom;

// A covered route's scope is marked skipped; its nodes stay in the tree.
bool _isUncovered(FocusNode node, FocusScopeNode scope) {
  for (final ancestor in node.ancestors) {
    if (ancestor == scope) {
      return true;
    }
    if (ancestor is FocusScopeNode && ancestor.skipTraversal) {
      return false;
    }
  }
  return true;
}

FocusNode? _nearestInDirection(
  Rect from,
  Iterable<FocusNode> nodes,
  TraversalDirection direction,
) {
  final vertical = _isVertical(direction);
  double along(Rect rect) => math.max(switch (direction) {
    TraversalDirection.up => from.top - rect.bottom,
    TraversalDirection.down => rect.top - from.bottom,
    TraversalDirection.left => from.left - rect.right,
    TraversalDirection.right => rect.left - from.right,
  }, 0);
  double across(Rect rect) => vertical
      ? (rect.center.dx - from.center.dx).abs()
      : (rect.center.dy - from.center.dy).abs();

  final aheadNodes = nodes
      .where((node) => _isAhead(from, node.rect, direction))
      .toList();
  final banded = aheadNodes
      .where((node) => _isInBand(from, node.rect, direction))
      .toList();
  if (banded.isNotEmpty) {
    banded.sort((a, b) {
      final primary = along(a.rect).compareTo(along(b.rect));
      return primary != 0 ? primary : across(a.rect).compareTo(across(b.rect));
    });
    return banded.first;
  }
  if (vertical || aheadNodes.isEmpty) {
    return null;
  }
  aheadNodes.sort((a, b) {
    final primary = across(a.rect).compareTo(across(b.rect));
    return primary != 0 ? primary : along(a.rect).compareTo(along(b.rect));
  });
  return aheadNodes.first;
}
