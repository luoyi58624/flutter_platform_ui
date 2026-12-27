<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# Div API

```dart
import 'package:core_widgets/cores.dart';
```

先看 [Div 用法](./)。`key` 是 Flutter 的节点标识，其他参数按下表配置。`Style` 见[样式声明](./style)，`event` 见[事件引擎](../event/)。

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
| `static StyleContext of(BuildContext context)` | 将 `context` 视为只读样式上下文，调用本身不订阅、不创建包装对象。 仅调试模式检查祖先是否存在 `Div`。读取状态或变量时才订阅对应变化。 |
| `static StyleContext? maybeOf(BuildContext context)` | `of` 的可空版本：context 之上没有 `Div` 时返回 null。 |
| `RenderObjectElement createElement()` | 为此声明创建管理内容和依赖的 Element。 |
| `RenderDiv createRenderObject(BuildContext context)` | 创建渲染盒并绑定当前 Element。 |
| `void updateRenderObject(BuildContext context, RenderDiv renderObject)` | 把新的声明同步到现有渲染盒。 |

## StyleContext {#stylecontext}

只读样式视图，按读取的状态与变量订阅变化。 直接构造不检查祖先是否存在 Div；需要判空时使用 `Div.maybeOf(context)`。 运行时仍是原 `BuildContext`，不分配包装对象，也不缓存可能随换父改变的宿主。 请通过 `StyleContext` 静态类型访问成员，而不是通过 `dynamic` 调用。

| 声明 | 说明 |
| --- | --- |
| `StyleContext(BuildContext _context)` | 创建 `StyleContext`。 |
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
| `T? getVar<T extends Object>(Object key)` | 读取祖先样式合并变体后的变量并订阅该键，未定义时返回 null。 性能对比： * `InheritedWidget` 约 70–81 ns/次； * `getVar` 约 91–99 ns/次； |

## InheritedVars {#inheritedvars}

级联继承的不可变变量快照。无声明借用原表，行级单键与宽表小覆盖可共享基表。

| 声明 | 说明 |
| --- | --- |
| `const InheritedVars([Map<Object, Object> map = const {}])` | 创建变量表，调用方保证传入后不再修改。 |
| `static const InheritedVars empty` | 根节点与无声明子树共享的空表。 |
| `final Map<Object, Object> map` | 按键合并后的有效变量，只读；不保证是可写的普通 Map。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `InheritedVars merge(Map<Object, Object>? local)` | 合并当前层声明，无声明或所有键值已存在时直接借用当前表。 |
| `InheritedVars stabilize(InheritedVars previous)` | 重新合并后若值不变，保留旧实例以截断后代传播。 |
| `bool ==(Object other)` | 比较是否相等。 |
