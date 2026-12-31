part of 'index.dart';

extension on _CupertinoButtonState {
  /// 文字按钮使用强调色，填充按钮保留底色。按压只做淡化。
  Style _ios18(StyleContext vars, ButtonThemeData? theme, {required bool reduceMotion}) => _surface(
    vars,
    theme,
    normalInk: vars.primary,
    normalWeight: .w400,
    fillDisabled: widget._filled,
  ).withTapFade(opacity: .4, duration: reduceMotion ? .zero : const .new(milliseconds: 180));
}
