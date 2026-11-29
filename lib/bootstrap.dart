import 'dart:async';
import 'dart:io';

import 'package:juanjuan/common/common.dart';
import 'package:juanjuan/data/italiano.dart';
import 'package:juanjuan/models/config.dart';
import 'package:juanjuan/providers/providers.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The settings read, the system's colours taken in, and the settings saved
/// whenever they change from then on.
Future<ProviderContainer> bootstrap() async {
  final config = await Preferences.load();
  final container = ProviderContainer();
  container.read(appSettingProvider.notifier).value = config.appSettingProps;
  container.read(themeSettingProvider.notifier).value = config.themeProps;

  final seeds = await _systemColors();
  container.read(dynamicColorProvider.notifier).value = (
    lightSeed: seeds?.light,
    darkSeed: seeds?.dark,
  );

  container.listen<Config>(configProvider, (previous, next) {
    if (previous != next) {
      unawaited(Preferences.save(next));
    }
  });

  // The language picked in settings before; Italian when none was.
  try {
    await Italiano.restoreLanguage();
  } catch (error) {
    debugPrint('Reading the language picked failed: $error');
  }

  if (Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  return container;
}

/// The wallpaper colours Android offers; none elsewhere, nor on an older
/// Android, where the app's own blue stands in.
Future<({Color light, Color dark})?> _systemColors() async {
  try {
    return await DynamicColorPlugin.getSystemSeeds();
  } catch (error) {
    debugPrint('No system palette: $error');
    return null;
  }
}
