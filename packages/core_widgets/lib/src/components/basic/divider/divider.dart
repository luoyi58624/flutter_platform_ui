import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../app/index.dart' show Components, Tokens;

/// 默认是一条水平细线。传入 [child] 时内容居中，两侧线段等长。
class const Divider({
  super.key,

  /// 有内容时指定外框样式，否则直接指定线条样式。外部留白用 Padding。
  final Style? style,
  final bool vertical = false,
  final Object? child,

  /// 线条粗细和颜色，缺省使用当前平台的设置。
  final double? thickness,
  final Color? color,

  /// 内容与两侧线段的间距。
  final double? gap,
}) extends StatefulWidget {
  this : assert(thickness == null || thickness >= 0), assert(gap == null || gap >= 0);

  @override
  // ignore: no_logic_in_create_state
  DividerState createState() => Components.instance.createDividerState();
}

/// 线色只应用于线段，不污染内容、缩进和外框。
class DividerState extends State<Divider> {
  /// 平台只提供默认尺寸和线色，显式配置和主题优先。
  @protected
  double get thickness => 1;
  @protected
  double get gap => 0;
  @protected
  Color get color => const .new(0x33000000);

  @override
  Widget build(BuildContext context) {
    final Divider(:vertical, :child) = widget;
    final stroke = widget.thickness ?? thickness;
    final local = child == null ? widget.style : null;
    final line = local ?? StyleContext(context).getStyle(Tokens.divider);
    final segment = Div(
      style: (line ?? const Style()).copyWith(
        width: line?.width ?? (vertical ? stroke : '100%'),
        height: line?.height ?? (vertical ? '100%' : stroke),
        bgColor: local?.bgColor ?? widget.color ?? line?.bgColor ?? (line == null ? color : null),
      ),
    );
    if (child == null) return segment;

    final frame = widget.style ?? const Style();
    final side = Flexible(child: segment);
    return Div(
      style: frame.copyWith(
        width: frame.width ?? (vertical ? null : '100%'),
        height: frame.height ?? (vertical ? '100%' : null),
      ),
      child: Flex(
        direction: vertical ? .vertical : .horizontal,
        mainAxisSize: .min,
        spacing: widget.gap ?? gap,
        children: [
          side,
          Div(child: child),
          side,
        ],
      ),
    );
  }
}
