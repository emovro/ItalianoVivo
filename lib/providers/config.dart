import 'package:juanjuan/models/config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A provider's value, set from outside it: the one it was made with until
/// then.
class Settable<T> extends Notifier<T> {
  Settable(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  set value(T value) => state = value;

  /// The value as [change] leaves it; one equal to it as it was is not set.
  void update(T Function(T) change) {
    final next = change(state);
    if (next != state) {
      state = next;
    }
  }
}

final appSettingProvider =
    NotifierProvider<Settable<AppSettingProps>, AppSettingProps>(
      () => Settable(defaultAppSettingProps),
    );

final themeSettingProvider = NotifierProvider<Settable<ThemeProps>, ThemeProps>(
  () => Settable(defaultThemeProps),
);

/// The settings as one object, so persistence can watch a single value.
final configProvider = Provider<Config>((ref) {
  return Config(
    appSettingProps: ref.watch(appSettingProvider),
    themeProps: ref.watch(themeSettingProvider),
  );
});
