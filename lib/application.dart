import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/enum/enum.dart';
import 'package:juanjuan/manager/theme_manager.dart';
import 'package:juanjuan/providers/providers.dart';
import 'package:juanjuan/ui/fonts.dart';
import 'package:juanjuan/ui/emoji.dart';
import 'package:juanjuan/pages/home.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

class Application extends ConsumerStatefulWidget {
  const Application({super.key});

  @override
  ConsumerState<Application> createState() => ApplicationState();
}

class ApplicationState extends ConsumerState<Application> {
  @override
  void initState() {
    super.initState();
    SystemNavigator.setFrameworkHandlesBack(true);
  }

  @override
  Widget build(context) {
    final themeProps = ref.watch(themeSettingProvider);
    return Consumer(
      builder: (_, ref, child) {
        return PrismApp(
          navigatorKey: rootNavigatorKey,
          onNavigationNotification: (_) => true,
          localizationsDelegates: appLocalizationsDelegates,
          builder: (context, child) {
            return ThemeManager(child: child!);
          },
          title: appName,
          locale: appLocale,
          supportedLocales: const [appLocale],
          themeMode: themeProps.themeMode,
          theme: watchAppTheme(ref, Brightness.light),
          darkTheme: watchAppTheme(ref, Brightness.dark),
          minTextScale: minTextScale,
          maxTextScale: maxTextScale,
          liquidGlass: switch (themeProps.liquidGlass) {
            LiquidGlassMode.none => null,
            LiquidGlassMode.ultra => LiquidGlassQuality.ultra,
          },
          emojiFont: (family: emojiFontFamily, pattern: emojiPattern),
          stackedBanners: !ref.watch(isMobileViewProvider),
          onGenerateRoute: (settings) => HomeRoute(
            settings: settings,
            builder: (_) => KeyboardInsetHold(child: child!),
          ),
        );
      },
      child: const HomePage(),
    );
  }
}
