<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# Style API

```dart
import 'package:core_widgets/style.dart';
```

示例：[文字与间距](./) · [点击与禁用](./interaction) · [外观与动画](./usage)。调用 `copyWith` 时，不传参数表示保留原值，传 `null` 可清除可空字段。

## Style {#style}

Div 的声明式样式。

::: details 展开 Style 的完整长签名与默认参数
```dart
const Style({
  Map<Object, Object>? vars,
  StyleOptions? options,
  TextOptions? textOptions,
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  FontStyle? fontStyle,
  String? fontFamily,
  List<String>? fontFamilyFallback,
  double? lineHeight,
  double? letterSpacing,
  double? wordSpacing,
  List<FontFeature>? fontFeatureSettings,
  TextAlign? textAlign,
  List<Shadow>? textShadow,
  TextDecoration? textDecorationLine,
  Color? textDecorationColor,
  TextDecorationStyle? textDecorationStyle,
  double? textDecorationThickness,
  Color? textBackgroundColor,
  List<FontVariation>? fontVariationSettings,
  bool? softWrap,
  TextOverflow? textOverflow,
  int? maxLines,
  TextDirection? direction,
  MouseCursor? cursor,
  PointerEvents? pointerEvents,
  double? iconSize,
  Color? iconColor,
  UserSelect? userSelect,
  Object? width,
  Object? height,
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
  Object? minWidth,
  Object? maxWidth,
  Object? minHeight,
  Object? maxHeight,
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
  Style? xs,
  Style? sm,
  Style? md,
  Style? lg,
  Style? xl,
  Style? onHover,
  Style? onTap,
  Style? onFocus,
  Style? onFocusVisible,
  Style? onFocusWithin,
  Style? onSelected,
  Style? onDisabled,
  Style? onSelection,
  Style? onDark,
  List<Transition>? transition,
  List<Animation>? animation,
  Style? starting,
})

Style copyWith({
  Object? vars = $absent,
  Object? options = $absent,
  Object? textOptions = $absent,
  Object? color = $absent,
  Object? fontSize = $absent,
  Object? fontWeight = $absent,
  Object? fontStyle = $absent,
  Object? fontFamily = $absent,
  Object? fontFamilyFallback = $absent,
  Object? lineHeight = $absent,
  Object? letterSpacing = $absent,
  Object? wordSpacing = $absent,
  Object? fontFeatureSettings = $absent,
  Object? textAlign = $absent,
  Object? textShadow = $absent,
  Object? textDecorationLine = $absent,
  Object? textDecorationColor = $absent,
  Object? textDecorationStyle = $absent,
  Object? textDecorationThickness = $absent,
  Object? textBackgroundColor = $absent,
  Object? fontVariationSettings = $absent,
  Object? softWrap = $absent,
  Object? textOverflow = $absent,
  Object? maxLines = $absent,
  Object? direction = $absent,
  Object? cursor = $absent,
  Object? pointerEvents = $absent,
  Object? iconSize = $absent,
  Object? iconColor = $absent,
  Object? userSelect = $absent,
  Object? width = $absent,
  Object? height = $absent,
  Object? widthFactor = $absent,
  Object? heightFactor = $absent,
  Object? bgColor = $absent,
  Object? padding = $absent,
  Object? margin = $absent,
  Object? alignment = $absent,
  Object? border = $absent,
  Object? borderRadius = $absent,
  Object? clipPath = $absent,
  Object? boxShadow = $absent,
  Object? minWidth = $absent,
  Object? maxWidth = $absent,
  Object? minHeight = $absent,
  Object? maxHeight = $absent,
  Object? opacity = $absent,
  Object? transform = $absent,
  Object? transformOrigin = $absent,
  Object? clipBehavior = $absent,
  Object? gradient = $absent,
  Object? backgroundImage = $absent,
  Object? outline = $absent,
  Object? aspectRatio = $absent,
  Object? filter = $absent,
  Object? backdropFilter = $absent,
  Object? xs = $absent,
  Object? sm = $absent,
  Object? md = $absent,
  Object? lg = $absent,
  Object? xl = $absent,
  Object? onHover = $absent,
  Object? onTap = $absent,
  Object? onFocus = $absent,
  Object? onFocusVisible = $absent,
  Object? onFocusWithin = $absent,
  Object? onSelected = $absent,
  Object? onDisabled = $absent,
  Object? onSelection = $absent,
  Object? onDark = $absent,
  Object? transition = $absent,
  Object? animation = $absent,
  Object? starting = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Style(…)` | 创建样式。 |
| `final Map<Object, Object>? vars` | 后代可读取的变量。按 key 继承，同类型的 `ElMergeModel` 逐字段合并，其余值由当前层及命中变体覆盖。 可用常量或枚举作为键，在上层组件中约定变量的语义。 变量值按运行时类型和自身相等性比较，声明后请勿原地修改表或值。 |
| `final StyleOptions? options` | 当前视图的渲染配置，不继承，只能在基础样式中声明。 |
| `final TextOptions? textOptions` | 仅作用于当前文本的高级配置，不继承且不接受状态、断点、入场或关键帧变体。 |

### 文字与段落

| 声明 | 说明 |
| --- | --- |
| `final Color? color` | 文本色。继承字段。 |
| `final double? fontSize` | 字号。继承字段。 |
| `final FontWeight? fontWeight` | 字重。继承字段。保持强类型 `FontWeight?`——不做 var 槽，否则 `fontWeight: .w500` 点简写失去类型上下文。 |
| `final FontStyle? fontStyle` | 字形（斜体）。继承字段。 |
| `final String? fontFamily` | 字体族。继承字段。 |
| `final List<String>? fontFamilyFallback` | 字体回退族列表。继承字段。 |
| `final List<FontFeature>? fontFeatureSettings` | OpenType 字体特性（CSS `font-feature-settings`，如 `tnum` / `liga` / `smcp`）。 继承字段。 |
| `final Color? textDecorationColor` | 装饰线颜色（CSS `text-decoration-color`，独立于文字色）。继承字段。 |
| `final TextDecorationStyle? textDecorationStyle` | 装饰线样式（CSS `text-decoration-style`，实线/虚线/波浪线等）。继承字段。 |
| `final double? textDecorationThickness` | 装饰线粗细（CSS `text-decoration-thickness`）。继承字段。 |
| `final List<FontVariation>? fontVariationSettings` | 可变字体轴设置（CSS `font-variation-settings`，如 `wght` / `wdth` / `slnt`）。继承字段。 按 Flutter 规则原样传递，显式 wght 覆盖 fontWeight；空列表清除继承轴。 |
| `final double? lineHeight` | 行高倍数。继承字段。 |
| `final double? letterSpacing` | 字符间距。继承字段。 |
| `final double? wordSpacing` | 单词间距。继承字段。 |
| `final TextAlign? textAlign` | 文本对齐。继承字段。 |
| `final List<Shadow>? textShadow` | 文本阴影。继承字段。 |
| `final TextDecoration? textDecorationLine` | 文本装饰线类型（CSS `text-decoration-line`）。非继承字段。 |
| `final Color? textBackgroundColor` | 文本背景色。非继承字段。 |
| `final bool? softWrap` | 软换行。非继承字段。 |
| `final TextOverflow? textOverflow` | 文本溢出策略（CSS `text-overflow` 的 Flutter 子集）。非继承字段。 |
| `final int? maxLines` | 最大行数。非继承字段。 |
| `final TextDirection? direction` | 文本方向（CSS `direction`，LTR / RTL）。继承字段。 |

### 光标、命中与图标

| 声明 | 说明 |
| --- | --- |
| `final MouseCursor? cursor` | 鼠标光标。继承字段。 |
| `final PointerEvents? pointerEvents` | 指针命中行为（CSS `pointer-events` 子集，见 `PointerEvents`）。继承字段： `PointerEvents.none` 使节点自身与非 Div 内容对指针透明（命中穿透到下层）， Div 后代显式声明 `PointerEvents.auto` 可局部重新启用。 |
| `final double? iconSize` | 图标字号。继承字段。 |
| `final Color? iconColor` | 图标颜色。继承字段。 |
| `final UserSelect? userSelect` | 选中文本行为（CSS `user-select` 子集，见 `UserSelect`）。只由 `DocsSelection` / 参与者的选区注册逻辑读取，不进入 cascade； 自下而上**最近显式声明**生效（auto / 未声明继续向上，text / all 抵消祖先 none，all 原子整选）。 |

### 盒模型与绘制

| 声明 | 说明 |
| --- | --- |
| `final Object? width` | 节点宽度。 |
| `final Object? height` | 节点高度。接受形态同 `width`；**auto 决策流程相同**（轴对调，百分比 参照 containing 可用高度）。 |
| `final double? widthFactor` | auto 宽度相对自然盒宽度的系数，作用等同 Flutter Align.widthFactor。 |
| `final double? heightFactor` | auto 高度相对自然盒高度的系数，作用等同 Flutter Align.heightFactor。 |
| `final Color? bgColor` | 节点背景色（CSS `background-color`）。 |
| `final EdgeInsetsGeometry? padding` | 原生内边距，支持物理边和逻辑边，按当前文字方向解析。 |
| `final EdgeInsetsGeometry? margin` | 外边距。Layout 影响。形态同 `padding`（支持负值边）。 |
| `final AlignmentGeometry? alignment` | 单 child 在节点内容区内的对齐（Flutter `Container.alignment` 语义）。 子对齐。null = 贴左上（不显式撑满父）。 多子对齐请用外层 `Row` / `Column` / `Stack`。 |
| `final Border? border` | 边框。**仅绘制，永不参与布局**（2026-07-04 用户裁决——同 `outline`， 只是允许精确绘制具体某条边）。不占 content 空间、不进 intrinsic、不影响 子/兄弟位置；hover/tap 改边框粗细不会引起周围元素平移。 |
| `final BorderRadiusGeometry? borderRadius` | 圆角。Paint-only。 |
| `final CustomClipper<Path>? clipPath` | 裁剪路径（CSS `clip-path`，由 Flutter 的 CustomClipper 提供形状）。Paint-only。 |
| `final List<BoxShadow>? boxShadow` | 盒阴影列表。外阴影只显示在盒外，不会透过半透明背景；内阴影用 `BoxShadow(inset: true)`。 |
| `final Object? minWidth` | 最小宽度约束。形态同 `width`（数值或百分比）。 `width` 为 auto 时：抬高盒宽下限，也会抬高传给 child 的 minWidth。 |
| `final Object? maxWidth` | 最大宽度约束。形态同 `width`。auto 时：cap 盒宽上限（优先级高于 hug）。 |
| `final Object? minHeight` | 最小高度约束。形态同 `width`。Layout 影响。 |
| `final Object? maxHeight` | 最大高度约束。形态同 `width`。Layout 影响。 |
| `final double? opacity` | 透明度（0~1）。Paint-only。 |
| `final Transform? transform` | 视觉变换。Paint-only。 |
| `final AlignmentGeometry? transformOrigin` | 变换原点对齐（CSS `transform-origin`）。Paint-only。 |
| `final Clip? clipBehavior` | 裁剪行为。Paint-only。 |
| `final Gradient? gradient` | 渐变背景。Paint-only。Paint 顺序：bgColor &lt; backgroundImage &lt; gradient（CSS 短手默认）。 |
| `final DecorationImage? backgroundImage` | 背景图（CSS `background-image`，含 fit/alignment/repeat）。Paint-only。Paint 顺序：在 bgColor 之上、 gradient 之下。 |
| `final Outline? outline` | 轮廓描边，仅参与绘制，不影响布局；支持向内、居中和向外扩散。 `Outline` 聚合宽度、颜色、渐变、偏移与扩散方式。 自动支持 null ↔ value 平滑过渡（width / color alpha / offset 同时从 0 渐入） 与自适应圆角外推算法（解决小圆角 + 大 offset 时变胶囊的失真）。 |
| `final double? aspectRatio` | 宽高比（width÷height）。Layout 影响 —— 与 width/height/min-max 协同。 |
| `final Filter? filter` | 自身滤镜（CSS `filter`）。Paint-only。 |
| `final Filter? backdropFilter` | 背景滤镜（CSS `backdrop-filter`）。只在盒内显示滤镜效果，不裁剪外阴影、轮廓或子项。 |

### 断点与状态变体

| 声明 | 说明 |
| --- | --- |
| `final Style? xs` | 响应式：处于极小布局（&lt;=320）时生效。 |
| `final Style? sm` | 响应式：处于移动端布局（&lt;=640）时生效。见 `xs` 优先级说明。 |
| `final Style? md` | 响应式：处于平板布局（&lt;=1024）时生效。见 `xs` 优先级说明。 |
| `final Style? lg` | 响应式：处于桌面布局（&lt;=1920）时生效。见 `xs` 优先级说明。 |
| `final Style? xl` | 响应式：处于超大桌面布局（&lt;=2560）时生效。见 `xs` 优先级说明。 |
| `final Style? onHover` | 鼠标悬停状态变体。 |
| `final Style? onTap` | 指针或键盘按压时的反馈样式，点击回调由 `Event.onTap` 声明。 |
| `final Style? onFocus` | 节点获取焦点状态变体。 |
| `final Style? onFocusVisible` | 键盘导航焦点变体：Tab 或实际键盘换焦开启，鼠标或触摸按下收起。 方向键单纯用于滚动或编辑时不会开启。 普通文字输入、程序聚焦与生命周期恢复不会自行开启；同一 View 内的 后续焦点转移沿用导航状态。焦点环声明在这里，优先级紧邻 `onFocus` 之上。 |
| `final Style? onFocusWithin` | 节点或后代获取焦点状态变体。 |
| `final Style? onSelected` | 组件处于选中状态时应用的样式。 同层声明中覆盖 `onFocusVisible`，可继续由 `onDark` 和 `onDisabled` 覆盖。 |
| `final Style? onDisabled` | 禁用状态变体。 |
| `final Style? onSelection` | 内容被选中时的样式。背景色与文字色分别沿 Div 祖先链继承。 |
| `final Style? onDark` | 暗色主题状态变体。 |

### 动效声明

| 声明 | 说明 |
| --- | --- |
| `final List<Transition>? transition` | 字段过渡声明列表。同字段后定义的覆盖前定义的。 **整体替换**（CSS `transition` 单条声明口径）：merge 后表非 null 即整表 覆前表，合并时不逐项追加。 |
| `final List<Animation>? animation` | 关键帧动画声明列表（CSS `animation` + `@keyframes` 等价物，见 `Animation`）。 **整体替换**（同 `transition`）：变体声明的表按 longhand 覆盖语义整表替换 base 表（如 `onHover: Style(animation: [])` 在 hover 时停掉全部动画）。 同字段被多条动画覆盖时靠后者胜出（CSS `animation-name` 列表序）。 动画驱动的字段变化不触发 transition（CSS 口径）。 |
| `final Style? starting` | 入场起始样式（CSS `@starting-style` 等价物）。 |
| `static bool hasFocusStyle(Style? style)` | 样式或任一嵌套变体声明了 `onFocus` / `onFocusVisible` 时为 true。 |
| `Style resolveEnvironment(BuildContext context, {bool selected = false, bool disabled = false})` | 按 Div 的级联顺序解析主题与断点。向外部控件传递样式时可同时指定选中和禁用状态。 |
| `static double? resolveLength(Object? value, double available)` | 按 Style 长度规则将数字或百分比字符串换算成逻辑像素，百分比参照 `available`；auto 或无效值返回 null。 |
| `static TextStyle toTextStyle(Style? style)` | 将 `style` 自身声明的文字字段转换为 Flutter `TextStyle`，不含继承值。 |

### 解析、转换与复制

| 声明 | 说明 |
| --- | --- |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |
| `Style merge(Style? other)` | 合并另一份声明，优先使用对方已声明的值。 |

## StyleOptions {#styleoptions}

当前视图的局部渲染选项，不参与变体和过渡。

::: details 展开 StyleOptions 的完整长签名与默认参数
```dart
const StyleOptions({
  bool? pixelSnap,
  bool? snapDecoration,
  bool? physicalPixels,
  bool? repaintBoundary,
  bool? isAntiAlias,
  FilterQuality? filterQuality,
  bool? transformHitTests,
  bool? ignoreSemantics,
})

StyleOptions copyWith({
  Object? pixelSnap = $absent,
  Object? snapDecoration = $absent,
  Object? physicalPixels = $absent,
  Object? repaintBoundary = $absent,
  Object? isAntiAlias = $absent,
  Object? filterQuality = $absent,
  Object? transformHitTests = $absent,
  Object? ignoreSemantics = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `StyleOptions(…)` | 合并时未声明的字段保留原值。 |
| `final bool? pixelSnap` | 重绘时将盒子四边对齐到物理像素，默认关闭。 在 Windows 125% 等分数缩放下，如果移动菜单或弹窗后细边框发虚、贴边阴影深浅不一， 可在外框上开启。 子内容跟随左上角平移，布局和文字排版保持不变。边框和阴影的单位由 `physicalPixels` 控制。 每次重绘都要沿祖先链换算坐标。避免给长列表逐项开启、给填满父盒的子盒重复开启， 或用于需要连续平移的动画。旋转、斜切或透视时跳过，复用图层移动时要到下次重绘才重新对齐。 |
| `final bool? snapDecoration` | 仅在重绘时对齐直角底色、边框和轮廓，不平移子内容、命中区或语义。默认关闭。 用于列表的悬停与选中面；在多重采样下，即使关闭抗锯齿，分数边界仍可能混色。 没有绘制装饰的空行不会遍历祖先。带裁剪、变换、圆角或其他复合效果的盒子跳过； 需要整盒对齐时用 `pixelSnap`，两者同时开启时以 `pixelSnap` 为准。 |
| `final bool? physicalPixels` | 按物理像素声明边框宽度、轮廓宽度与偏移、阴影偏移及扩散和模糊半径，默认关闭。 适合桌面菜单的单像素描边、分割线和固定像素的阴影。绘制时按设备像素比换算， 例如在 125% 缩放下，宽度 1 对应 0.8 逻辑像素。布局、圆角和文字仍使用逻辑像素。 装饰需要跟随系统缩放，或已手动除以设备像素比时，保持关闭。额外的变换仍会缩放装饰。 此选项不对齐盒子位置。若边缘落在两个像素之间，可同时开启 `pixelSnap`。 |
| `final bool? repaintBoundary` | 预留独立重绘边界开关，暂未生效。 |
| `final bool? isAntiAlias` | 本盒的纯色/渐变背景、边框与轮廓是否抗锯齿。默认开启，不改变子内容、阴影或裁剪。 直角的密集列表可配合 `physicalPixels` 关闭抗锯齿，让相邻色块在光栅化时 直接分界，不需要逐项 `pixelSnap`，也不移动命中区域。圆角和斜线宜保留默认值。 |
| `final FilterQuality? filterQuality` | 预留图像采样质量，暂未生效。 |
| `final bool? transformHitTests` | 预留变换命中测试开关，暂未生效。 |
| `final bool? ignoreSemantics` | 预留忽略语义开关，暂未生效。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |
| `StyleOptions merge(StyleOptions? other)` | 合并另一份声明，优先使用对方已声明的值。 |

## TextOptions {#textoptions}

仅作用于当前文本的高级配置，不继承且不参与状态、断点、入场与关键帧变体。

::: details 展开 TextOptions 的完整长签名与默认参数
```dart
const TextOptions({
  Locale? locale,
  TextScaler? textScaler,
  StrutStyle? strutStyle,
  TextWidthBasis? textWidthBasis,
  TextHeightBehavior? textHeightBehavior,
  TextLeadingDistribution? leadingDistribution,
  TextBaseline? textBaseline,
})

TextOptions copyWith({
  Object? locale = $absent,
  Object? textScaler = $absent,
  Object? strutStyle = $absent,
  Object? textWidthBasis = $absent,
  Object? textHeightBehavior = $absent,
  Object? leadingDistribution = $absent,
  Object? textBaseline = $absent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `TextOptions(…)` | 创建稀疏配置，未声明的环境参数由当前文本宿主提供。 |
| `final Locale? locale` | 当前段落的字形语言提示，不向后代继承。 |
| `final TextScaler? textScaler` | 当前段落的文字缩放规则，不向后代继承。 |
| `final StrutStyle? strutStyle` | 当前段落的最小行高与基线度量，不向后代继承。 |
| `final TextWidthBasis? textWidthBasis` | 当前段落的宽度基准，未声明时使用 parent，不向后代继承。 |
| `final TextHeightBehavior? textHeightBehavior` | 当前段落首尾行的行高度量规则，不向后代继承。 |
| `final TextLeadingDistribution? leadingDistribution` | 当前文本的行高余量分布，未声明时由文本引擎采用 even。 |
| `final TextBaseline? textBaseline` | 当前文本的字形基线种类。 |
| `TextOptions merge([TextOptions? other])` | 合并非空声明，保留当前未被覆盖的字段。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `copyWith(…)` | 返回替换指定字段后的副本，其余字段沿用原值。 |

## Dimension {#dimension}

长度字段（width / height / minWidth / maxWidth / minHeight / maxHeight） 的归一化值类型。

| 声明 | 说明 |
| --- | --- |
| `const Dimension.pixels(double v)` | 像素值。 |
| `const Dimension.percent(double v)` | 百分比（`v` = 80.0 表示 80%）。 |
| `const Dimension.calc(double pxPart, double percentPart)` | CSS `calc(px + percent%)` 形态。 **不**作为 public construction shape —— 仅 `lerp` 跨 kind 时生成， user 直接写 `calc` 字面量目前不接（`parse` 返回 `auto`）。 |
| `static const Dimension auto` | 未声明（user 不写 / 写 null / 字符串无法解析时的兜底）。 |
| `final LengthKind kind` | 类型。 |
| `final double pxPart` | 像素分量。pixels 时 = 数值；percent 时 = 0；calc 时 = px 部分；auto 无意义。 |
| `final double percentPart` | 百分比分量。percent 时 = ratio（80 = 80%）；calc 时 = percent 部分； pixels / auto 时 = 0。 |
| `bool get isAuto` | 是否 auto。 |
| `bool get isNegative` | 是否负值（用于 adjuster clamp）。auto 不视为负。 pixels / percent / calc：任一分量为负即视为负。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `static Dimension? parse(Object? value)` | 解析公共输入：`num` / `String` / `null` / 现成 `Dimension`。 |
| `double? resolve(double available)` | 折算为像素。 |
| `static Dimension lerp(Dimension a, Dimension b, double t)` | 同 kind 数值插值；跨 kind 用 `calc` 形态做 lazy 像素插值。 auto 与 非 auto 之间走 snap（auto 无法 calc）。 |
| `bool ==(Object other)` | 比较是否相等。 |
| `String toString()` | 返回便于诊断的字符串。 |

## LengthKind {#lengthkind}

`Dimension` 的四态枚举。

| 声明 | 说明 |
| --- | --- |
| `static const LengthKind auto` | 交由布局决定尺寸。 |
| `static const LengthKind pixels` | 固定逻辑像素值。 |
| `static const LengthKind percent` | 相对于可用尺寸的百分比。 |
| `static const LengthKind calc` | 固定值与百分比的组合。 |
| `static const List<LengthKind> values` | 按声明顺序列出全部枚举值。 |

## UserSelect {#userselect}

CSS `user-select` 的体验适配子集（`contain` 不支持：需要拖拽端点钳制，暂无场景）。 非继承字段：参与者自下而上找**最近的显式声明**（`auto` / 未声明继续向上）， 由它决定可选性；`text` / `all` 一旦定住，更外层的 `none` 不再屏蔽 （局部重新开启，对齐 CSS `user-select` 非继承解析）。

| 声明 | 说明 |
| --- | --- |
| `static const UserSelect auto` | 跟随最近祖先的显式声明；整链无声明时可选中。行为等价于不声明， 用于在 copyWith / merge 合成里显式复位掉合入的 `none`。 |
| `static const UserSelect text` | 节点及其后代参与字符选中，并抵消祖先的 `none`（局部重新开启）。 |
| `static const UserSelect none` | 节点及其后代不参与 DocsSelection 字符选中。 |
| `static const UserSelect all` | 整体选择快捷行为：移动端长按、桌面或触摸双击命中时选中整个作用域； 普通鼠标拖选保持字符级精度，不会仅因经过该子树就扩成全选。桌面单击只 清空现有选区，后续第三击无操作。嵌套声明取最近者：子树内更近的 `text` / `none` / `all` 声明会把自己的子树从本作用域挖走。 |
| `static const List<UserSelect> values` | 按声明顺序列出全部枚举值。 |

## PointerEvents {#pointerevents}

CSS `pointer-events` 的盒模型子集（SVG 专属值不支持）。

| 声明 | 说明 |
| --- | --- |
| `static const PointerEvents auto` | 正常参与命中。显式声明可抵消祖先的 `none`（局部重新启用）。 |
| `static const PointerEvents none` | 节点及其后代对指针透明（命中穿透），后代显式 `auto` 除外。 |
| `static const List<PointerEvents> values` | 按声明顺序列出全部枚举值。 |
