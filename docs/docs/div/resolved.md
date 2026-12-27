<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 样式解析结果

```dart
import 'package:core_widgets/style.dart';
```

读取 `RenderDiv.committedResolvedStyle` 得到当前提交的快照。声明用 [Style](./style)，不要把快照当作可变配置。`$absent` 表示省略参数。

## ResolvedStyle {#resolvedstyle}

当前节点的级联结果。可继承的 `textStyle` 与段落对齐独立于本地排版和装饰。

::: details 展开 ResolvedStyle 的完整长签名与默认参数
```dart
const ResolvedStyle({
  TextStyle textStyle = initialTextStyle,
  TextAlign? textAlign,
  bool? softWrap,
  TextOverflow? textOverflow,
  int? maxLines,
  TextDecoration? textDecorationLine,
  Color? textBackgroundColor,
  InheritedBox inheritedBox = InheritedBox.initial,
  ResolvedBox box = ResolvedBox.initial,
  InheritedVars inheritedVars = InheritedVars.empty,
})

ResolvedStyle copyWith({
  Object? textStyle = $absent,
  Object? textAlign = $absent,
  Object? softWrap = $absent,
  Object? textOverflow = $absent,
  Object? maxLines = $absent,
  Object? textDecorationLine = $absent,
  Object? textBackgroundColor = $absent,
  Object? inheritedBox = $absent,
  Object? box = $absent,
  Object? inheritedVars = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ResolvedStyle(…)` | 创建 `ResolvedStyle`。 |
| `static const TextStyle initialTextStyle` | 根节点的默认文字外观。 |
| `static const ResolvedStyle initial` | 根节点的默认样式。 |
| `final TextStyle textStyle` | 子节点未覆盖文字属性时，直接共享父级的 Flutter 样式。 |
| `final TextAlign? textAlign` | 继承自父级的段落对齐方式，未声明时按文字方向从行首排起。 |
| `final bool? softWrap` | 仅当前节点是否允许自动换行。 |
| `final TextOverflow? textOverflow` | 当前段落的溢出处理方式。 |
| `final int? maxLines` | 当前段落的最大行数，null 表示不限行数。 |
| `final TextDecoration? textDecorationLine` | 仅当前节点的装饰线。线条颜色、样式和粗细仍由 `textStyle` 继承。 |
| `final Color? textBackgroundColor` | 当前文字的背景色，不向子节点传递。 |
| `final InheritedBox inheritedBox` | 光标、方向与图标等继承字段。 |
| `final ResolvedBox box` | 当前节点的盒模型与装饰字段。 |
| `final InheritedVars inheritedVars` | 后代共享的有效变量表。 |
| `Color? get currentColor` | 当前节点可供通用绘制与构建使用的颜色。 |
| `TextStyle effectiveTextStyle([TextOptions? options])` | 仅在本地覆盖文字装饰或基线时派生样式，绘制和构建阶段共用此规则。 |
| `bool inheritedValuesDiffer(ResolvedStyle other)` | 仅可继承字段变化时才通知后代。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |

## InheritedBox {#inheritedbox}

非文本继承字段组（5 个字段）：direction / cursor / pointerEvents / iconSize / iconColor。

::: details 展开 InheritedBox 的完整长签名与默认参数
```dart
const InheritedBox({
  TextDirection? direction,
  MouseCursor? cursor,
  PointerEvents? pointerEvents,
  double? iconSize,
  Color? iconColor,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `InheritedBox(…)` | 创建实例。 |
| `static const InheritedBox initial` | 全 null 初值（iconSize / iconColor 除外——图标 glyph 有独立默认， 不回落文本通道）。 |
| `final TextDirection? direction` | 文本方向（LTR / RTL）。CSS 继承。 |
| `final MouseCursor? cursor` | 鼠标光标。CSS 继承。 |
| `final PointerEvents? pointerEvents` | 指针命中行为（CSS `pointer-events` 子集）。CSS 继承；hitTest 期实时读取， 无 layout / paint damage（变化所在帧结束后 MouseTracker 重命中即生效）。 |
| `final double? iconSize` | 图标字号。CSS 继承。 |
| `final Color? iconColor` | 图标颜色。CSS 继承。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |

## ResolvedBox {#resolvedbox}

非继承字段组（27 个字段）：盒模型 + 装饰 + 约束几何 + transform + 视觉补全。

::: details 展开 ResolvedBox 的完整长签名与默认参数
```dart
const ResolvedBox({
  Dimension? width,
  Dimension? height,
  double? widthFactor,
  double? heightFactor,
  Color? bgColor,
  EdgeInsetsGeometry? padding,
  EdgeInsetsGeometry? margin,
  AlignmentGeometry? alignment,
  Border? border,
  BorderRadiusGeometry? borderRadius,
  CustomClipper<Path>? clipPath,
  List<BoxShadow>? boxShadow,
  Dimension? minWidth,
  Dimension? maxWidth,
  Dimension? minHeight,
  Dimension? maxHeight,
  double? opacity,
  Transform? transform,
  AlignmentGeometry? transformOrigin,
  Clip? clipBehavior,
  Gradient? gradient,
  DecorationImage? backgroundImage,
  Outline? outline,
  double? aspectRatio,
  Filter? filter,
  Filter? backdropFilter,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ResolvedBox(…)` | 创建实例。 |
| `static const ResolvedBox initial` | 全 null 初值。 |
| `final Dimension? width` | 内容宽度（像素）。 |
| `final Dimension? height` | 内容高度（像素）。 |
| `final double? widthFactor` | auto 宽度相对自然盒宽的系数； |
| `final double? heightFactor` | auto 高度相对自然盒高的系数； |
| `final Color? bgColor` | 节点背景色。Paint 顺序:最底。 |
| `final EdgeInsetsGeometry? padding` | 内边距。 |
| `final EdgeInsetsGeometry? margin` | 外边距。形态同 `padding`。 |
| `final AlignmentGeometry? alignment` | 单 child 在节点内容区内的对齐（Flutter `Container.alignment` 语义）。 |
| `final Border? border` | 边框。 |
| `final BorderRadiusGeometry? borderRadius` | 圆角。 |
| `final CustomClipper<Path>? clipPath` | 自定义裁剪形状。Paint-only，lerp = step（跟 Flutter `ClipPath` 一致）。 |
| `final List<BoxShadow>? boxShadow` | 盒阴影列表。Paint-only。 |
| `final Dimension? minWidth` | 最小宽度约束。 |
| `final Dimension? maxWidth` | 最大宽度约束。 |
| `final Dimension? minHeight` | 最小高度约束。 |
| `final Dimension? maxHeight` | 最大高度约束。 |
| `final double? opacity` | 透明度（0~1）。Paint-only。 |
| `final Transform? transform` | 视觉变换。Paint-only。 |
| `final AlignmentGeometry? transformOrigin` | 变换原点对齐（CSS `transform-origin`）。Paint-only。 |
| `final Clip? clipBehavior` | 裁剪行为。Paint-only。 |
| `final Gradient? gradient` | 渐变背景。Paint-only。Paint 顺序：在 backgroundImage 之上。 |
| `final DecorationImage? backgroundImage` | 背景图（含 fit/alignment/repeat）。Paint-only。Paint 顺序：在 bgColor 之上、gradient 之下。 |
| `final Outline? outline` | 描边（CSS outline 聚合：width / color / gradient / offset / position）。 Paint-only。**永远不占 layout**。 **lerp**：`Outline.lerp` 处理 null ↔ value 平滑过渡 —— width / color alpha / offset 都从 0 渐入 / 渐出（`Outline.zero` 替换 null 侧）。 |
| `final double? aspectRatio` | 宽高比（width÷height）。Layout。 |
| `final Filter? filter` | 自身滤镜（CSS `filter`）。Paint-only。 |
| `final Filter? backdropFilter` | backdrop filter（背景模糊，`Filter` 聚合）。Paint-only。 paint 阶段默认按节点视觉边界裁剪滤镜区域；该裁剪独立于 `clipBehavior`， 不会裁掉 shadow / border / outline。lerp 同 `filter`。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
