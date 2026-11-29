import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/enum/enum.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'config.dart';

/// The size the app lays out in, updated by [ThemeManager] on every frame
/// whose constraints changed.
final viewSizeProvider = NotifierProvider<Settable<Size>, Size>(
  () => Settable(Size.zero),
);

/// Whether the app is as narrow as a phone held upright.
final isMobileViewProvider = Provider<bool>(
  (ref) => ref.watch(viewSizeProvider).width <= maxMobileWidth,
);

/// The platform's brightness, kept current by [ThemeManager].
final systemBrightnessProvider =
    NotifierProvider<Settable<Brightness>, Brightness>(
      () => Settable(
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
      ),
    );

/// The tab the home page shows, and the one a back press returns to.
final currentPageLabelProvider =
    NotifierProvider<Settable<PageLabel>, PageLabel>(
      () => Settable(PageLabel.learn),
    );

typedef DynamicColorSeeds = ({Color? lightSeed, Color? darkSeed});

extension DynamicColorSeedsExt on DynamicColorSeeds {
  /// The wallpaper's color for [brightness], or else the app's own blue.
  Color seedOf(Brightness brightness) =>
      switch (brightness) {
        Brightness.light => lightSeed,
        Brightness.dark => darkSeed,
      } ??
      const Color(defaultPrimaryColor);
}

/// The wallpaper's colors, as bootstrap reads them.
final dynamicColorProvider =
    NotifierProvider<Settable<DynamicColorSeeds>, DynamicColorSeeds>(
      () => Settable((lightSeed: null, darkSeed: null)),
    );

/// The colors for [brightness], seeded by its color, or else the theme's, or
/// else the system's.
final _colorSchemeProvider = Provider.family<ColorScheme, (Brightness, Color?)>(
  (ref, args) {
    final (brightness, color) = args;
    final theme = ref.watch(
      themeSettingProvider.select(
        (state) =>
            (primaryColor: state.primaryColor, colorStyle: state.colorStyle),
      ),
    );
    final primary = theme.primaryColor;
    final seedColor =
        color ??
        (primary == null
            ? ref.watch(dynamicColorProvider).seedOf(brightness)
            : Color(primary));
    return _cachedColorScheme(seedColor, brightness, theme.colorStyle);
  },
);

Provider<ColorScheme> genColorSchemeProvider(
  Brightness brightness, {
  Color? color,
}) => _colorSchemeProvider((brightness, color));

const _maxCachedColorSchemes = 64;

final _colorSchemes = <(Color, Brightness, ColorStyle), ColorScheme>{};

ColorScheme _cachedColorScheme(
  Color seedColor,
  Brightness brightness,
  ColorStyle style,
) {
  final key = (seedColor, brightness, style);
  final colorScheme =
      _colorSchemes.remove(key) ??
      seededColorScheme(
        seedColor: seedColor,
        brightness: brightness,
        style: style,
      );
  _colorSchemes[key] = colorScheme;
  if (_colorSchemes.length > _maxCachedColorSchemes) {
    _colorSchemes.remove(_colorSchemes.keys.first);
  }
  return colorScheme;
}

final currentBrightnessProvider = Provider<Brightness>((ref) {
  final themeMode = ref.watch(
    themeSettingProvider.select((state) => state.themeMode),
  );
  final systemBrightness = ref.watch(systemBrightnessProvider);
  return switch (themeMode) {
    ThemeMode.system => systemBrightness,
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
  };
});
