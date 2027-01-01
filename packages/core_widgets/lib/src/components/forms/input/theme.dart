part of 'input.dart';

/// [Tokens.input]：文本、数字及选择字段共用同一份主题。显式样式优先。
@immutable
class const InputThemeData({
  /// 输入区域的基础样式。
  final Style? style,

  /// 占位样式。
  final Style? placeholderStyle,

  /// 光标样式。
  final CaretStyle? caretStyle,
}) implements ElMergeModel<InputThemeData> {
  @override
  InputThemeData merge(InputThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          placeholderStyle: placeholderStyle?.merge(other.placeholderStyle) ?? other.placeholderStyle,
          caretStyle: caretStyle?.merge(other.caretStyle) ?? other.caretStyle,
        );
}
