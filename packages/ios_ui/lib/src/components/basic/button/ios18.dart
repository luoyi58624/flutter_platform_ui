part of 'index.dart';

extension on IosButtonState {
  /// 文字按钮使用强调色，填充按钮保留底色。按压只做淡化。
  Style _ios18(StyleContext vars, {required bool reduceMotion}) => _surface(
    vars,
    normalInk: vars.getColor(widget.type ?? ThemeType.primary),
    fillDisabled: _filled,
  ).withTapFade(opacity: .4, duration: reduceMotion ? .zero : const .new(milliseconds: 180));
}
