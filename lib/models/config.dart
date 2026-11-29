import 'package:juanjuan/common/constant.dart';
import 'package:juanjuan/enum/enum.dart';
import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:prism_ui/color.dart' show ColorStyle;
import 'package:prism_ui/theme_data.dart' show ThemeMode;

@immutable
class ThemeProps {
  const ThemeProps({
    this.primaryColor,
    this.primaryColors = defaultPrimaryColors,
    this.themeMode = ThemeMode.system,
    this.colorStyle = ColorStyle.tinted,
    this.liquidGlass = LiquidGlassMode.none,
  });

  final int? primaryColor;
  final List<int> primaryColors;
  final ThemeMode themeMode;
  final ColorStyle colorStyle;
  final LiquidGlassMode liquidGlass;

  factory ThemeProps.fromJson(Map<String, Object?> json) {
    return ThemeProps(
      primaryColor: (json['primaryColor'] as num?)?.toInt(),
      primaryColors: switch (json['primaryColors']) {
        final List list when list.isNotEmpty =>
          list.whereType<num>().map((value) => value.toInt()).toList(),
        _ => defaultPrimaryColors,
      },
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      colorStyle: ColorStyle.values.firstWhere(
        (style) => style.name == json['colorStyle'],
        orElse: () => ColorStyle.tinted,
      ),
      liquidGlass: LiquidGlassMode.values.firstWhere(
        (mode) => mode.name == json['liquidGlass'],
        orElse: () => LiquidGlassMode.none,
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'primaryColor': primaryColor,
    'primaryColors': primaryColors,
    'themeMode': themeMode.name,
    'colorStyle': colorStyle.name,
    'liquidGlass': liquidGlass.name,
  };

  ThemeProps copyWith({
    Object? primaryColor = _unset,
    List<int>? primaryColors,
    ThemeMode? themeMode,
    ColorStyle? colorStyle,
    LiquidGlassMode? liquidGlass,
  }) {
    return ThemeProps(
      primaryColor: identical(primaryColor, _unset)
          ? this.primaryColor
          : primaryColor as int?,
      primaryColors: primaryColors ?? this.primaryColors,
      themeMode: themeMode ?? this.themeMode,
      colorStyle: colorStyle ?? this.colorStyle,
      liquidGlass: liquidGlass ?? this.liquidGlass,
    );
  }

  /// These settings under the defaults of 2026-11-20: the 氛围 style and no
  /// glass.
  ThemeProps withRevisedDefaults() => copyWith(
    colorStyle: ColorStyle.tinted,
    liquidGlass: LiquidGlassMode.none,
  );

  /// These settings with the current first blue wherever a former one was.
  ThemeProps withCurrentBlue() {
    bool former(int? color) => formerPrimaryColors.contains(color);
    return copyWith(
      primaryColors: {
        for (final color in primaryColors)
          former(color) ? defaultPrimaryColor : color,
      }.toList(),
      primaryColor: former(primaryColor) ? defaultPrimaryColor : primaryColor,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ThemeProps &&
        other.primaryColor == primaryColor &&
        listEquals(other.primaryColors, primaryColors) &&
        other.themeMode == themeMode &&
        other.colorStyle == colorStyle &&
        other.liquidGlass == liquidGlass;
  }

  @override
  int get hashCode => Object.hash(
    primaryColor,
    Object.hashAll(primaryColors),
    themeMode,
    colorStyle,
    liquidGlass,
  );
}

const _unset = Object();

@immutable
class AppSettingProps {
  const AppSettingProps({
    this.tabAnimation = TabAnimation.fade,
    this.floatingNavigationBar = true,
  });

  final TabAnimation tabAnimation;
  final bool floatingNavigationBar;

  factory AppSettingProps.fromJson(Map<String, Object?> json) {
    return AppSettingProps(
      tabAnimation: TabAnimation.values.firstWhere(
        (animation) => animation.name == json['tabAnimation'],
        orElse: () => TabAnimation.fade,
      ),
      floatingNavigationBar: json['floatingNavigationBar'] != false,
    );
  }

  Map<String, Object?> toJson() => {
    'tabAnimation': tabAnimation.name,
    'floatingNavigationBar': floatingNavigationBar,
  };

  AppSettingProps copyWith({
    TabAnimation? tabAnimation,
    bool? floatingNavigationBar,
  }) {
    return AppSettingProps(
      tabAnimation: tabAnimation ?? this.tabAnimation,
      floatingNavigationBar:
          floatingNavigationBar ?? this.floatingNavigationBar,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppSettingProps &&
        other.tabAnimation == tabAnimation &&
        other.floatingNavigationBar == floatingNavigationBar;
  }

  @override
  int get hashCode => Object.hash(tabAnimation, floatingNavigationBar);
}

const defaultAppSettingProps = AppSettingProps();
const defaultThemeProps = ThemeProps(primaryColor: defaultPrimaryColor);

@immutable
class Config {
  const Config({
    this.appSettingProps = defaultAppSettingProps,
    this.themeProps = defaultThemeProps,
  });

  final AppSettingProps appSettingProps;
  final ThemeProps themeProps;

  /// Which defaults the settings were last written under. Settings written
  /// under older ones take on, once, as they are read, what each revision
  /// since brought: at 2 the floating bar and [ThemeProps.withRevisedDefaults],
  /// at 3 [ThemeProps.withCurrentBlue] alone, and at 4 the 氛围 style once
  /// more, asked for again; a style or bar chosen after each stays as chosen.
  static const _defaults = 4;

  factory Config.fromJson(Map<String, Object?> json) {
    Map<String, Object?> mapOf(Object? value) {
      if (value is Map) {
        return value.map((key, item) => MapEntry(key.toString(), item));
      }
      return const {};
    }

    var appSettingProps = AppSettingProps.fromJson(
      mapOf(json['appSettingProps']),
    );
    var themeProps = ThemeProps.fromJson(mapOf(json['themeProps']));
    final defaults = (json['defaults'] as num?)?.toInt() ?? 0;
    if (defaults < 2) {
      appSettingProps = appSettingProps.copyWith(floatingNavigationBar: true);
      themeProps = themeProps.withRevisedDefaults();
    }
    if (defaults < 3) {
      themeProps = themeProps.withCurrentBlue();
    }
    if (defaults < 4) {
      themeProps = themeProps.copyWith(colorStyle: ColorStyle.tinted);
    }
    return Config(appSettingProps: appSettingProps, themeProps: themeProps);
  }

  Map<String, Object?> toJson() => {
    'defaults': _defaults,
    'appSettingProps': appSettingProps.toJson(),
    'themeProps': themeProps.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is Config &&
      other.appSettingProps == appSettingProps &&
      other.themeProps == themeProps;

  @override
  int get hashCode => Object.hash(appSettingProps, themeProps);
}
