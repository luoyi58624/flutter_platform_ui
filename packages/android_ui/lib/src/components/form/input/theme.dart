part of 'index.dart';

/// Material 输入框的装饰与操作。共享字段仍可只用 InputThemeData 覆盖。
class const AndroidInputThemeData({
  super.style,
  super.placeholderStyle,
  super.caretStyle,

  /// 使用填充底和下划线，关闭时使用描边。
  final bool? filled,

  /// 紧凑高度与按钮对齐。
  final bool? compact,

  /// 正文前面的文字、图标或组件。
  final Object? prefix,

  /// 正文末尾的附属内容。
  final Object? suffix,

  /// 前缀旁的图标，窄屏时优先保留图标。
  final IconData? prefixIcon,

  /// 后缀旁的图标。
  final IconData? suffixIcon,

  /// 编辑非空文本时允许清除。
  final bool? clearable,

  /// 为已遮蔽的密码提供显示与隐藏操作，不改变输入框自身的密码配置。
  final bool? showPassword,

  /// 设置最大长度时显示已确认的字数。
  final bool? showWordLimit,

  /// 无额外错误提示时也显示错误描边。
  final bool? error,

  /// 数字框两侧是否显示步进按钮，不影响键盘。
  final bool? controls,

  /// 数字框是否占满可用宽度。
  final bool? block,
}) extends InputThemeData {
  @override
  AndroidInputThemeData merge(InputThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is AndroidInputThemeData ? other : null;
    return .new(
      style: base.style,
      placeholderStyle: base.placeholderStyle,
      caretStyle: base.caretStyle,
      filled: local?.filled ?? filled,
      compact: local?.compact ?? compact,
      prefix: local?.prefix ?? prefix,
      suffix: local?.suffix ?? suffix,
      prefixIcon: local?.prefixIcon ?? prefixIcon,
      suffixIcon: local?.suffixIcon ?? suffixIcon,
      clearable: local?.clearable ?? clearable,
      showPassword: local?.showPassword ?? showPassword,
      showWordLimit: local?.showWordLimit ?? showWordLimit,
      error: local?.error ?? error,
      controls: local?.controls ?? controls,
      block: local?.block ?? block,
    );
  }
}
