part of 'index.dart';

extension on IosInputState {
  /// 普通输入框使用发丝线，搜索框用浅底区分输入区域。
  _FieldSkin _ios18(StyleContext vars, {required bool search}) => (
    minHeight: 36,
    inset: 10,
    radius: search ? 10 : 7,
    fill: search ? vars.cardColor : .new(vars.isDark ? 0xff2c2c2e : 0xffffffff),
    edge: search ? null : .all(borderColor: vars.textColor.withValues(alpha: .19), borderWidth: .5),
    filter: null,
    shadow: null,
  );
}
