part of 'index.dart';

/// Material 标签的扩展，使用 [Tokens.tag] 覆盖。
class const AndroidTagThemeData({
  super.style,
  super.closeStyle,

  /// 标签语义色，info 沿用所在表面的前景色。
  final ThemeType? type,

  /// M2 默认浅底，M3 默认描边；选中态保留各自的填充规则。
  final ComponentVariant? variant,

  /// 删除按钮的读屏名称，默认使用本地化的操作名和文字标签。
  final String? closeSemanticLabel,
}) extends TagThemeData {
  @override
  AndroidTagThemeData merge(TagThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is AndroidTagThemeData ? other : null;
    return .new(
      style: base.style,
      closeStyle: base.closeStyle,
      type: local?.type ?? type,
      variant: local?.variant ?? variant,
      closeSemanticLabel: local?.closeSemanticLabel ?? closeSemanticLabel,
    );
  }
}
