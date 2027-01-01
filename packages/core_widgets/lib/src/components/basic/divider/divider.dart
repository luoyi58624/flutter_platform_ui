import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show Components, Tokens;

/// 默认是一条水平细线。传入 [child] 时内容居中，两侧线段等长。
class const Divider({
  super.key,

  /// 有内容或留白时指定外框样式；否则直接指定线条样式。
  final Style? style,
  final bool vertical = false,
  final Object? child,

  /// 水平时预留高度，竖向时预留正方形区域，缺省按内容自然布局。
  final double? size,

  /// 线条粗细和颜色，缺省使用当前平台的设置。
  final double? thickness,
  final Color? color,

  /// 线段两端的缩进，以及内容与两侧线段的间距。
  final double? indent,
  final double? gap,
}) extends StatefulWidget {
  this
    : assert(size == null || size >= 0),
      assert(thickness == null || thickness >= 0),
      assert(indent == null || indent >= 0),
      assert(gap == null || gap >= 0);

  @override
  // ignore: no_logic_in_create_state
  DividerState createState() => Components.instance.createDividerState();
}

/// 线色只应用于线段，不污染内容、缩进和外框。
class DividerState extends State<Divider> {
  /// 平台只提供默认尺寸和线色，显式配置和主题优先。
  @protected
  double get thickness => widget.thickness ?? 1;
  @protected
  double get gap => widget.gap ?? 0;
  @protected
  Color get color => const .new(0x33000000);

  @override
  Widget build(BuildContext context) {
    final vertical = widget.vertical;
    final size = widget.size;
    final child = widget.child;
    final indent = widget.indent ?? 0;
    final plain = size == null && child == null && indent == 0;
    final local = plain ? widget.style : null;
    final line = local ?? StyleContext(context).getStyle(Tokens.divider);
    final segment = Div(
      style: (line ?? const Style()).copyWith(
        width: line?.width ?? (vertical ? thickness : '100%'),
        height: line?.height ?? (vertical ? '100%' : thickness),
        bgColor: local?.bgColor ?? widget.color ?? line?.bgColor ?? (line == null ? color : null),
      ),
    );
    if (plain) return segment;

    EdgeInsets insets(double n) => vertical ? .symmetric(vertical: n) : .symmetric(horizontal: n);
    final frame = widget.style ?? const Style();
    return Div(
      style: frame.copyWith(
        width: frame.width ?? (vertical ? size : '100%'),
        height: frame.height ?? (vertical ? size ?? '100%' : size),
        padding: frame.padding ?? insets(indent),
        alignment: frame.alignment ?? (size == null ? null : Alignment.center),
      ),
      child: child == null
          ? segment
          : Flex(
              direction: vertical ? .vertical : .horizontal,
              mainAxisSize: .min,
              children: [
                Flexible(child: segment),
                Div(
                  style: .new(padding: insets(gap)),
                  child: child,
                ),
                Flexible(child: segment),
              ],
            ),
    );
  }
}
