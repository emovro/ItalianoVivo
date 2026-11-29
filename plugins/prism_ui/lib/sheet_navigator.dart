import 'package:flutter/widgets.dart';

final _covers = Expando<ProxyAnimation>();

ProxyAnimation _coverOf(Route<dynamic> route) =>
    _covers[route] ??= ProxyAnimation(kAlwaysDismissedAnimation);

/// Hands the route below the sheet's entrance, for it to step back behind.
mixin SheetCoverRouteMixin<T> on TransitionRoute<T> {
  ProxyAnimation? _covered;

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    super.didChangePrevious(previousRoute);
    _uncover();
    if (previousRoute != null) {
      _covered = _coverOf(previousRoute)..parent = animation;
    }
  }

  void _uncover() {
    final covered = _covered;
    if (covered != null && covered.parent == animation) {
      covered.parent = kAlwaysDismissedAnimation;
    }
    _covered = null;
  }

  @override
  void dispose() {
    _uncover();
    super.dispose();
  }
}

/// Runs to 1 as a sheet covers the page or sheet that [context] is on.
Animation<double> sheetCoverOf(BuildContext context) {
  final route = ModalRoute.of(context);
  return route == null ? kAlwaysDismissedAnimation : _coverOf(route);
}
