import 'package:core_widgets/base_widgets.dart' show Badge, Divider, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';

/// 通知数量或状态点。既能放在行尾，也能叠在图标上，隐藏时保留宿主的状态。
class CupertinoBadge extends StatelessWidget {
  /// 展示数字或短文本。超过 [max] 的数字带加号，零默认隐藏。
  const CupertinoBadge({
    super.key,
    required this.value,
    this.child,
    this.max = 99,
    this.showZero = false,
    this.hidden = false,
    this.color,
    this.offset,
    this.semanticLabel,
  }) : _dot = false,
       assert(max >= 0);

  /// 不带文本的状态点。建议为其提供 [semanticLabel]。
  const CupertinoBadge.dot({super.key, this.child, this.hidden = false, this.color, this.offset, this.semanticLabel})
    : _dot = true,
      value = null,
      max = 0,
      showZero = false;

  final bool _dot;

  /// 整数或短文本。为空时隐藏计数。
  final Object? value;

  /// 被标注的图标；不传时徽章独立占位。
  final Widget? child;

  /// 数字上限，不改变原始值。
  final int max;

  /// 显示零值，或主动隐藏徽章。
  final bool showZero, hidden;

  /// 背景色，默认使用明暗模式对应的系统红色。
  final Color? color;

  /// 相对图标右上角的偏移量。
  final Offset? offset;

  /// 原始计数的补充读屏描述，例如“有 120 封未读邮件”。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final visible = !hidden && (_dot || value != null && (showZero || value != 0));
    return Div(
      semantics: visible && semanticLabel != null ? .new(label: semanticLabel) : null,
      child: Badge(
        value: value,
        max: max,
        hidden: !visible,
        isDot: _dot,
        bgColor: color ?? CupertinoColors.systemRed.resolveFrom(context),
        offset: offset,
        child: child,
      ),
    );
  }
}

/// 分隔内容的细线。水平线的 [indent] 随阅读方向翻转，竖线按上下缩进。
class CupertinoDivider extends StatelessWidget {
  /// 线段默认占满主轴；竖向使用时需由父级限定高度。
  const CupertinoDivider({
    super.key,
    this.vertical = false,
    this.indent = 0,
    this.endIndent = 0,
    this.thickness = .5,
    this.color,
  }) : assert(indent >= 0 && endIndent >= 0 && thickness >= 0);

  /// 是否垂直绘制。
  final bool vertical;

  /// 起点、终点留白和线宽（逻辑像素）。
  final double indent, endIndent, thickness;

  /// 自定义颜色，默认根据背景和高对比度调整。
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: vertical
        ? EdgeInsets.only(top: indent, bottom: endIndent)
        : EdgeInsetsDirectional.only(start: indent, end: endIndent),
    child: Divider(
      vertical: vertical,
      thickness: thickness,
      color: color ?? Div.of(context).textColor.withValues(alpha: MediaQuery.highContrastOf(context) ? .5 : .18),
    ),
  );
}
