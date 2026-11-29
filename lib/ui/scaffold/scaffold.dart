import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

part 'scaffold_actions.dart';
part 'scaffold_search.dart';

class AppBarSearchState {
  const AppBarSearchState({required this.onSearch, this.query});

  final ValueChanged<String> onSearch;
  final String? query;

  AppBarSearchState withQuery(String? query) =>
      AppBarSearchState(onSearch: onSearch, query: query);
}

typedef AppBarSearchStateBuilder =
    AppBarSearchState? Function(AppBarSearchState? state);

class Scaffold extends StatefulWidget {
  final Widget body;
  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;

  /// Folded into the overflow menu once the bar would hold more than three
  /// buttons, as [primaryAction] and [menuItems] are; [actions] never fold.
  final List<IconButtonData> iconActions;

  /// Answers a form: last in the bar, and in a form sheet the filled default
  /// at its foot beside cancel, where SwiftUI sets one on macOS.
  final IconButtonData? confirmationAction;
  final AppBarSearchState? searchState;

  const Scaffold({
    super.key,
    required this.body,
    this.title,
    this.titleWidget,
    this.actions,
    this.searchState,
    this.iconActions = const [],
    this.confirmationAction,
  });

  @override
  State<Scaffold> createState() => ScaffoldState();
}

class ScaffoldState extends State<Scaffold>
    with SingleTickerProviderStateMixin {
  late final ValueNotifier<AppBarSearchState?> _appBarState;
  final _textController = TextEditingController();
  final _searchFocusNode = FocusNode();
  late final _searchMotion = _SearchMotion(this);
  late final Animation<double> _titleUnderSearch = _searchMotion.drive(
    (frame) => frame.titleOpacity,
  );
  late final Animation<double> _actionsUnderSearch = _searchMotion.drive(
    (frame) => frame.actionsOpacity,
  );
  late final Animation<double> _searchOverBar = _searchMotion.drive(
    (frame) => frame.fieldOpacity,
  );
  late final Animation<double> _leadingUnderSearch = _searchMotion.drive(
    (frame) => frame.leadingOpacity,
  );
  late final Animation<double> _leadUnderSearch = _searchMotion.drive(
    (frame) => frame.leadOpacity,
  );
  final _searchOrigin = ValueNotifier<_SearchOrigin?>(null);
  final _searchCovered = ValueNotifier(false);
  final _searchButtonKey = GlobalKey();
  final _searchLeadKey = GlobalKey();
  final _searchLeadingKey = GlobalKey();
  final _searchFieldKey = GlobalKey();
  final _barKey = GlobalKey();
  var _searchFillsBar = true;

  bool get _isSearch {
    return _appBarState.value?.query != null;
  }

  @override
  void initState() {
    super.initState();
    _appBarState = ValueNotifier(widget.searchState);
    _searchFocusNode.addListener(_handleSearchFocusChange);
    _searchMotion.addStatusListener((status) {
      if (!status.isAnimating) {
        _searchCovered.value = _isSearch;
      }
    });
  }

  Future<void> _updateSearchState(AppBarSearchStateBuilder builder) async {
    _appBarState.value = builder(_appBarState.value);
  }

  void _handleToSearch() {
    _searchOrigin.value = _measureSearchOrigin();
    _updateSearchState((state) => state?.withQuery(''));
    _moveSearch(open: true);
  }

  Rect? _measureInBar(GlobalKey key) {
    final bar = _barKey.currentContext?.findRenderObject();
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || bar is! RenderBox || !box.hasSize) {
      return null;
    }
    return box.localToGlobal(Offset.zero, ancestor: bar) & box.size;
  }

  _SearchOrigin? _measureSearchOrigin() {
    final group = _measureInBar(_searchButtonKey);
    return group == null
        ? null
        : _SearchOrigin.of(
            group,
            lead: _measureInBar(_searchLeadKey),
            leading: _measureInBar(_searchLeadingKey),
          );
  }

  void _moveSearch({required bool open}) {
    _searchCovered.value = false;
    if (context.disableAnimations) {
      _searchMotion.jumpTo(open: open);
      _searchCovered.value = _isSearch;
      return;
    }
    final origin = _searchOrigin.value;
    _searchMotion.moveTo(
      open: open,
      returns: origin == null || !origin.lone
          ? _SearchReturn.group
          : !_searchFillsBar
          ? _SearchReturn.morph
          : origin.leading == null
          ? _SearchReturn.droplet
          : _SearchReturn.pinch,
    );
  }

  // A bar's field at its end folds back once left empty, as a toolbar search
  // field does on macOS; one across the bar waits for its cancel button.
  void _handleSearchFocusChange() {
    if (_searchFocusNode.hasFocus ||
        _searchFillsBar ||
        _textController.text.isNotEmpty) {
      return;
    }
    handleExitSearching();
  }

  @override
  void didUpdateWidget(Scaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchState != widget.searchState) {
      final query = _appBarState.value?.query;
      _appBarState.value = widget.searchState?.withQuery(query);
      if (widget.searchState == null) {
        _searchMotion.jumpTo(open: false);
        _searchCovered.value = false;
      }
    }
  }

  void _handleClearInput() {
    _textController.text = '';
    _appBarState.value?.onSearch('');
  }

  void handleExitSearching() {
    if (!_isSearch) {
      return;
    }
    final field = _measureInBar(_searchFieldKey);
    _searchOrigin.value = _searchOrigin.value?.withField(field);
    _handleClearInput();
    _searchFocusNode.unfocus();
    _updateSearchState((state) => state?.withQuery(null));
    _moveSearch(open: false);
    // The covered bar, search button included, returns with the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _searchOrigin.value =
            _measureSearchOrigin()?.withField(field) ?? _searchOrigin.value;
      }
    });
  }

  @override
  void dispose() {
    _appBarState.dispose();
    _textController.dispose();
    _searchFocusNode.dispose();
    _searchMotion.dispose();
    _searchOrigin.dispose();
    _searchCovered.dispose();
    super.dispose();
  }

  void _closeSheet() => Navigator.of(context).pop();

  Widget _buildPopButton({
    required bool useCloseIcon,
    required VoidCallback onPressed,
  }) {
    final localizations = UiLocalizations.of(context);
    return AppBarActionButton(
      data: useCloseIcon
          ? IconButtonData(
              glyph: Glyphs.close,
              onPressed: onPressed,
              tooltip: localizations.close,
            )
          : IconButtonData(
              glyph: Glyphs.backFor(Theme.of(context).visualPlatform),
              onPressed: onPressed,
              tooltip: localizations.back,
            ),
    );
  }

  Widget? _buildLeading({required bool popsSheet}) {
    final button = _buildLeadingButton(popsSheet: popsSheet);
    return button == null
        ? null
        : Center(
            child: BarItemPresence(child: ElasticPress(child: button)),
          );
  }

  Widget? _buildLeadingButton({required bool popsSheet}) {
    if (popsSheet) {
      return _buildPopButton(useCloseIcon: true, onPressed: _closeSheet);
    }
    final route = ModalRoute.of(context);
    if (route?.impliesAppBarDismissal != true) {
      return null;
    }
    return _buildPopButton(
      useCloseIcon: route is PageRoute && route.fullscreenDialog,
      onPressed: () => Navigator.maybePop(context),
    );
  }

  Widget _buildTitle() =>
      BarItemPresence.title(child: widget.titleWidget ?? Text(widget.title!));

  List<Widget> _buildActions(bool hasSearch) {
    final lead = hasSearch
        ? IconButtonData(
            glyph: Glyphs.search,
            tooltip: UiLocalizations.of(context).search,
            onPressed: _handleToSearch,
          )
        : null;
    final widgets = widget.actions ?? const <Widget>[];
    final fold = _foldBarActions(
      hasLead: lead != null,
      icons: widget.iconActions,
      confirmation: widget.confirmationAction,
      widgetCount: widgets.length,
    );
    final shown = [?lead, ...fold.shown];
    final grouped = shown.length > 1 ? shown.take(_maxGroupedActions) : null;
    final actions = [
      if (grouped != null)
        TonalButtonGroup(
          children: [
            for (final data in grouped)
              identical(data, lead)
                  ? _SearchLead(
                      key: _searchLeadKey,
                      motion: _searchMotion,
                      child: AppBarActionButton(data: data),
                    )
                  : AppBarActionButton(data: data),
          ],
        ),
      for (final data in shown.skip(grouped?.length ?? 0))
        _barButton(
          data,
          icon: identical(data, lead)
              ? _SearchGlyph(
                  motion: _searchMotion,
                  child: GlyphIcon(data.glyph),
                )
              : null,
        ),
      for (final action in widgets) ElasticPress(child: action),
      if (fold.overflow.isNotEmpty)
        ElasticPress(child: _OverflowMenuButton(items: fold.overflow)),
    ];
    if (lead != null) {
      actions.first = KeyedSubtree(
        key: _searchButtonKey,
        child: _SearchSwell(
          motion: _searchMotion,
          width: (grouped?.length ?? 1) * TonalButtonSize.bar.button,
          slotWidth: grouped == null ? 0 : TonalButtonSize.bar.button,
          droplet: grouped == null ? _searchOrigin : null,
          liftOf: (frame) => frame.glassLift + frame.groupSwell,
          child: actions.first,
        ),
      );
    }
    return genActions(actions);
  }

  Widget _buildBarSearch({required bool fills}) {
    final fold = _foldBarActions(hasLead: fills);
    final colorScheme = context.colorScheme;
    final actions = [
      for (final data in fold.shown) _barButton(data),
      if (fold.overflow.isNotEmpty)
        ElasticPress(child: _OverflowMenuButton(items: fold.overflow)),
    ];
    final buttonCount = actions.length;
    return _BarSearch(
      motion: _searchMotion,
      opacity: _searchOverBar,
      origin: _searchOrigin,
      fieldKey: _searchFieldKey,
      searching: _isSearch,
      actions: actions,
      actionsWidth:
          buttonCount * TonalButtonSize.bar.button +
          math.max(0, actions.length - 1) * barButtonGap,
      cancel: fills
          ? _barButton(
              IconButtonData(
                glyph: Glyphs.close,
                tooltip: UiLocalizations.of(context).cancel,
                // Not a navigator pop: before BackLayerScope's entry lands,
                // that would pop the page itself.
                onPressed: handleExitSearching,
              ),
            )
          : null,
      glass: LiquidGlassScope.of(context)
          ? LiquidGlassStyle.regular(colorScheme)
          : null,
      color: context.raisedSurfaceLevel.colorOf(colorScheme),
      // The field's own buttons stay off the bar's button fills and glass.
      field: ButtonTheme(
        data: ButtonTheme.of(context),
        child: SearchField(
          autofocus: true,
          controller: _textController,
          focusNode: _searchFocusNode,
          onChanged: (value) => _appBarState.value?.onSearch(value),
        ),
      ),
    );
  }

  Widget _buildAppBarWrap(Widget appBar, {required bool barSearch}) {
    return TonalButtonTheme(
      glass: LiquidGlassScope.of(context),
      child: Stack(
        key: _barKey,
        fit: StackFit.passthrough,
        children: [
          appBar,
          if (barSearch)
            Positioned.fill(child: _buildBarSearch(fills: _searchFillsBar)),
          if (_isSearch) BackLayerScope(onBack: handleExitSearching),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(_SheetForm form) {
    final isCompact = form.isCompact;
    final isMobileView = ViewScope.isMobileOf(context);
    final pushed =
        !form.popsSheet &&
        isMobileView &&
        ModalRoute.of(context)?.impliesAppBarDismissal == true;
    final compactTitle = isCompact || pushed;
    final titleEndInset = appBarActionInset(
      isCompactBar(context, isMobileView),
    );
    // Under a sheet the bar drops its actions, so none reads as the sheet's.
    final uncovered = ReverseAnimation(sheetCoverOf(context));
    return ScaffoldBar(
      isCompact: isCompact,
      listenable: Listenable.merge([_appBarState, _searchCovered]),
      builder: (_) {
        final searchState = _appBarState.value;
        final leading = _buildLeading(popsSheet: form.popsSheet);
        final barSearch = searchState != null;
        final covered = barSearch && _searchCovered.value;
        final hidesBar = covered && _searchFillsBar;
        Widget underSearch(Widget child, Animation<double> opacity) => barSearch
            ? _UnderBarSearch(
                opacity: opacity,
                searching: _isSearch,
                child: child,
              )
            : child;
        Widget? underField(Widget? child, Animation<double> opacity) =>
            child == null || !_searchFillsBar
            ? child
            : underSearch(child, opacity);
        final searchLeading = barSearch && _searchFillsBar && leading != null
            ? KeyedSubtree(
                key: _searchLeadingKey,
                child: _SearchSwell(
                  motion: _searchMotion,
                  width: TonalButtonSize.bar.button,
                  liftOf: (frame) => frame.glassLift,
                  child: leading,
                ),
              )
            : leading;
        final appBar = AppBar(
          toolbarHeight: isCompact ? sheetToolbarHeight : null,
          centerTitle: isCompact,
          titleTextStyle: compactTitle
              ? AppTextStyle.headline.of(context)
              : AppTextStyle.pageTitle.of(context),
          leading: hidesBar
              ? null
              : underField(searchLeading, _leadingUnderSearch),
          // The leading slot already trails its button by a margin.
          titleSpacing: leading == null ? null : 0,
          title: hidesBar
              ? null
              : underField(
                  leading == null || isCompact
                      ? _buildTitle()
                      : Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: titleEndInset,
                          ),
                          child: _buildTitle(),
                        ),
                  _titleUnderSearch,
                ),
          actions: [
            if (!covered)
              for (final action in _buildActions(searchState != null))
                _presentAction(
                  FadeTransition(
                    opacity: uncovered,
                    child: underSearch(
                      action,
                      action.key == _searchButtonKey
                          ? _leadUnderSearch
                          : _actionsUnderSearch,
                    ),
                  ),
                  gap: action is SizedBox || action is ActionEdgeGap,
                ),
          ],
        );
        return _buildAppBarWrap(appBar, barSearch: barSearch);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.title != null || widget.titleWidget != null);
    final form = _SheetForm.of(context);
    _searchFillsBar = isCompactBar(context, ViewScope.isMobileOf(context));
    return PrismScaffold(bar: _buildAppBar(form), body: widget.body);
  }
}
