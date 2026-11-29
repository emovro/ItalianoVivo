import 'dart:convert';

import 'package:juanjuan/models/config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The theme settings, kept where and under the key the app has always used,
/// so an update keeps them. The study data lives apart, in lib/data.
abstract final class Preferences {
  static const _key = 'config';

  static Future<SharedPreferences?> _open() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<Config> load() async {
    try {
      final raw = (await _open())?.getString(_key);
      final decoded = raw == null ? null : jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Config.fromJson(decoded);
      }
    } catch (_) {
      // A corrupt entry falls back to the defaults rather than blocking boot.
    }
    return const Config();
  }

  static Future<void> save(Config config) async {
    await (await _open())?.setString(_key, json.encode(config.toJson()));
  }

  static Future<void> clear() async {
    await (await _open())?.remove(_key);
  }
}
