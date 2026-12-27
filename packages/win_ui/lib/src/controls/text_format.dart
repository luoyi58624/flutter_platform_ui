import 'package:core_widgets/flutter_widgets.dart';

/// 可分别切换的字符效果。颜色、字体和字号与这些效果相互独立。
enum WinTextEffect { bold, italic, underline, strikeThrough }

/// Windows 字体对话框和富文本编辑器共用的字符格式。字号按逻辑像素计。
/// 未指定的字体、字号和颜色跟随编辑器，切换主题时正文不会固定成浅色或深色。
@immutable
class const WinTextFormat({
  final String? family,
  final double? size,
  final Color? color,
  final bool bold = false,
  final bool italic = false,
  final bool underline = false,
  final bool strikeThrough = false,
}) {
  this : assert(size == null || size > 0 && size < double.infinity);

  /// 检查一个独立效果。
  bool has(WinTextEffect effect) => switch (effect) {
    .bold => bold,
    .italic => italic,
    .underline => underline,
    .strikeThrough => strikeThrough,
  };

  /// 指定一个效果的状态，保留所有其他格式。
  WinTextFormat withEffect(WinTextEffect effect, bool enabled) => .new(
    family: family,
    size: size,
    color: color,
    bold: effect == .bold ? enabled : bold,
    italic: effect == .italic ? enabled : italic,
    underline: effect == .underline ? enabled : underline,
    strikeThrough: effect == .strikeThrough ? enabled : strikeThrough,
  );

  /// 设置前景色。传 null 恢复跟随主题。
  WinTextFormat withColor(Color? value) => .new(
    family: family,
    size: size,
    color: value,
    bold: bold,
    italic: italic,
    underline: underline,
    strikeThrough: strikeThrough,
  );

  /// 替换字体与字号，其余不变。传 null 恢复继承。
  WinTextFormat withFont(String? family, double? size) => .new(
    family: family,
    size: size,
    color: color,
    bold: bold,
    italic: italic,
    underline: underline,
    strikeThrough: strikeThrough,
  );

  @override
  bool operator ==(Object other) =>
      identical(other, this) ||
      other is WinTextFormat &&
          family == other.family &&
          size == other.size &&
          color == other.color &&
          bold == other.bold &&
          italic == other.italic &&
          underline == other.underline &&
          strikeThrough == other.strikeThrough;

  @override
  int get hashCode => Object.hash(family, size, color, bold, italic, underline, strikeThrough);
}

/// 正文中的一个非空格式区间，采用 Flutter 选区相同的 UTF-16 左闭右开偏移。
@immutable
class const WinTextRun(final int start, final int end, final WinTextFormat format) {
  this : assert(start >= 0 && start < end);

  @override
  bool operator ==(Object other) =>
      other is WinTextRun && start == other.start && end == other.end && format == other.format;

  @override
  int get hashCode => Object.hash(start, end, format);
}
