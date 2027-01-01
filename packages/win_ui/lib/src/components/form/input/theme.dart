part of 'index.dart';

/// Windows 文本框和数字框的本地配置，普通样式沿用输入主题。
class const WinInputThemeData({
  super.style,
  super.placeholderStyle,
  super.caretStyle,

  /// 输入框前方的内容。
  final Widget? prefix,

  /// 输入框尾部的操作或提示。
  final Widget? suffix,

  /// 允许清除非空内容。
  final bool? clearable,

  /// 仅在密码输入中允许按住眼睛或 Alt+F8 临时查看。默认关闭。
  final bool? allowReveal,

  /// 不覆盖文本，使用错误描边。
  final bool? error,

  /// 在数字框旁显示步进按钮，不改变方向键行为。
  final bool? showButtons,

  /// 增加按钮的读屏名称。
  final String? increaseLabel,

  /// 减少按钮的读屏名称。
  final String? decreaseLabel,
}) extends InputThemeData {
  @override
  WinInputThemeData merge(InputThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is WinInputThemeData ? other : null;
    return .new(
      style: base.style,
      placeholderStyle: base.placeholderStyle,
      caretStyle: base.caretStyle,
      prefix: local?.prefix ?? prefix,
      suffix: local?.suffix ?? suffix,
      clearable: local?.clearable ?? clearable,
      allowReveal: local?.allowReveal ?? allowReveal,
      error: local?.error ?? error,
      showButtons: local?.showButtons ?? showButtons,
      increaseLabel: local?.increaseLabel ?? increaseLabel,
      decreaseLabel: local?.decreaseLabel ?? decreaseLabel,
    );
  }
}
