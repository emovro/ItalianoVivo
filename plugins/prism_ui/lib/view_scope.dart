import 'package:flutter/widgets.dart';

/// Whether the app lays out as on a phone.
class ViewScope extends InheritedWidget {
  const ViewScope({super.key, required this.isMobile, required super.child});

  final bool isMobile;

  static bool isMobileOf(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<ViewScope>()
        : context.getInheritedWidgetOfExactType<ViewScope>();
    assert(scope != null, 'No ViewScope found above $context.');
    return scope!.isMobile;
  }

  @override
  bool updateShouldNotify(ViewScope oldWidget) =>
      isMobile != oldWidget.isMobile;
}
