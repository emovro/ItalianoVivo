part of 'scaffold.dart';

const _maxBarButtons = 3;
const _maxGroupedActions = 2;

Widget _presentAction(Widget action, {required bool gap}) =>
    gap ? action : BarItemPresence(child: action);

Widget _barButton(IconButtonData data, {Widget? icon}) => ElasticPress(
  enabled: data.onPressed != null,
  child: AppBarActionButton(data: data, icon: icon),
);

/// The icon buttons the bar has room for beside what it holds already, and
/// the rest as items of its overflow menu.
({List<IconButtonData> shown, List<PopupMenuItem> overflow}) _foldBarActions({
  required bool hasLead,
  List<IconButtonData> icons = const [],
  IconButtonData? confirmation,
  int widgetCount = 0,
}) {
  final fixed =
      (hasLead ? 1 : 0) + widgetCount + (confirmation == null ? 0 : 1);
  if (fixed + icons.length <= _maxBarButtons) {
    return (shown: [...icons, ?confirmation], overflow: const []);
  }
  final slots = math.max(0, _maxBarButtons - 1 - fixed);
  return (
    shown: [...icons.take(slots), ?confirmation],
    overflow: [
      for (final data in icons.skip(slots))
        PopupMenuItem(
          glyph: data.glyph,
          label: data.tooltip ?? '',
          checked: null,
          onPressed: data.onPressed,
        ),
    ],
  );
}

class _OverflowMenuButton extends StatelessWidget {
  const _OverflowMenuButton({required this.items});

  final List<PopupMenuItem> items;

  @override
  Widget build(BuildContext context) {
    return PopupAnchor(
      targetBuilder: (open) => IconButton(
        tooltip: UiLocalizations.of(context).more,
        onPressed: open,
        icon: const BarItemGlyph(child: GlyphIcon(Glyphs.more)),
      ),
      popupBuilder: (_) => PopupMenu(items: items),
    );
  }
}

/// What the surface asks of this scaffold's bar: compact in a sheet, and led
/// by the sheet's own close button in a modal one.
class _SheetForm {
  const _SheetForm({required this.isCompact, required this.popsSheet});

  factory _SheetForm.of(BuildContext context) {
    final surface = ScaffoldSurface.of(context);
    return _SheetForm(isCompact: surface.isCompact, popsSheet: surface.isModal);
  }

  final bool isCompact;

  /// Whether the sheet's own close button leads the bar, as SwiftUI places
  /// one in `.cancellationAction`.
  final bool popsSheet;
}
