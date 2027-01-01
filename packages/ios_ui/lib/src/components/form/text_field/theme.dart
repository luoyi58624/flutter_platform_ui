part of 'index.dart';

/// iOS 输入框的附件与清除操作。
class const IosInputThemeData({
  super.style,
  super.placeholderStyle,
  super.caretStyle,

  /// 正文起始侧的图标或内容。
  final Object? prefix,

  /// 正文末尾的内容，在清除按钮之前显示。
  final Object? suffix,

  /// 获得焦点且有内容时允许清除。
  final bool? clearable,

  /// 清除按钮的读屏名称。
  final String? clearButtonLabel,
}) extends InputThemeData {
  @override
  IosInputThemeData merge(InputThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is IosInputThemeData ? other : null;
    return .new(
      style: base.style,
      placeholderStyle: base.placeholderStyle,
      caretStyle: base.caretStyle,
      prefix: local?.prefix ?? prefix,
      suffix: local?.suffix ?? suffix,
      clearable: local?.clearable ?? clearable,
      clearButtonLabel: local?.clearButtonLabel ?? clearButtonLabel,
    );
  }
}
