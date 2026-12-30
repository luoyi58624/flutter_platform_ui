import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

/// 默认是一条水平细线。传入 [child] 时，内容居中，两侧线段等长。
class Divider extends Div {
  /// [style] 设置外框；没有留白和内容时，分割线自身就是外框。
  const Divider({
    super.key,
    super.style,
    this.vertical = false,
    super.child,
    this.size,
    this.thickness = 1,
    this.indent,
    this.gap,
    this.color,
  }) : assert(size == null || size >= 0),
       assert(thickness >= 0),
       assert(indent == null || indent >= 0),
       assert(gap == null || gap >= 0);

  /// 可选的外框尺寸。水平时指定高度，竖向时指定正方形边长。
  /// 不指定时沿线条方向填满可用空间，另一轴按线条和内容的自然尺寸布局。
  final double? size;

  /// 两端各自的缩进，null 表示不缩进。
  final double? indent;

  /// 内容与两侧线段的间距，null 表示紧贴内容。
  final double? gap;

  /// 线条粗细，默认为 1 个逻辑像素。
  final double thickness;

  /// 线条颜色。未指定线条样式和颜色时使用半透明黑色。
  final Color? color;

  /// 是否竖向排列线条和内容。
  final bool vertical;

  static const _defaultLine = Style(width: '100%', height: 1, bgColor: .new(0x33000000));

  bool get _plain => size == null && child == null && (indent ?? 0) == 0;

  /// 线条的几何尺寸来自方向和粗细，显式样式不补默认底色。公共线色只从祖先读取。
  Style _line([BuildContext? context]) {
    final local = _plain ? super.style : null;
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

  EdgeInsets _insets(double value) =>
      vertical ? EdgeInsets.symmetric(vertical: value) : EdgeInsets.symmetric(horizontal: value);

  @override
  DivElement createElement() => _DividerElement(this);

  /// 普通线直接绘制背景，不创建子节点。只有需要留白或内容时才使用外框。
  @override
  Style get style {
    if (_plain) return _line();
    final frame = super.style ?? const Style();
    return frame.copyWith(
      width: frame.width ?? (vertical ? size : '100%'),
      height: frame.height ?? (vertical ? size ?? '100%' : size),
      padding: frame.padding ?? _insets(indent ?? 0),
      alignment: frame.alignment ?? (size == null ? null : Alignment.center),
    );
  }

  /// 只在有内容时拆成两段；两端等分扣除内容和间距后的剩余空间。
  @override
  Widget? resolveContent(Object? child) => _plain ? null : _content(child, _line());

  Widget _content(Object? child, Style lineStyle) {
    final line = Div(style: lineStyle);
    if (child == null) return line;
    final segment = Flexible(child: line);
    return Flex(
      direction: vertical ? .vertical : .horizontal,
      mainAxisSize: .min,
      children: [
        segment,
        Div(
          style: Style(padding: _insets(gap ?? 0)),
          child: child,
        ),
        segment,
      ],
    );
  }
}

/// 主题只作用于线条，不给带文字、缩进或留白的外框上色。
class _DividerElement(super.widget) extends DivElement {
  @override
  Divider get widget => super.widget as Divider;

  Style get _line => widget._line(this);

  @override
  Style get widgetStyle => widget._plain ? _line : widget.style;

  @override
  Object? resolveContent(Object? child) => widget._plain ? null : widget._content(child, _line);
}
