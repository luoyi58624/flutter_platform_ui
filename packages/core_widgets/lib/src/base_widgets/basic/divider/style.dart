part of 'divider.dart';

const _defaultLine = Style(width: '100%', height: 1, bgColor: .new(0x33000000));

extension _DividerStyle on Divider {
  /// 线条的几何尺寸来自方向和粗细，显式样式不补默认底色。公共线色只从祖先读取。
  Style _lineStyle(Style? local, BuildContext? context) {
    final line = local ?? (context == null ? null : StyleContext(context).getStyle(Tokens.divider));
    if (line == null && !vertical && thickness == 1 && color == null) return _defaultLine;
    final width = vertical ? thickness : '100%';
    final height = vertical ? '100%' : thickness;
    if (line == null) return .new(width: width, height: height, bgColor: color ?? _defaultLine.bgColor);
    return line.copyWith(
      width: line.width ?? width,
      height: line.height ?? height,
      bgColor: local?.bgColor ?? color ?? line.bgColor,
    );
  }
}
