<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 渲染与文本

```dart
import 'package:core_widgets/cores.dart';
```

手工渲染只接收快照：[创建与更新](./engines#render)。读取组件的当前帧、目标、焦点或按压状态请用 [DivElement](./api#divelement)。

## RenderDiv {#renderdiv}

只消费当前帧的盒模型。不会查找样式祖先、解析声明或驱动动画。 独立使用时通过 `RenderDiv.resolved` 提供首帧，用 `applyStyle` 提交后续帧。 百分比和自然尺寸由真实约束、子内容决定；渲染树父子关系不构成样式继承。

继承 `flutter.RenderBox` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `RenderDiv.resolved(ResolvedStyle value, {Semantics? semantics, Object? child})` | 初值在插入渲染树之前即生效，不需要先提交一份默认样式。 `child` 可以是字符串或不含 WidgetSpan 的自绘内容。手工子树使用 `add`、 `remove` 操作一个 RenderBox；Widget 子树和行内 Widget 请交给 Div。 |
| `bool get managesSlots` | **内部协作** · 由内容宿主管理插槽、内容与帧写入的盒子，不受手工单子树规则限制。 |
| `OnSelectionPaint get selectionPaint` | **内部协作** · 手工盒子只画快照给出的两种选区颜色；组件的逻辑继承由所属节点提供。 |
| `ResolvedStyle get committedResolvedStyle` | 本帧的渲染输入。物理尺寸请在布局完成后读取 `boxSize`。 |
| `bool get isContentClipped` | 自绘正文是否因溢出被裁切，不包括外部盒子的圆角、遮罩和子组件。 可在布局后判断是否需要显示完整内容提示。 |
| `Offset get contentOrigin` | 内容区原点 = margin + padding 内缩，节点局部坐标（文本与单子摆位基准）。 |
| `Offset get boxOrigin` | margin 内侧真实视觉盒的起点。背景、边框、子内容命中都从这里开始。 |
| `Size get boxSize` | margin 内侧真实视觉盒尺寸，不含 margin。 |
| `int get debugLayoutCount` | layout 次数（测试用：锁定 paint-only 字段不触发 layout）。 |
| `Semantics? get semantics` | 当前语义配置。 |
| `EdgeInsets get resolvedPadding` | 已按方向解析的 padding；移交与否都返回样式声明的值。 组件实现层可据此计算调整尺寸时的内容边界。 |
| `bool get alwaysNeedsCompositing` | 当前节点是否需要合成层。 `backdropFilter` 必须进入 `BackdropFilterLayer`（默认裁剪也要以 clip layer 包住该合成层）、`filter` 必须进入 `ImageFilterLayer`；这里把合成 需求暴露给 Flutter pipeline，避免祖先裁剪或本节点裁剪在 layer / canvas 路径之间出现不一致。 |
| `bool get isRepaintBoundary` | 当前是否独立重绘。 |
| `Rect get selfHitRect` | 变换前的自身命中矩形。 |
| `bool get clipsHitBounds` | 是否裁掉超出盒子的命中区域。 |
| `Matrix4? get hitBoundsTransform` | 将命中范围变换到绘制空间的矩阵。 |
| `HitTestBehavior? get hitBehavior` | **仅子类** · 有独立交互需要时由子类指定。不指定则按背景和子内容命中。 |
| `Rect? get hoverEntryBounds` | **仅子类** · 悬停引起位移时保留原入口区域，避免静止指针在相邻帧反复进出。 |
| `PointerEnterEventListener? get onEnter` | 鼠标进入宿主时的回调。 |
| `PointerExitEventListener? get onExit` | 鼠标离开宿主时的回调。 |
| `MouseCursor get cursor` | 当前命中区域的有效光标。 |
| `bool get validForMouseTracker` | 此节点是否仍能接收鼠标跟踪事件。 |
| `Rect get semanticBounds` | 容器捕获可见盒；外边距用于排布，不能扩大该区域的语义窗口。 |
| `SemanticsNode? get debugSemantics` | 用于调试的语义节点。 |
| `set semantics(Semantics? value)` | 语义配置推送，变更标 semantics 脏。 |
| `void applyStyle(ResolvedStyle value)` | 独立盒子的唯一帧写入口。离树也可提交；等值输入不触发布局或重绘。 |
| `bool debugValidateChild(RenderObject child)` | 调试模式下检查子节点类型。 |
| `void updateContent(Object? payload)` | 更新独立盒子的自绘内容。组件盒子的内容与插槽由 DivElement 统一更新。 |
| `Offset globalToContent(Offset point)` | 从全局坐标转换到当前帧的内容区，包含自身绘制变换和像素对齐偏移。 |
| `void insert(RenderBox child, {RenderBox? after})` | 插入由宿主管理的子树。`RenderDiv.resolved` 只能接收一个 RenderBox，不能和自绘内容并存。 |
| `void setupParentData(RenderObject child)` | 为子盒准备布局和兄弟链信息。 |
| `double computeMinIntrinsicWidth(double height)` | 给定高度下的最小固有宽度。 |
| `double computeMaxIntrinsicWidth(double height)` | 给定高度下的最大固有宽度。 |
| `double computeMinIntrinsicHeight(double width)` | 给定宽度下的最小固有高度。 |
| `double computeMaxIntrinsicHeight(double width)` | 给定宽度下的最大固有高度。 |
| `void delegatePadding(RenderObject? consumer)` | **内部协作** · 把本节点的 padding 交给后代 `consumer` 施加，例如编辑器把它作为滚动视口内的内容内边距。 移交后本节点的布局与 intrinsic 不再按 padding 内缩，子内容铺满视觉盒；背景、边框与 margin 不变。 `consumer` 通过 `resolvedPadding` 读取已解析的值（含主题、状态变体与过渡），padding 变化时 本节点在自己的布局中标记后代重新布局。同一时刻只能移交给一个后代，传 null 收回。 |
| `void releasePadding(RenderObject consumer)` | **内部协作** · `consumer` 不再施加本节点的 padding 时调用；已移交给其他后代时不受影响。 |
| `Size computeDryLayout(BoxConstraints constraints)` | 按约束预估尺寸，不提交正式布局。 |
| `double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline)` | 预估给定约束下的基线。 |
| `void performLayout()` | 执行盒子与内容的正式布局。 |
| `double? computeDistanceToActualBaseline(TextBaseline baseline)` | 返回已布局内容到指定基线的距离。 |
| `bool hasDefiniteHeight(BoxConstraints outer)` | 布局时判断外框高度是否由父约束、显式高度或宽高比确定，而非由内容撑开。 自定义内容可据此决定是否填满外框给予的宽松高度。 |
| `OffsetLayer updateCompositedLayer({required OpacityLayer? oldLayer})` | 更新合成层，允许复用旧图层。 |
| `void paint(PaintingContext context, Offset offset)` | 按给定偏移绘制盒子及内容。 |
| `Rect? describeApproximatePaintClip(RenderObject child)` | 返回子节点的近似绘制裁剪区域。 |
| `void visitHitBoundsChildren(void Function(RenderBox child, Offset offset) visitor)` | 遍历参与命中范围计算的子盒与偏移。 |
| `void recordHit(BoxHitTestResult result, Offset position)` | **仅子类** · 记录已经过变换与裁剪的落点。 |
| `bool hitTest(BoxHitTestResult result, {required Offset position})` | 测试局部点并按命中顺序写入结果。 |
| `bool hitTestSelf(Offset position)` | 判断盒子自身是否阻挡后方命中。 |
| `bool hitTestChildren(BoxHitTestResult result, {required Offset position})` | 在子内容中测试局部点。 |
| `void applyPaintTransform(RenderBox child, Matrix4 transform)` | 向矩阵追加从子节点到当前节点的绘制变换。 |
| `MouseCursor resolveCursor(MouseCursor? value)` | **仅子类** · 前景、内容和滚动时冻结的光标遵循同一优先级。 |
| `void describeSemanticsConfiguration(SemanticsConfiguration config)` | 向 Flutter 提交语义配置。 |
| `void describeContainerSemantics(SemanticsConfiguration config)` | **内部协作** · 内部容器坐标宿主复用本视图的语义、动作与焦点配置。 |
| `void visitChildrenForSemantics(RenderObjectVisitor visitor)` | 枚举参与语义树的子节点。 |
| `void markNeedsSemanticsUpdate()` | 使现有语义失效，等待更新。 |
| `void attach(PipelineOwner owner)` | 挂入渲染管线，恢复关联资源。 |
| `void detach()` | 离开渲染管线，解除当前挂接。 |
| `void dispose()` | 释放本实例持有的资源。 |
| `Rect get hitBoundsPre` | pre-transform 本地系聚合命中边界（剪枝口径）。懒计算 + 缓存；无溢出时 缓存存 null 并直接返回 `selfHitRect`（常规树零额外分配）。 |
| `Rect get hitTestBounds` | 暴露给父级聚合的命中边界（父寻址空间）。矩阵不可逆时贡献退化为 pre 边界原样（与 paint 画不出来一致，宁大勿漏由 AABB 保证）。 |
| `bool get hasHitBoundsOverflow` | 是否存在溢出（聚合边界 ⊋ 自身盒）。测试探针 / 快路径判定用。 |
| `bool hitBoundsContains(Offset position)` | 剪枝辅助：位置是否落在聚合边界内（含自身盒）。 |
| `void markHitBoundsDirty()` | 标脏并向父链上溯，穿透普通 Render 节点。当前挂载周期若没有上游 命中边界，首次布局和后续几何变化都只需让自己的缓存失效。 |
| `static double? ancestorReferenceWidth(RenderObject? node)` | 沿 parent 链爬到最近提供**宽度参照**的祖先——按轴独立（width 与 height 参照可来自不同提供者）。到根仍无提供者则返回 null（后代退回 auto， 兜底不变）。 |
| `static double? ancestorReferenceHeight(RenderObject? node)` | 沿 parent 链爬到最近提供**高度参照**的祖先。 |

## DivBorderPainter {#divborderpainter}

使用与 Div 一致的圆角、边框位置和描边规则，不暴露渲染缓存。

::: details 展开 DivBorderPainter 的完整长签名与默认参数
```dart
static void paint(
  Canvas canvas, {
  required Rect rect,
  required Border border,
  BorderRadius? borderRadius,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `paint(…)` | 在指定矩形上绘制静态边框，适用于自绘进度条等局部装饰。 |

## TextResolver {#textresolver}

为 Div 的普通字符串和非交互叶子 TextSpan 提供可更新的显示文本。 在 WidgetsFlutterBinding 初始化后安装。策略属于整个 isolate，而不是某个页面： 即使节点不可见，已挂载的文字也可能传入插件。远程服务应由应用明确授权并限定来源。

| 声明 | 说明 |
| --- | --- |
| `TextResolver()` | 供子类初始化。 |
| `static TextResolver? get instance` | 当前策略。换语言或过滤规则时换实例，赋 null 还原原文；现有节点在帧前统一刷新。 |
| `static set instance(TextResolver? value)` | 替换全局文字解析策略，传 null 还原。 |
| `ValueListenable<String>? resolve(String source)` | 同步查找原文的显示值；null 表示跳过。异步结果可先返回原文，再发布译文。 不在这里阻塞、修改全局策略或同步通知其他节点。结果可共享，空串也是有效显示值。 调用方只增删监听；插件需等到最后一个监听移除后再回收结果，主动隔离过期请求。 |

## TextPainter {#textpainter}

Div 的文字排版器：应用全局字重策略，并托管选中字色覆盖层与测量副本。 覆盖层和测量副本复制本排版器的文本与段落参数，随本排版器一起释放。

继承 `flutter.TextPainter` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 TextPainter 的完整长签名与默认参数
```dart
TextPainter({
  InlineSpan? text,
  TextAlign textAlign = TextAlign.start,
  TextDirection? textDirection,
  TextScaler textScaler = const _UnspecifiedTextScaler(),
  int? maxLines,
  String? ellipsis,
  Locale? locale,
  StrutStyle? strutStyle,
  TextWidthBasis textWidthBasis = TextWidthBasis.parent,
  TextHeightBehavior? textHeightBehavior,
  Hyphens hyphens = Hyphens.manual,
})

void paintWithSelection(
  Canvas canvas,
  Offset offset,
  List<Rect> rects, {
  Color? selectionColor,
  Color? selectedTextColor,
  bool full = false,
  void Function(Canvas canvas, TextPainter layer, Offset offset)? paintLayer,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `TextPainter(…)` | 创建排版器，并在提供 `text` 时设置默认字重轴。 |
| `static double? Function(TextStyle)? fontWeightResolver` | 根据段落默认样式返回字重轴，每次设置文本调用一次。 赋值可替换默认策略，设为 `null` 关闭，赋回 `defaultFontWeightResolver` 恢复。 回调返回 `null` 时沿用原样式，其余值须符合 `FontVariation.weight` 的范围。 |
| `TextPainter get measurer` | 常驻的测量副本，供 dry layout、固有尺寸等探测排版复用，不影响本排版器的排版结果。 首次读取时创建，随本排版器释放；需要与本排版器不同的配置时可以直接改写。 |
| `set text(InlineSpan? value)` | 替换待排版的行内内容。 |
| `set textWidthBasis(TextWidthBasis value)` | 设置段落宽度的计算基准。 |
| `static double? defaultFontWeightResolver(TextStyle style)` | 按 Android 系统实测值补齐字重轴。插件首次读取后缓存，缺档不推算。 |
| `void setText(InlineSpan? span)` | 为原始文本 `span` 提供回调返回的默认字重轴。 策略变化后，可重新提交原始文本。 已解析的文本可以直接赋给 `flutter.TextPainter.text`。 |
| `void markNeedsLayout()` | 使文本布局缓存失效。 |
| `void setPlaceholderDimensions(List<PlaceholderDimensions>? value)` | 设置行内占位符对应的尺寸。 |
| `void layout({double minWidth = 0.0, double maxWidth = double.infinity})` | 在最小和最大宽度之间排版段落。 |
| `TextPainter selectionOverlay(Color? textColor)` | 选中字色覆盖层：复制当前文本与段落参数，前景色替换为 `textColor`，并清除文字背景。 须在 `layout` 之后读取。字色不变时复用上次结果；文本、段落参数、占位尺寸或排版约束 变化后重新生成。 |
| `paintWithSelection(…)` | 绘制带选区的文字：`rects` 之外绘制本排版器，之内先铺 `selectionColor`，再绘制 `selectionOverlay`。 `offset` 是文字原点，`rects` 使用画布坐标。`full` 表示选区覆盖全部文字，此时省去正文与裁剪。 `paintLayer` 可分别接管正文和选中覆盖层的绘制；缺省直接绘制。 |
| `TextPainter syncMeasurer()` | 把文本与段落参数复制到 `measurer` 并返回它；占位尺寸与排版约束由调用方设置。 参数未变时各属性保持原值，副本沿用上次的排版缓存。 |
| `void dispose()` | 释放本实例持有的资源。 |
