import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:prism_ui/l10n.dart';

/// The app speaks Chinese only.
const appLocale = Locale('zh', 'CN');

const appLocalizationsDelegates = <LocalizationsDelegate<Object?>>[
  _UiLocalizationsDelegate(),
  GlobalWidgetsLocalizations.delegate,
];

/// The words the UI toolkit asks the app for.
class _ChineseUiLocalizations implements UiLocalizations {
  const _ChineseUiLocalizations();

  @override
  String get back => '返回';

  @override
  String get cancel => '取消';

  @override
  String get clearSearch => '清除搜索';

  @override
  String get close => '关闭';

  @override
  String get copy => '复制';

  @override
  String get cut => '剪切';

  @override
  String get dialog => '对话框';

  @override
  String get more => '更多';

  @override
  String get paste => '粘贴';

  @override
  String get select => '选中';

  @override
  String get search => '搜索';

  @override
  String get selectAll => '全选';

  @override
  String get submit => '提交';
}

class _UiLocalizationsDelegate extends LocalizationsDelegate<UiLocalizations> {
  const _UiLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<UiLocalizations> load(Locale locale) =>
      SynchronousFuture(const _ChineseUiLocalizations());

  @override
  bool shouldReload(_UiLocalizationsDelegate old) => false;
}
