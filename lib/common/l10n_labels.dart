import 'package:juanjuan/enum/enum.dart';
import 'package:prism_ui/color.dart';

extension ColorStyleLabel on ColorStyle {
  String get label => switch (this) {
    ColorStyle.vivid => '鲜明',
    ColorStyle.tinted => '氛围',
    ColorStyle.soft => '柔和',
    ColorStyle.monochrome => '单色',
  };
}

extension PageLabelText on PageLabel {
  String get label => switch (this) {
    PageLabel.learn => '学习',
    PageLabel.review => '复习',
    PageLabel.vocabulary => '词汇',
    PageLabel.italianoSettings => '设置',
  };
}
