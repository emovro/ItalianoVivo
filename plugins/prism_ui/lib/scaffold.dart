import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/context.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/models.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/theme_data.dart';
import 'package:prism_ui/typography.dart';
import 'package:prism_ui/view_scope.dart';

import 'button.dart';
import 'common_button.dart';
import 'inherited.dart';
import 'sheet.dart';
import 'sheet_header.dart';
import 'bar_item_presence.dart';

class ScaffoldSurface {
  const ScaffoldSurface._({
    required this.isModal,
    required this.isCompact,
    required this.hasDragHandle,
  });

  factory ScaffoldSurface.of(BuildContext context) {
    final provider = SheetProvider.of(context);
    return ScaffoldSurface._(
      isModal: provider != null && provider.type != SheetType.page,
      isCompact: provider?.type.isCompact ?? false,
      hasDragHandle: provider?.type == SheetType.bottomSheet,
    );
  }

  final bool isModal;
  final bool isCompact;
  final bool hasDragHandle;
}

/// A page's or a sheet's layout, which knows nothing of what fills its slots.
class PrismScaffold extends StatelessWidget {
  const PrismScaffold({super.key, required this.bar, required this.body});

  final PreferredSizeWidget bar;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final surface = ScaffoldSurface.of(context);
    final isCompact = surface.isCompact;
    // A bottom sheet sizes to its content.
    final hugsContent = isCompact;
    // The page's bar floats over its body, which finds the bar's height in
    // its MediaQuery top padding.
    final barFloats = !isCompact;
    final bodyLayer = SafeArea(
      top: !barFloats,
      bottom: false,
      child: Builder(
        builder: (context) {
          final overlap = barFloats
              ? MediaQuery.paddingOf(context).top
              : sheetAppBarHeight;
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: hugsContent ? MainAxisSize.min : MainAxisSize.max,
            children: [
              Flexible(
                fit: hugsContent ? FlexFit.loose : FlexFit.tight,
                child: body,
              ),
            ],
          );
          return FloatingBarScope(
            inset: overlap,
            child: overlap > 0
                ? _FocusClearOfBar(inset: overlap, child: content)
                : content,
          );
        },
      ),
    );
    if (!isCompact) {
      return _ScaffoldFrame(
        bar: bar,
        body: _BodyScope(child: bodyLayer),
      );
    }
    final sheetBody = FloatingHeaderBody(
      backgroundColor: SurfaceLevel.page.colorOf(context.colorScheme),
      header: SheetToolBar(appBar: bar, dragHandle: surface.hasDragHandle),
      body: bodyLayer,
    );
    if (!hugsContent) {
      return _ScaffoldFrame(body: sheetBody);
    }
    final hugging = Column(
      mainAxisSize: MainAxisSize.min,
      children: [Flexible(child: sheetBody)],
    );
    return surface.hasDragHandle
        ? ClipRSuperellipse(
            borderRadius: bottomSheetRadiusOf(context),
            child: hugging,
          )
        : hugging;
  }
}

/// The bar a [PrismScaffold] lays out: what [builder] draws, floating over a
/// page and clear of the window's controls.
class ScaffoldBar extends StatelessWidget implements PreferredSizeWidget {
  const ScaffoldBar({
    super.key,
    required this.isCompact,
    required this.listenable,
    required this.builder,
  });

  final bool isCompact;

  final Listenable listenable;
  final WidgetBuilder builder;

  @override
  Size get preferredSize =>
      Size.fromHeight(isCompact ? sheetToolbarHeight : pageToolbarHeight);

  Widget _floating(BuildContext context, Widget bar) {
    final top = MediaQuery.paddingOf(context).top;
    return FloatingHeader(
      backgroundColor: SurfaceLevel.page.colorOf(context.colorScheme),
      fadeStart: top / (top + pageToolbarHeight),
      overhang: _headerOverhang,
      child: bar,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final bar = builder(context);
        return isCompact ? bar : _floating(context, bar);
      },
    );
  }
}

/// Keeps rebuilds in the body to its own layer.
class _BodyScope extends StatelessWidget {
  const _BodyScope({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _BodyBoundary(child: LayoutBuilder(builder: (_, _) => child));
  }
}

class _BodyBoundary extends SingleChildRenderObjectWidget {
  const _BodyBoundary({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBodyBoundary();
}

class _RenderBodyBoundary extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    child?.layout(constraints);
  }
}

/// Flutter reveals a focused control against the viewport alone, which runs
/// under a floating bar, so keyboard traversal would park it there.
class _FocusClearOfBar extends StatefulWidget {
  const _FocusClearOfBar({required this.inset, required this.child});

  final double inset;
  final Widget child;

  @override
  State<_FocusClearOfBar> createState() => _FocusClearOfBarState();
}

class _FocusClearOfBarState extends State<_FocusClearOfBar> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    super.dispose();
  }

  void _handleFocusChange() {
    final manager = FocusManager.instance;
    final focused = manager.primaryFocus?.context;
    if (manager.highlightMode != FocusHighlightMode.traditional ||
        focused == null ||
        focused.findAncestorStateOfType<_FocusClearOfBarState>() != this) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(focused));
  }

  void _reveal(BuildContext focused) {
    if (!mounted || !focused.mounted) {
      return;
    }
    var scrollable = Scrollable.maybeOf(focused);
    while (scrollable != null && scrollable.position.axis != Axis.vertical) {
      scrollable = Scrollable.maybeOf(scrollable.context);
    }
    final body = context.findRenderObject();
    final target = focused.findRenderObject();
    final viewport = scrollable?.context.findRenderObject();
    if (scrollable == null ||
        body is! RenderBox ||
        target is! RenderBox ||
        viewport is! RenderBox) {
      return;
    }
    final barBottom = body.localToGlobal(Offset.zero).dy + widget.inset;
    final covered = barBottom - target.localToGlobal(Offset.zero).dy;
    if (covered <= 0 || viewport.localToGlobal(Offset.zero).dy >= barBottom) {
      return;
    }
    final position = scrollable.position;
    final delta = axisDirectionIsReversed(position.axisDirection)
        ? covered
        : -covered;
    position.jumpTo(
      (position.pixels + delta).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// An app bar action from [IconButtonData], standing in a spinner while the
/// action runs.
class AppBarActionButton extends StatelessWidget {
  const AppBarActionButton({super.key, required this.data, this.icon});

  final IconButtonData data;

  /// Stands in for the glyph of [data].
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final glyph = icon ?? GlyphIcon(data.glyph);
    return IconButton(
      tooltip: data.tooltip,
      onPressed: data.onPressed,
      icon: BarItemGlyph(
        child: data.badge
            ? Stack(
                clipBehavior: Clip.none,
                children: [
                  glyph,
                  Positioned(
                    top: -1,
                    right: -2,
                    child: SizedBox.square(
                      dimension: 8,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: context.colorScheme.error,
                          shape: const CircleBorder(),
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : glyph,
      ),
    );
  }
}

const double appBarActionSpace = 4;

const double barButtonGap = 8;
const double _headerOverhang = 16;

/// Where a filled button sits from the app bar edge, leading included: the
/// layout margin iOS gives a compact and a regular width.
double appBarActionInset(bool compact) => compact ? 16 : 20;

double appBarLeadingWidth(bool compact) =>
    TonalButtonSize.bar.button + appBarActionInset(compact) * 2;

/// A phone view or a sheet: an iOS compact width.
bool isCompactBar(BuildContext context, bool isMobileView) {
  final sheet = SheetProvider.of(context)?.type;
  return isMobileView || (sheet != null && sheet != SheetType.page);
}

List<Widget> genActions(List<Widget> actions) => <Widget>[
  ...separatedBy(actions, const SizedBox(width: barButtonGap)),
  const ActionEdgeGap(),
];

/// The room after a bar's last action, as far in as its buttons sit.
class ActionEdgeGap extends StatelessWidget {
  const ActionEdgeGap({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: appBarActionInset(
      isCompactBar(context, ViewScope.isMobileOf(context)),
    ),
  );
}

/// The surface a page or a sheet lays out on, with [bar] over the top of
/// [body], which runs under it with the bar's height as its top padding.
class _ScaffoldFrame extends StatelessWidget {
  const _ScaffoldFrame({this.bar, required this.body});

  final PreferredSizeWidget? bar;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bar = this.bar;
    final barHeight = bar == null
        ? 0.0
        : mediaQuery.padding.top + bar.preferredSize.height;
    var bodyData = mediaQuery
        .removePadding(removeTop: bar != null)
        .removeViewInsets(removeBottom: true);
    if (bar != null) {
      bodyData = bodyData.copyWith(
        padding: bodyData.padding.copyWith(top: barHeight),
      );
    }
    return Surface(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            bottom: mediaQuery.viewInsets.bottom,
            child: Align(
              alignment: Alignment.topLeft,
              child: MediaQuery(data: bodyData, child: body),
            ),
          ),
          if (bar != null)
            Positioned(
              left: 0,
              top: 0,
              right: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: barHeight),
                child: MediaQuery(
                  data: mediaQuery.removePadding(removeBottom: true),
                  child: bar,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A page's or a sheet's bar: the toolbar Material 3's app bar lays out, on
/// no surface of its own. Below the top padding it is [toolbarHeight] tall,
/// a page's bar by default.
class AppBar extends StatelessWidget {
  const AppBar({
    super.key,
    this.leading,
    this.title,
    this.actions = const [],
    this.centerTitle = false,
    this.titleSpacing,
    this.toolbarHeight,
    this.titleTextStyle,
  });

  static const _maxTitleTextScale = 1.34;

  final Widget? leading;
  final Widget? title;
  final List<Widget> actions;
  final bool centerTitle;
  final double? titleSpacing;
  final double? toolbarHeight;
  final TextStyle? titleTextStyle;

  static SystemUiOverlayStyle _overlayStyleOn(Color color) {
    final luminance = color.computeLuminance();
    final style = (luminance + 0.05) * (luminance + 0.05) > 0.15
        ? SystemUiOverlayStyle.dark
        : SystemUiOverlayStyle.light;
    return SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarBrightness: style.statusBarBrightness,
      statusBarIconBrightness: style.statusBarIconBrightness,
      systemStatusBarContrastEnforced: style.systemStatusBarContrastEnforced,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final compact = isCompactBar(context, ViewScope.isMobileOf(context));
    final leading = this.leading;
    Widget? title = this.title;
    if (title != null) {
      title = MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTitleTextScale,
        child: DefaultTextStyle(
          style:
              titleTextStyle ??
              AppTextStyle.title3
                  .of(context)
                  .copyWith(color: colorScheme.onSurface),
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          child: Semantics(
            namesRoute: switch (defaultTargetPlatform) {
              TargetPlatform.iOS || TargetPlatform.macOS => null,
              _ => true,
            },
            header: true,
            child: _AppBarTitleBox(child: title),
          ),
        ),
      );
    }
    final toolbar = NavigationToolbar(
      leading: leading == null
          ? null
          : ConstrainedBox(
              constraints: BoxConstraints.tightFor(
                width: appBarLeadingWidth(compact),
              ),
              child: leading,
            ),
      middle: title,
      trailing: actions.isEmpty
          ? null
          : IconTheme.merge(
              data: IconThemeData(
                color: colorScheme.onSurfaceVariant,
                size: 24,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
      centerMiddle: centerTitle,
      middleSpacing: titleSpacing ?? NavigationToolbar.kMiddleSpacing,
    );
    return Semantics(
      container: true,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _overlayStyleOn(colorScheme.surface),
        // The ink of a control in the bar, which would fall under the
        // header's fade on the page's own surface.
        child: Surface.transparent(
          child: Semantics(
            explicitChildNodes: true,
            child: Align(
              alignment: Alignment.topCenter,
              child: SafeArea(
                bottom: false,
                child: CustomSingleChildLayout(
                  delegate: _ToolbarLayout(toolbarHeight ?? pageToolbarHeight),
                  child: IconTheme.merge(
                    data: IconThemeData(color: colorScheme.onSurface, size: 24),
                    child: DefaultTextStyle(
                      style: AppTextStyle.subheadline
                          .of(context)
                          .copyWith(color: colorScheme.onSurface),
                      child: toolbar,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays the toolbar out at the foot of a bar that may be cut short.
class _ToolbarLayout extends SingleChildLayoutDelegate {
  const _ToolbarLayout(this.toolbarHeight);

  final double toolbarHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.tighten(height: toolbarHeight);

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, toolbarHeight);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(0, size.height - childSize.height);

  @override
  bool shouldRelayout(_ToolbarLayout oldDelegate) =>
      toolbarHeight != oldDelegate.toolbarHeight;
}

/// Centres the title in its slot without capping its height.
class _AppBarTitleBox extends SingleChildRenderObjectWidget {
  const _AppBarTitleBox({required Widget super.child});

  @override
  _RenderAppBarTitleBox createRenderObject(BuildContext context) =>
      _RenderAppBarTitleBox(textDirection: Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAppBarTitleBox renderObject,
  ) {
    renderObject.textDirection = Directionality.of(context);
  }
}

class _RenderAppBarTitleBox extends RenderAligningShiftedBox {
  _RenderAppBarTitleBox({super.textDirection})
    : super(alignment: Alignment.center);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final inner = constraints.copyWith(maxHeight: double.infinity);
    return constraints.constrain(child!.getDryLayout(inner));
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final inner = constraints.copyWith(maxHeight: double.infinity);
    final child = this.child;
    if (child == null) {
      return null;
    }
    final result = child.getDryBaseline(inner, baseline);
    if (result == null) {
      return null;
    }
    final childSize = child.getDryLayout(inner);
    return result +
        resolvedAlignment
            .alongOffset(getDryLayout(constraints) - childSize as Offset)
            .dy;
  }

  @override
  void performLayout() {
    child!.layout(
      constraints.copyWith(maxHeight: double.infinity),
      parentUsesSize: true,
    );
    size = constraints.constrain(child!.size);
    alignChild();
  }
}

Iterable<Widget> separatedBy(Iterable<Widget> items, Widget separator) sync* {
  final iterator = items.iterator;
  if (!iterator.moveNext()) {
    return;
  }
  yield iterator.current;
  while (iterator.moveNext()) {
    yield separator;
    yield iterator.current;
  }
}
