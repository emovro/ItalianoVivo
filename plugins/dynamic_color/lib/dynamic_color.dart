import 'package:flutter/services.dart';

class DynamicColorPlugin {
  static const _channel = OptionalMethodChannel(
    'io.material.plugins/dynamic_color',
  );

  /// The wallpaper's primary tones 40 and 80, on an Android that has them.
  static Future<({Color light, Color dark})?> getSystemSeeds() async {
    final raw = await _channel.invokeMethod<List<dynamic>>('getSystemSeeds');
    if (raw == null || raw.length < 2) {
      return null;
    }
    return (light: Color(raw[0] as int), dark: Color(raw[1] as int));
  }
}
