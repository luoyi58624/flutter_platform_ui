<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 渲染与文本

```dart
import 'package:core_widgets/cores.dart';
```

已有每一帧的样式时，使用 `RenderDiv.resolved` 和 `applyStyle`。[独立接入示例](./engines#render)。需要自动订阅和动画时用 [Div](./)。

## RenderDiv {#renderdiv}

Div 的盒布局和绘制。使用 `RenderDiv.resolved` 独立渲染，或使用 `RenderDiv.new` 组合声明与事件。

继承 `flutter.RenderBox` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 RenderDiv 的完整长签名与默认参数
```dart
RenderDiv({
  Style? style,
  Event? event,
  Semantics? semantics,
  Object? child,
  bool disabled = false,
  bool selected = false,
})

void updateWidgetConfiguration({
  required RenderDiv? styleParent,
  required Style? style,
  required Event? event,
  required Semantics? semantics,
  required bool disabled,
  required bool selected,
  required int environmentStates,
  required ThemeModeData? themeSwitch,
})

void setFocusSemantics({
  required bool includeSemantics,
  required bool focusable,
  bool focused = false,
})

void setFocus(
  bool v, {
  FocusReason reason = FocusReason.programmatic,
  Offset? globalPosition,
  Offset? localPosition,
  bool focusVisible = false,
  bool focusWithin = false,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `RenderDiv(…)` | 创建供**自定义 RenderObject 宿主**直接持有的节点（render 层正门）。 |
| `RenderDiv.resolved(ResolvedStyle value, {Semantics? semantics, Object? child})` | 独立渲染宿主。构造后立即可读 `committedResolvedStyle`，后续只接收 `applyStyle`。 不查找样式父级，不解析声明，不接入事件或动画。调用方负责提供每一帧的样式和环境变化。 `child` 可传字符串、纯文本混排等自绘载荷；Widget 和 WidgetSpan 请交给 Div。 手动管理的 RenderBox 子树使用 `add` 与 `remove`，不能当作内容载荷传入。 |
| `FocusNode? get eventFocusNode` | 获取当前节点实际持有的焦点。菜单可据此恢复焦点，无需访问内部事件宿主。 |
| `EventFocusTarget? get eventFocus` | **内部协作** · 用于处理事件焦点操作的内部目标。 |
| `DivContent? get content` | 当前按需内容模块；空盒与普通 Widget 子树不创建模块。 |
| `Object? get ownerNode` | 当前 Element 声明，供内容和事件模块关联来源节点。 |
| `Offset get contentOrigin` | 内容区原点 = margin + padding 内缩，节点局部坐标（文本与单子摆位基准）。 |
| `Offset get boxOrigin` | margin 内侧真实视觉盒的起点。背景、边框、子内容命中都从这里开始。 |
| `Size get boxSize` | margin 内侧真实视觉盒尺寸，不含 margin。 |
| `Style? get style` | 当前样式。 |
| `int get debugLayoutCount` | layout 次数（测试用：锁定 paint-only 字段不触发 layout）。 |
| `Event? get event` | 当前事件配置。 |
| `Semantics? get semantics` | 当前语义配置。 |
| `bool get disabled` | 是否禁用，直接读取视图状态位。 |
| `ResolvedStyle get committedResolvedStyle` | 当前已提交的样式快照，可能是动画中间值。 |
| `FieldMask get explicitlySetMask` | 本地显式赋值的字段集合。 |
| `EdgeInsets get resolvedPadding` | 已按方向解析的 padding；移交与否都返回样式声明的值。 组件实现层可据此计算调整尺寸时的内容边界。 |
| `bool get alwaysNeedsCompositing` | 当前节点是否需要合成层。 `backdropFilter` 必须进入 `BackdropFilterLayer`（默认裁剪也要以 clip layer 包住该合成层）、`filter` 必须进入 `ImageFilterLayer`；这里把合成 需求暴露给 Flutter pipeline，避免祖先裁剪或本节点裁剪在 layer / canvas 路径之间出现不一致。 |
| `bool get isRepaintBoundary` | 当前是否独立重绘。 |
| `Rect get selfHitRect` | 变换前的自身命中矩形。 |
| `bool get clipsHitBounds` | 是否裁掉超出盒子的命中区域。 |
| `Matrix4? get hitBoundsTransform` | 将命中范围变换到绘制空间的矩阵。 |
| `EventEngin? get eventInput` | 此盒子持有的事件引擎，未启用时为空。 |
| `PointerEnterEventListener? get onEnter` | 鼠标进入宿主时的回调。 |
| `PointerExitEventListener? get onExit` | 鼠标离开宿主时的回调。 |
| `MouseCursor get cursor` | 当前命中区域的有效光标。 |
| `bool get validForMouseTracker` | 此节点是否仍能接收鼠标跟踪事件。 |
| `Rect get semanticBounds` | 容器捕获可见盒；外边距用于排布，不能扩大该区域的语义窗口。 |
| `SemanticsNode? get debugSemantics` | 用于调试的语义节点。 |
| `set style(Style? value)` | 声明变化和旧反馈释放属于同一批，挂载前只记住最新声明。 |
| `set event(Event? value)` | 事件配置推送（element / 宿主共用）：非 null 懒建 dispatcher 并绑定； 置 null 后由内部焦点宿主按需回收派发器。 |
| `set semantics(Semantics? value)` | 语义配置推送，变更标 semantics 脏。 |
| `set disabled(bool value)` | 同步禁用状态，同时结束子树输入并刷新禁用样式。 |
| `void applyStyle(ResolvedStyle value)` | 提交已决定的当前帧。差异由渲染对象计算，离树时也能更新；不会自动插值。 输入模式在构造时确定，混用声明与快照或向已销毁的节点写值会抛出 `StateError`。 |
| `void setStyleParent(RenderDiv? value)` | **内部协作** · 绑定逻辑样式祖先；仅跨渲染树的节点登记额外继承关系。 |
| `void bindElementHost(RenderElementHost host)` | **内部协作** · 绑定所属 Element，创建渲染对象时调用一次。 |
| `void refreshTickerMode({bool active = true})` | **内部协作** · 换父后重新寻找环境，摘树期间立即静音现有时钟。 |
| `bool debugValidateChild(RenderObject child)` | 调试模式下检查子节点类型。 |
| `void syncDecorationPixelRatio(double? ratio)` | **内部协作** · 仅更新盒装饰的单位换算，不触发样式级联或布局。 |
| `void updateContent(Object? payload)` | 更新独立内容载荷，结构切换前由 Element 撤下旧子树。 |
| `updateWidgetConfiguration(…)` | **内部协作** · 更新 Widget 的声明，在受控状态或环境状态变化时以完整配置计算过渡终点。 `environmentStates` 是 Element 按样式变体从主题与断点作用域读取的状态位；`themeSwitch` 非空 表示所在主题作用域正在切换明暗，本帧的样式变化统一使用它的过渡参数。 |
| `KeyEventDetails? dispatchKeyEvent(KeyEvent event)` | 从 Element 层转发聚焦节点收到的键盘事件。 |
| `void rememberFocusEventPosition(Offset globalPosition, Offset localPosition)` | Element 层请求点击聚焦前写入本次 pointer 全局坐标。 |
| `Offset eventLocalPositionFromGlobal(Offset globalPosition)` | Event 使用内容盒坐标作为 localPosition，和样式声明的 width/height 对齐。 |
| `setFocusSemantics(…)` | 同步焦点语义配置。 |
| `void setHover(bool v)` | 设置 hover 状态。 |
| `void setTap(bool v)` | 设置 tap 按压状态。 |
| `void setDark(bool v)` | 设置自身明暗状态，供直接持有节点的宿主使用；`Div` 由主题作用域驱动。 |
| `void syncEnvironmentStates(int states)` | **内部协作** · 写入从主题与断点作用域读取的状态位，只有声明了对应变体才重新级联。 挂载前只记录状态位，首次级联在 attach 时完成。 |
| `setFocus(…)` | 设置自身主焦点状态。由 Element 层 FocusNode listener 驱动。 `focusVisible`：本次聚焦是否为"应显示焦点指示"的形态（CSS `:focus-visible`）——Element 按所属 View 的导航输入状态同步；输入方式 改变时可在同一持焦节点上更新，失焦随 focus 位一起清零。 |
| `void setFocusWithin(bool v)` | 自身拥有主焦点时必然也在焦点路径上。 |
| `void visitInheritableChildren(void Function(InheritableNode child) visitor)` | 遍历参与样式继承的子节点。 |
| `InheritedDelta? reresolveFromInheritance(InheritedDelta change)` | **内部协作** · 一次接收父级本帧的所有变化。遮挡只剪掉计算，不能丢掉最新父快照。 |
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
| `bool hitTest(BoxHitTestResult result, {required Offset position})` | 测试局部点并按命中顺序写入结果。 |
| `bool hitTestSelf(Offset position)` | 判断盒子自身是否阻挡后方命中。 |
| `bool hitTestChildren(BoxHitTestResult result, {required Offset position})` | 在子内容中测试局部点。 |
| `void applyPaintTransform(RenderBox child, Matrix4 transform)` | 向矩阵追加从子节点到当前节点的绘制变换。 |
| `void focusOnDown(PointerDownEvent event)` | 处理指针按下时的焦点请求。 |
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
| `void markHitBoundsDirty()` | 标脏并向父链上溯（早停于已脏节点）。布局入口与 paint-only transform 写入路径调用；非协议中间节点（官方 render）穿透继续上溯。 |
| `static double? ancestorReferenceWidth(RenderObject? node)` | 沿 parent 链爬到最近提供**宽度参照**的祖先——按轴独立（width 与 height 参照可来自不同提供者）。到根仍无提供者则返回 null（后代退回 auto， 兜底不变）。 |
| `static double? ancestorReferenceHeight(RenderObject? node)` | 沿 parent 链爬到最近提供**高度参照**的祖先。 |

## DivRenderObserver {#divrenderobserver}

自绘 Widget 在渲染阶段读取相邻 Div 的外观，或订阅交互变化。

| 声明 | 说明 |
| --- | --- |
| `Border? get border` | 当前帧绘制的边框，包括状态过渡的中间值。 |
| `SemanticsProperties? get semantics` | 节点声明的辅助技术属性。 |
| `({Color? color, double? size, double? weight}) get iconStyle` | 自绘图标使用的有效字号、颜色与字重。 |
| `Listenable get styleChanges` | 样式提交后的通知，适用于依赖继承图标外观的渲染对象。 |
| `({bool disabled, bool focusVisible, bool hovered, bool pressed}) get interaction` | 影响相邻交互控件绘制的状态。 |
| `static RenderDiv? maybeHostOf(BuildContext context)` | 查找最近的级联宿主，不订阅变化。跨渲染边界时也遵循样式继承关系。 |
| `static DivRenderObserver? from(Object? target)` | 目标是 Div 的渲染节点时返回只读观察入口。 |
| `void addInteractionListener(VoidCallback listener)` | 订阅 interaction 中任一状态位的变化。 |
| `void removeInteractionListener(VoidCallback listener)` | 停止监听此渲染节点的交互状态。 |

## DivStyleBinding {#divstylebinding}

将渲染阶段提交的单项样式安全地同步给 Widget，避免在布局过程中直接触发构建。 在 `DivRenderObserver.styleChanges` 回调中调用 `update`，由持有者在销毁时调用 `dispose`。

| 声明 | 说明 |
| --- | --- |
| `DivStyleBinding<T>()` | 创建 `DivStyleBinding`。 |
| `void dependOn(BuildContext context)` | 在 build 中登记依赖，仅当提交值发生变化时通知读者。 |
| `void update(T value)` | 提交最新的样式值，同一帧内的延迟通知会合并。 |
| `void dispose()` | 解除全部订阅。 |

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
