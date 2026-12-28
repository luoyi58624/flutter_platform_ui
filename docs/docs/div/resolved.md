<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 样式解析与结果

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/style.dart';
```

[独立解析样式](./engines)：`StyleEngin` 把 [Style](./style) 解析为目标，`RenderDiv.committedResolvedStyle` 是当前帧，真实尺寸在布局后读取。完整快照比较包括本地配置；仅比较继承部分时用 `inheritedValuesDiffer`。`$absent` 表示省略参数。

## StyleEngin {#styleengin}

把 `Style`、父级继承值、环境和交互状态计算成一个 `ResolvedStyle`。 一次求值用 `resolve`，没有 Widget 树时用 `resolveWith`。需要连续推送状态时， 构造实例后读取 `value`，通过 `setStates` 或 `update` 更新，按需接上 `onChanged`。 只继承显式给出的父快照。不保存 context，不接管手势、动画或布局； 百分比仍为比例，auto 仍由布局决定。

::: details 展开 StyleEngin 的完整长签名与默认参数
```dart
StyleEngin(
  BuildContext context,
  Style? style, {
  ResolvedStyle? parent,
  bool selected = false,
  bool disabled = false,
  bool hovered = false,
  bool pressed = false,
  bool focused = false,
  bool focusWithin = false,
  bool focusVisible = false,
})

void setStates({
  bool? selected,
  bool? disabled,
  bool? hovered,
  bool? pressed,
  bool? focused,
  bool? focusWithin,
  bool? focusVisible,
})

void update(
  BuildContext context,
  Style? style, {
  ResolvedStyle? parent,
  bool? selected,
  bool? disabled,
  bool? hovered,
  bool? pressed,
  bool? focused,
  bool? focusWithin,
  bool? focusVisible,
})

static ResolvedStyle resolve(
  BuildContext context,
  Style? style, {
  ResolvedStyle? parent,
  bool selected = false,
  bool disabled = false,
  bool hovered = false,
  bool pressed = false,
  bool focused = false,
  bool focusWithin = false,
  bool focusVisible = false,
})

static ResolvedStyle resolveWith(
  Style? style, {
  required Brightness brightness,
  required double breakpointWidth,
  BreakpointData breakpoints = const .new(),
  ResolvedStyle? parent,
  bool selected = false,
  bool disabled = false,
  bool hovered = false,
  bool pressed = false,
  bool focused = false,
  bool focusWithin = false,
  bool focusVisible = false,
})

static ResolvedStyle evaluate({
  required Style? style,
  required ResolvedStyle? parent,
  required int state,
  Map<Object, Object>? previousVars,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `StyleEngin(…)` | 立即求出初值。与 `update` 一样，应在能读取环境依赖的阶段调用。 |
| `ValueChanged<ResolvedStyle>? onChanged` | 结果改变时，在 `value` 发布后同步调用。赋值不会回放初值，解绑时置空。 回调中多次写入会合并为下一轮更新，不会递归通知。 |
| `ResolvedStyle get value` | 当前目标。构造时即有值；重复读取不会触发计算。 |
| `bool get selected` | 受控选中状态，禁用不会取消选中。 |
| `bool get disabled` | 禁用时清空并拒收悬停和按压反馈。真实手势和焦点仍由调用方管理。 |
| `ResolvedStyle? get parent` | 显式传入的父快照。未指定时为根节点。 |
| `set selected(bool value)` | 只改变选中状态。需要同时改变多项时使用 `setStates`。 |
| `set disabled(bool value)` | 重新启用后等待新输入，不恢复禁用前的指针反馈。 |
| `set parent(ResolvedStyle? value)` | 推送父级当前帧，不重新读环境。置空则断开继承。 |
| `setStates(…)` | 仅替换给出的状态，一批至多求值一次。即使当前声明不使用某个状态， 它也会保留到换声明时。聚焦隐含 focusWithin，失焦同时清空 focusVisible。 |
| `update(…)` | 替换声明和父快照，并按新声明重读环境。省略 parent 表示根，省略的状态保留。 在构建或依赖变化时调用，即便 context 和声明的引用没有变化。普通交互用 `setStates`，不需要在事件回调里重新读取环境。 |
| `resolve(…)` | 在构建期间解析。仅声明了明暗或断点变体（包括嵌套分支）时才向 `context` 登记相应的环境依赖。引擎不会保存 `context`。 |
| `resolveWith(…)` | 完全由调用方给出环境，不依赖 Widget 树。`breakpointWidth` 是断点 作用域的逻辑宽度，不是百分比尺寸的参照。各档位可同时命中。 `disabled` 仅抑制悬停与按压样式，不替宿主取消输入或释放真实焦点。 `focused` 包含 `focusWithin`，只有自身聚焦时 `focusVisible` 才生效。 |
| `evaluate(…)` | **内部协作** · 唯一的级联入口。组合宿主已在构建阶段读好环境，等父值确定后直接走这里， 不再创建常驻实例。先继承，再写入基础层和命中的变体，最后稳定变量表。 |

## ResolvedStyle {#resolvedstyle}

当前节点的级联结果。可继承的 `textStyle` 与段落对齐独立于本地排版和装饰。

::: details 展开 ResolvedStyle 的完整长签名与默认参数
```dart
const ResolvedStyle({
  TextStyle textStyle = initialTextStyle,
  LocalStyleValues? local,
  TextAlign? textAlign,
  bool? softWrap,
  TextOverflow? textOverflow,
  int? maxLines,
  TextDecoration? textDecorationLine,
  Color? textBackgroundColor,
  InheritedBox inheritedBox = InheritedBox.initial,
  ResolvedBox box = ResolvedBox.initial,
  Map<Object, Object> vars = const {},
})

static LocalStyleValues? localValues({
  StyleOptions? options,
  TextOptions? textOptions,
  UserSelect? userSelect,
  Color? selectionColor,
  Color? selectionBackgroundColor,
})

ResolvedStyle copyWith({
  Object? textStyle = $absent,
  Object? local = $absent,
  Object? textAlign = $absent,
  Object? softWrap = $absent,
  Object? textOverflow = $absent,
  Object? maxLines = $absent,
  Object? textDecorationLine = $absent,
  Object? textBackgroundColor = $absent,
  Object? inheritedBox = $absent,
  Object? box = $absent,
  Object? vars = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ResolvedStyle(…)` | 创建 `ResolvedStyle`。 |
| `static const TextStyle initialTextStyle` | 根节点的默认文字外观。 |
| `static const ResolvedStyle initial` | 根节点的默认样式。 |
| `final TextStyle textStyle` | 子节点未覆盖文字属性时，直接共享父级的 Flutter 样式。 |
| `final LocalStyleValues? local` | 仅作用在当前节点的值。更新时由 copyWith 一起替换，传 null 清除。 |
| `final TextAlign? textAlign` | 继承自父级的段落对齐方式，未声明时按文字方向从行首排起。 |
| `final bool? softWrap` | 仅当前节点是否允许自动换行。 |
| `final TextOverflow? textOverflow` | 当前段落的溢出处理方式。 |
| `final int? maxLines` | 当前段落的最大行数，null 表示不限行数。 |
| `final TextDecoration? textDecorationLine` | 仅当前节点的装饰线。线条颜色、样式和粗细仍由 `textStyle` 继承。 |
| `final Color? textBackgroundColor` | 当前文字的背景色，不向子节点传递。 |
| `final InheritedBox inheritedBox` | 光标、方向与图标等继承字段。 |
| `final ResolvedBox box` | 当前节点的盒模型与装饰字段。 |
| `StyleOptions? get options` | 本节点绘制选项，不向子节点传递。 |
| `TextOptions? get textOptions` | 本段文字的高级排版选项。 |
| `UserSelect? get userSelect` | 本节点对文字选择的声明，未指定时由选择宿主沿实际边界查找。 |
| `Color? get selectionColor` | 本节点激活的选区文字色，与正文色和组件选中态无关。 |
| `Color? get selectionBackgroundColor` | 本节点激活的选区背景色。两种颜色独立回退，不在解析时展开祖先。 |
| `Map<Object, Object> get vars` | 父级、本层及命中变体合并后的只读变量表。按键读取不订阅变化。 手动构造时直接传入完整表，传入后请勿修改原表、键或值。 |
| `Color? get currentColor` | 当前节点可供通用绘制与构建使用的颜色。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `localValues(…)` | 构造当前节点的局部配置。普通盒子不分配配置对象。 |
| `TextStyle effectiveTextStyle([TextOptions? options])` | 仅在本地覆盖文字装饰或基线时派生样式，绘制和构建阶段共用此规则。 |
| `bool inheritedValuesDiffer(ResolvedStyle other)` | 仅可继承字段变化时才通知后代。 |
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
