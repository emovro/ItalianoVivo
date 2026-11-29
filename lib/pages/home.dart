import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/enum/enum.dart';
import 'package:juanjuan/models/common.dart';
import 'package:juanjuan/providers/providers.dart';
import 'package:juanjuan/ui/icons/icons.dart';
import 'package:juanjuan/views/navigation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _items = navigationItems;
  late final PageController _pageController = PageController(
    initialPage: _indexOf(ref.read(currentPageLabelProvider)),
  );
  List<int>? _order;
  int _slide = 0;

  List<PageLabel> get _labels => [for (final item in _items) item.label];

  int _indexOf(PageLabel pageLabel) {
    final index = _labels.indexOf(pageLabel);
    return index == -1 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    ref.listenManual(currentPageLabelProvider, (previous, next) {
      if (previous != next) {
        _toPage(next);
      }
    });
  }

  Future<void> _toPage(PageLabel pageLabel) async {
    if (!mounted) {
      return;
    }
    final index = _indexOf(pageLabel);
    final tabAnimation = ref.read(appSettingProvider).tabAnimation;
    final isMobile = ref.read(isMobileViewProvider);
    final slide = ++_slide;
    final page = _pageController.hasClients
        ? _pageController.page?.round() ?? index
        : index;
    final current = _order?[page] ?? page;
    if (_order != null) {
      setState(() => _order = null);
      _pageController.jumpToPage(current);
    }
    if (!isMobile) {
      _pageController.jumpToPage(index);
      return;
    }
    // As TabBarView does, so no page between is built and painted on the way.
    if ((index - current).abs() > 1) {
      final adjacent = index > current ? index - 1 : index + 1;
      setState(() {
        _order = List.generate(_items.length, (item) => item)
          ..[adjacent] = current
          ..[current] = adjacent;
      });
      _pageController.jumpToPage(adjacent);
    }
    final fade = tabAnimation == TabAnimation.fade;
    await _pageController.animateToPage(
      index,
      duration: fade ? fadeTabDuration : kTabScrollDuration,
      curve: fade ? fadeTabCurve : Curves.easeOut,
    );
    if (mounted && slide == _slide && _order != null) {
      setState(() => _order = null);
    }
  }

  void _handleBack() {
    final current = ref.read(currentPageLabelProvider);
    if (current != PageLabel.learn) {
      ref.read(currentPageLabelProvider.notifier).value = PageLabel.learn;
      return;
    }
    SystemNavigator.pop();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentPage = ref.watch(currentPageLabelProvider);
    final currentIndex = _indexOf(currentPage);
    final floating = ref.watch(
      appSettingProvider.select((state) => state.floatingNavigationBar),
    );
    final isMobile = ref.watch(isMobileViewProvider);
    final fade = ref.watch(
      appSettingProvider.select(
        (state) => state.tabAnimation == TabAnimation.fade,
      ),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Surface(
        color: SurfaceLevel.page.colorOf(context.colorScheme),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: FocusTraversalGroup(
                      policy: PageTraversalPolicy(),
                      child: BottomInsetScope(
                        inset: floating ? NavigationDock.insetOf(context) : 0,
                        child: MediaQuery.removePadding(
                          removeBottom: true,
                          removeLeft: isMobile,
                          removeRight: isMobile,
                          context: context,
                          child: PageView.builder(
                            controller: _pageController,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _items.length,
                            findChildIndexCallback: (key) {
                              if (key is! ValueKey<PageLabel>) {
                                return null;
                              }
                              final index = _labels.indexOf(key.value);
                              if (index == -1) {
                                return null;
                              }
                              return _order?.indexOf(index) ?? index;
                            },
                            itemBuilder: (context, index) {
                              final item = _items[_order?[index] ?? index];
                              final page = _NavigationPage(
                                key: ValueKey(item.label),
                                item: item,
                                isActive: item.label == currentPage,
                              );
                              return _FadeTabPage(
                                key: page.key,
                                controller: _pageController,
                                position: index,
                                enabled: fade,
                                child: page,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: 0,
                    end: 0,
                    bottom: 0,
                    child: AnimatedVisibility(
                      visible: floating,
                      child: BarItemPresence.held(
                        child: _NavigationPadding(
                          child: NavigationDock(
                            destinations: [
                              for (final item in _items)
                                NavigationDockDestination(
                                  glyph: item.glyph,
                                  label: item.label.label,
                                ),
                            ],
                            selectedIndex: currentIndex,
                            onSelected: (index) {
                              ref
                                      .read(currentPageLabelProvider.notifier)
                                      .value =
                                  _items[index].label;
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AnimatedVisibility(
              visible: !floating,
              child: _NavigationPadding(
                child: NavigationBar(
                  destinations: [
                    for (final (index, item) in _items.indexed)
                      NavigationDestination(
                        icon: AnimatedGlyph(
                          glyph: item.glyph,
                          filled: index == currentIndex,
                        ),
                        label: item.label.label,
                      ),
                  ],
                  selectedIndex: currentIndex,
                  onDestinationSelected: (index) {
                    ref.read(currentPageLabelProvider.notifier).value =
                        _items[index].label;
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavigationPadding extends StatelessWidget {
  const _NavigationPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.removePadding(
      removeTop: true,
      removeLeft: true,
      removeRight: true,
      context: context,
      child: child,
    );
  }
}

class _NavigationPage extends StatelessWidget {
  const _NavigationPage({
    super.key,
    required this.item,
    required this.isActive,
  });

  final NavigationItem item;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final view = PageFocusScope(
      child: KeyedSubtree(
        key: GlobalObjectKey(item.label),
        child: item.builder(context),
      ),
    );
    return PageActivityScope(
      isActive: isActive,
      child: TickerMode(
        enabled: isActive,
        child: ExcludeFocus(
          excluding: !isActive,
          child: KeyboardInsetHold(child: view),
        ),
      ),
    );
  }
}

const _restingDelta = 0.001;

/// Cancels the page view's slide so a tab switch cross-fades in place, and
/// wraps every page even when off so switching the setting keeps their state.
class _FadeTabPage extends StatefulWidget {
  const _FadeTabPage({
    super.key,
    required this.controller,
    required this.position,
    required this.enabled,
    required this.child,
  });

  final PageController controller;
  final int position;
  final bool enabled;
  final Widget child;

  @override
  State<_FadeTabPage> createState() => _FadeTabPageState();
}

class _FadeTabPageState extends State<_FadeTabPage> {
  final _snapshot = SnapshotController();

  @override
  void dispose() {
    _snapshot.dispose();
    super.dispose();
  }

  // Not controller.page: it clamps to the extent of the last layout, which a
  // page inserted before the current one outgrows before the next layout.
  double get _delta {
    final controller = widget.controller;
    if (!controller.hasClients) {
      return 0;
    }
    final metrics = controller.position;
    if (!metrics.hasContentDimensions || metrics.viewportDimension == 0) {
      return 0;
    }
    final page = metrics.pixels / metrics.viewportDimension;
    return (widget.position - page).clamp(-1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (_, child) {
        final offset = _delta;
        _snapshot.allowSnapshotting = offset.abs() > _restingDelta;
        final delta = widget.enabled ? offset : 0.0;
        return FractionalTranslation(
          translation: Offset(-delta, 0),
          child: Opacity(opacity: 1 - delta.abs(), child: child),
        );
      },
      child: SnapshotWidget(
        controller: _snapshot,
        mode: SnapshotMode.permissive,
        autoresize: true,
        child: LiquidGlassHost(
          enabled: LiquidGlassScope.of(context),
          child: widget.child,
        ),
      ),
    );
  }
}
