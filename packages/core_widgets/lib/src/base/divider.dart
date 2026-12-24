import '../../components/token.dart' show TokenExt;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, Style;
import '../div/style/context.dart' show StyleContextAccess;

/// 水平或竖直分割线，可在中间插入内容。
class Divider extends StatelessWidget {
  /// 创建带留白的分割线，插入 [child] 时两侧线段等长。
  const Divider({
    super.key,
    this.vertical = false,
    this.child,
    this.size = 24,
    this.thickness = 1,
    this.indent = 0,
    this.gap = 8,
    this.color,
  }) : _lineStyle = null,
       assert(size >= 0 && thickness >= 0 && indent >= 0 && gap >= 0);

  /// 不加外框，直接按 [style] 绘制一条线，高度默认为 1。
  /// 适用于菜单行或工具条等已控制间距的布局。
  const Divider.line({super.key, Style? style})
    : _lineStyle = style ?? const Style(height: 1),
      vertical = false,
      child = null,
      size = 0,
      thickness = 1,
      indent = 0,
      gap = 0,
      color = null;

  final Style? _lineStyle;

  /// 竖向时使用 [size] 作为分割线的可用高度。
  final bool vertical;

  /// 插入线段中间的文字、图标或自定义内容。
  final Object? child;

  /// 水平时为外框高度，竖向时为外框边长。
  final double size;

  /// 线条粗细、两端缩进和内容两侧间距。
  final double thickness, indent, gap;

  /// 未指定时跟随当前作用域的 `Tokens.dividerColor`。
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = _lineStyle;
    final ink = style?.bgColor ?? color ?? StyleContextAccess.read(context).dividerColor;
    if (style != null) {
      if (style.height != null && style.bgColor != null) return Div(style: style);
      return Div(
        style: style.copyWith(height: style.height ?? 1, bgColor: ink),
      );
    }

    final line = Div(
      style: Style(width: vertical ? thickness : null, height: vertical ? null : thickness, bgColor: ink),
    );
    final spacer = SizedBox(width: vertical ? null : gap, height: vertical ? gap : null);
    return Div(
      style: Style(
        width: vertical ? size : '100%',
        height: size,
        padding: vertical ? EdgeInsets.symmetric(vertical: indent) : EdgeInsets.symmetric(horizontal: indent),
        alignment: .center,
      ),
      child: Flex(
        direction: vertical ? Axis.vertical : Axis.horizontal,
        children: [
          Expanded(child: line),
          if (child != null) ...[spacer, Div(child: child), spacer, Expanded(child: line)],
        ],
      ),
    );
  }
}
