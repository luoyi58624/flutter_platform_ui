<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# Div API

```dart
import 'package:core_widgets/cores.dart';
```

组件配置看 [Div](#div)，读取挂载节点看 [DivElement](#divelement)，按状态或变量重建看 [StyleContext](#stylecontext)。[当前帧与目标示例](./engines#element)。

## Div {#div}

Div：盒模型 + 样式 + 事件节点。 `Style.width` 和 `Style.height` 指定的是盒子自身的尺寸，默认只限制子组件的最大尺寸， 不会像 `SizedBox` 一样强制子组件撑满。没有自然尺寸的 `CustomPaint` 需要显式设置 `CustomPaint.size`，或在有界的内容区用 `SizedBox.expand` 包裹。

继承 `flutter.RenderObjectWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 Div 的完整长签名与默认参数
```dart
const Div({
  Key? key,
  Style? style,
  Event? event,
  Semantics? semantics,
  FocusNode? focusNode,
  bool autofocus = false,
  bool disabled = false,
  bool selected = false,
  Object? child,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Div(…)` | 创建单子视图，基础光标由 `event` 配置。 |
| `final Object? child` | 子内容。Widget 原样渲染；Iterable 默认走 rich inline；其他值渲染为文本。 传入 `ValueListenable` 时订阅其当前值；普通文本通知直接更新渲染层， 不重建本节点。Widget、富文本等结构型内容仍由 Element 协调子树； 独立图标与文字之间切换会重新同步缩放。只监听顶层来源，销毁由调用方负责。 不能把 Flutter `ParentDataWidget` 直接作为本节点的 child 或 Iterable 元素。`Positioned` 应直接放在配套的 `Stack` 中，`Expanded`、`Flexible`、 `Spacer` 则应放在 `Flex` 中。开发模式会对此类错误抛出断言。 |
| `final Style? style` | 基础样式与状态变体，非常用文本配置通过 `Style.textOptions` 声明。 |
| `final Event? event` | 事件配置（pointer / tap / longPress / drag / scale / keyboard / focus）。 显式事件配置、按压反馈和焦点相关变体按需启用事件派发器。 |
| `final Semantics? semantics` | 语义配置。用于向读屏等辅助技术暴露 label / role / state / action。 |
| `final FocusNode? focusNode` | 焦点节点，由调用方持有。自动聚焦、焦点样式或启用键盘激活的点击控件 按需创建内部节点。仅监听冒泡的按键不会添加遍历落点。 |
| `final bool autofocus` | 向最近的 `FocusScope` 登记自动聚焦，作用域已有焦点时不抢焦点。 每次挂载到作用域只登记一次；禁用期间不登记，恢复启用后再参与。 自动聚焦不会添加按钮语义。键盘点击需通过 `EventConfig.keyboardActivation` 声明。 |
| `final bool disabled` | 是否禁用，驱动 `Style.onDisabled`，并阻止指针交互与焦点获取。 进入禁用时取消自身及后代进行中的交互；不改变 `selected`。 |
| `final bool selected` | 是否选中，由调用方控制并驱动 `Style.onSelected` 样式。 |
| `Object? resolveContent(Object? child)` | **仅子类** · 子类可在顶层 `ValueListenable` 解包后，为内容添加语义或焦点边界。 默认保留原内容。此方法只参与子树构建，不处理普通文本的原地更新。 |
| `static StyleContext of(BuildContext context)` | 定位 `context` 上方最近的 `Div`，读取具体状态或变量时才登记订阅。 同一次构建中可复用返回值，避免反复查找祖先。没有祖先时请用 `maybeOf`。 |
| `static StyleContext? maybeOf(BuildContext context)` | `of` 的可空版本：context 之上没有 `Div` 时返回 null。 |
| `DivElement createElement()` | 创建负责求值、输入和订阅的节点；应用从已挂载的子树用 `Div.of(context).element` 访问。 |
| `RenderDiv createRenderObject(BuildContext context)` | 在节点中解析首帧，直接构造一个渲染盒，不在 attach 后补交声明。 |
| `void updateRenderObject(BuildContext context, RenderDiv renderObject)` | 在同一节点合并新的声明、环境和受控状态，再按需提交当前帧。 |

## DivElement {#divelement}

一个已挂载的 `Div`。从 `Div.of(context).element` 或自身 `GlobalKey.currentContext` 取得。 直接读取节点不登记构建依赖。需要随变量、正文或状态变化重建时， 在 build 中使用 `Div.of(context)` 的对应属性。不要跨卸载保存节点。

继承 `flutter.RenderObjectElement` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `DivElement(Div widget)` | 由 `Div.createElement` 创建。应用通常直接访问树上的实例。 |
| `Div get widget` | 当前生效的视图声明，包含外部传入的 style、event 和受控状态。 |
| `RenderDiv get renderObject` | 读取尺寸、坐标和渲染几何。该盒子的帧写入由本节点负责。 |

### 当前帧与目标

| 声明 | 说明 |
| --- | --- |
| `ResolvedStyle get currentStyle` | 当前帧，也是后代实际继承的快照，不是布局后的尺寸。 |
| `ResolvedStyle get targetStyle` | 过渡、关键帧之前的级联目标。普通静态节点只保留一份快照。 |
| `Listenable get styleChanges` | 在样式帧改变后通知，适合自绘或编辑器。仅读取 `currentStyle` 不创建监听器。 |

### 焦点与交互

| 声明 | 说明 |
| --- | --- |
| `FocusNode? get focusNode` | 当前节点实际挂接的焦点；读取不会创建焦点。 |
| `bool get selected` | 视图受控状态。禁用不会取消选中。 |
| `bool get disabled` | 是否阻止指针与焦点输入。 |
| `bool get hovered` | 已跟踪的指针是否位于盒内。读取本身不启动悬停跟踪。 |
| `bool get pressed` | 是否正在显示按压反馈，含键盘激活和视觉保持期。 |
| `bool get focused` | 当前节点是否为主焦点。 |
| `bool get focusWithin` | 当前节点或后代是否拥有焦点。 |
| `bool get focusVisible` | 是否显示键盘焦点指示。 |

### 派生内容与框架生命周期

| 声明 | 说明 |
| --- | --- |
| `Style? get widgetStyle` | **仅子类** · 派生内容可在构建阶段合并环境与声明，例如 Icon 的尺寸和方向。 |
| `static DivElement? from(Object? target)` | 从命中对象取得对应节点。手工 RenderDiv、非 Div 目标和已释放的盒子返回 null。 |
| `void addInteractionListener(VoidCallback listener)` | 订阅节点的交互状态变化。只在需要时接入悬停、按压等反馈。 |
| `void removeInteractionListener(VoidCallback listener)` | 可以晚于节点释放调用，退订不会创建状态源。 |
| `Object? resolveContent(Object? child)` | **仅子类** · 派生内容在顶层监听值解包后转换内容；普通标量的原地更新不经过这里。 |
| `void mount(Element? parent, Object? newSlot)` | 先在创建渲染对象时计算首帧，再按声明接入输入、焦点和子内容。 |
| `void update(Div newWidget)` | 复用节点和渲染盒，合并声明变化后同步子内容与焦点。 |
| `void performRebuild()` | 环境或内容来源变化时刷新，能原地更新的文本不会进入这里。 |
| `void didChangeDependencies()` | 环境依赖变化后重新确认焦点所属的作用域。 |
| `void deactivate()` | 离树时断开父边、停表并撤下订阅，可通过 GlobalKey 再挂载。 |
| `void activate()` | 重新进入树时读取新父级和环境，不重播入场动画。 |
| `void unmount()` | 永久释放输入、时间线、焦点与订阅。外部提供的焦点和内容来源仍归调用方。 |
| `void markContentNeedsBuild()` | **仅子类** · 让派生内容在下一次构建时重新同步载荷，例如图片就绪或缩放改变。 |
| `void insertRenderObjectChild(RenderObject child, Object? slot)` | 由 Flutter 插入普通子盒，或按行内占位的顺序插入子项。 |
| `void moveRenderObjectChild(RenderObject child, Object? oldSlot, Object? newSlot)` | 行内子项重排时移动已有的盒子，不重复挂载。 |
| `void removeRenderObjectChild(RenderObject child, Object? slot)` | 移除框架管理的渲染子项。 |
| `void visitChildren(ElementVisitor visitor)` | 访问当前内容所用的组件子树；空盒没有子节点。 |
| `void forgetChild(Element child)` | 当 Flutter 将子树移交给新父级时清空本节点的插槽。 |

## StyleContext {#stylecontext}

当前读者与最近的 `Div` 之间的只读样式视图。 只定位一次祖先，不缓存样式值。每次构建时重新获取，不要跨换父或卸载保存。

| 声明 | 说明 |
| --- | --- |
| `StyleContext(BuildContext context)` | 允许没有 `Div` 祖先。需要判空时优先使用 `Div.maybeOf`。 |
| `DivElement get element` | 最近的逻辑 Div 节点，不订阅变化。不要在异步操作后沿用已卸载的节点。 需要容许没有祖先的情况时使用 Div.maybeOf(context)?.element。 |
| `bool get isDark` | 当前主题是否为暗色，读取时订阅最近的主题模式，未指定时跟随平台。 |
| `TextStyle get textStyle` | 读取级联后的正文样式，并订阅文字样式的变化。 |
| `TextStyle get selectionStyle` | 选区颜色沿祖先逐项继承，未声明的颜色为 null。 |
| `bool get hasHover` | 鼠标是否悬停，读取时订阅 `Style.onHover` 对应的状态。 |
| `bool get hasTap` | 是否处于指针或键盘按压反馈状态，读取时订阅 `Style.onTap` 对应的状态。 |
| `bool get hasFocus` | 自身是否拥有焦点，读取时订阅 `Style.onFocus` 对应的状态。 |
| `bool get hasFocusWithin` | 自身或后代是否拥有焦点，读取时订阅 `Style.onFocusWithin` 对应的状态。 |
| `bool get hasFocusVisible` | 是否显示键盘导航焦点，读取时订阅 `Style.onFocusVisible` 对应的状态。 |
| `bool get isSelected` | 是否选中，读取并订阅 `Style.onSelected` 对应的状态位。 |
| `bool get isDisabled` | 是否禁用，读取时订阅 `Style.onDisabled` 对应的状态。 |
| `T? getVar<T extends Object>(Object key)` | 读取祖先样式合并变体后的变量并订阅该键，未定义时返回 null。 |

## DivContextExt {#divcontextext}

从构建上下文读取最近的 `Div`。

扩展于 `BuildContext`。

| 声明 | 说明 |
| --- | --- |
| `StyleContext get div` | 等同于 `Div.of(context)`。读取多项时用 `final div = context.div;` 复用一次查找。 |
