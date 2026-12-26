import 'package:flutter/rendering.dart';

import '../../../flutter_widgets.dart';
import '../div/render/hit_bounds.dart';
import '../../styles/style/dimension.dart';
import '../selection/core/core.dart' show SelectionPaintOrderChildren;

part 'positioned.dart';
part 'render/parent_data.dart';
part 'render/stack.dart';
part 'render/layer_order.dart';

/// 将子组件叠放在同一盒子中，支持百分比定位、独立层级和溢出命中。
///
/// 普通子项和 [Positioned.relative] 一起决定自然尺寸，再按 [alignment] 对齐。
/// [Positioned] 声明任一边或宽高时，按已确定的盒子尺寸定位，不参与定尺。
/// [Positioned.zIndex] 只改变当前 Stack 的绘制与命中顺序，不必重排 children。
///
/// ```dart
/// Stack(
///   clipBehavior: Clip.none,
///   children: [
///     Positioned.relative(offset: Offset(0, 4), child: Div(child: '正文')),
///     Positioned(top: '100%', right: 0, zIndex: 1, child: Div(child: '提示')),
///   ],
/// )
/// ```
///
/// 也可接收 Flutter 原生的 `Positioned` 和 `PositionedDirectional`（层级为 0）。
/// 反过来，在原生 Stack 或 Overlay 中请使用 Flutter 自己的定位组件。
class Stack extends MultiChildRenderObjectWidget {
  /// 创建层叠布局。
  const Stack({
    super.key,
    this.alignment = AlignmentDirectional.topStart,
    this.textDirection,
    this.fit = StackFit.loose,
    this.clipBehavior = Clip.hardEdge,
    super.children,
  });

  /// 非定位子项的对齐方式。定位子项在某个轴上未指定任何边时，也按此方式对齐。
  final AlignmentGeometry alignment;

  /// 文本方向；null 时取最近 `Directionality`。
  final TextDirection? textDirection;

  /// 非定位子的约束口径（loose / expand / passthrough），同官方 `StackFit`。
  final StackFit fit;

  /// 默认 [Clip.hardEdge]：直接子项越出布局边界时，裁剪绘制和命中范围。
  /// 要让越界的角标、提示等内容仍可见、可点击，请显式传入 [Clip.none]。
  final Clip clipBehavior;

  @override
  RenderBox createRenderObject(BuildContext context) {
    return _RenderStack(
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderStack)
      ..alignment = alignment
      ..textDirection = textDirection ?? Directionality.maybeOf(context)
      ..fit = fit
      ..clipBehavior = clipBehavior;
  }
}
