import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

/// Where a dialog opens: on the navigator of the alert host route the focus
/// is in, if any, else on the root one.
BuildContext _dialogContext() {
  var context = FocusManager.instance.primaryFocus?.context;
  while (context != null) {
    final route = ModalRoute.of(context);
    if (route is AlertHostRoute) {
      final host = route.navigator;
      if (host != null && host.mounted) {
        return host.context;
      }
      break;
    }
    context = route?.navigator?.context;
  }
  return rootNavigatorKey.currentContext!;
}

Future<T?> showCommonDialog<T>({
  required Widget child,
  BuildContext? context,
}) => showFloatingDialog<T>(context: context ?? _dialogContext(), child: child);

/// Asks to confirm a step that deletes or resets something.
Future<bool?> showMessage({
  required InlineSpan message,
  String? title,
  String? confirmText,
}) => _show(
  message: message,
  title: title,
  confirmText: confirmText,
  confirming: true,
);

/// A message with nothing to decide, acknowledged with a single button.
Future<void> showAlert({required InlineSpan message, String? title}) =>
    _show(message: message, title: title, confirming: false);

Future<bool?> _show({
  required InlineSpan message,
  required bool confirming,
  String? title,
  String? confirmText,
}) {
  return showFloatingDialog<bool>(
    context: _dialogContext(),
    child: Builder(
      builder: (context) {
        return AlertDialog(
          title: title ?? '提示',
          destructive: confirming,
          actions: [
            if (confirming)
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('取消'),
              ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmText ?? '确定'),
            ),
          ],
          child: SelectableText.rich(
            TextSpan(children: [message]),
            style: const TextStyle(overflow: TextOverflow.visible),
          ),
        );
      },
    ),
  );
}
