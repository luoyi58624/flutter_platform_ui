# Div 视图

`Div` 是同时承载内容、盒模型、样式、输入和语义的渲染节点。一段文字、一个图标或一棵 Widget 子树都可以作为它的 `child`。只需要点击时给它传 `Event`；不必自己管理 [EventEngin](../event/)。

## 第一个 Div

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

const Div(
  style: Style(
    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    bgColor: Color(0xffddf5ed),
    color: Color(0xff105d50),
    fontWeight: FontWeight.w600,
  ),
  child: '连接成功',
);
```

`flutter_widgets.dart` 提供 `Widget`、`Color`、`EdgeInsets` 等 Flutter 基础类型，避开和本库同名的组件。如果还需要 Flutter 原版 `Semantics`、`TextPainter`、`BoxShadow`、`Transform` 等，请用 import 前缀区分。业务代码不需要导入 `lib/src`。

## 选中和按压

把鼠标移入按钮，按住后松开，再点一次。悬停和按压是临时状态；松手后还保留的颜色来自 `selected`。也可以用 Tab 聚焦，再按 Enter 或空格切换。

<flutter-preview name="divChoice">

<<< @/../lib/examples/div.dart#choice

</flutter-preview>

这里有三个容易混淆的入口：

- `Style.onTap` 是按压期间应用的样式；`Event.onTap` 是点击成立后才执行的函数。
- `Div.selected` 由调用者控制，点击不会自动改变它。`Style.onSelected` 描述为真时的外观。`Style.onSelection` 则是文档文字选区的样式。
- `disabled: true` 阻止输入和聚焦，结束自身及后代进行中的交互，应用 `Style.onDisabled`。它不会清空 `selected`；删掉 `event` 也不等于禁用。

## 构造参数

| 参数 | 默认值 | 用途 |
| --- | --- | --- |
| `Key? key` | `null` | 参与 Flutter 节点匹配，列表重排时用稳定的业务键。 |
| `Style? style` | `null` | 基础样式、变量、状态、断点和动画。见 [Style 字段表](./style)。 |
| `Event? event` | `null` | 声明需要的输入回调和识别选项。见 [EventEngin](../event/)。 |
| `Semantics? semantics` | `null` | 为辅助技术声明角色、状态、动作和树边界。见[语义](./usage#semantics)。 |
| `FocusNode? focusNode` | `null` | 提供外部焦点节点。持有者管理其生命周期，不要在 build 中反复创建。 |
| `bool autofocus` | `false` | 向最近的焦点作用域登记自动聚焦；不抢已有焦点，也不自动添加按钮语义。 |
| `bool disabled` | `false` | 控制禁用和禁用样式；读屏状态单独声明。 |
| `bool selected` | `false` | 受控选中状态，驱动 `onSelected`。 |
| `Object? child` | `null` | 空盒、普通值、行内混排、图标、Widget 或顶层通知源。 |

静态方法、可重写入口和最新构造签名见 [Div API](./api)。

## child 如何选择

| 传入的内容 | 结果 |
| --- | --- |
| `null` | 不创建子内容，仍可使用尺寸、背景和命中区域。 |
| 字符串、数字等普通值 | 按文本排版。`'mdi:home'` 是普通文字，不会解析成网络图标。 |
| `IconData` | 字体图标，使用 `iconSize` 和 `iconColor`。 |
| `Widget` | 按组件树承载。多行布局明确使用 `Column` 等容器。 |
| `InlineSpan` 或 `Iterable` | 行内混排，不等于垂直列表。 |
| `ValueListenable` | 订阅顶层来源并按上面的规则分派当前值。 |

```dart
const Div(
  child: ['同步进度：', Text('80%', style: Style(fontWeight: .bold))],
);
```

`Expanded`、`Flexible`、`Spacer` 交给 `Flex` 的直接槽，`Positioned` 交给匹配的 `Stack`。它们需要父布局提供的 ParentData，不能直接作为 `Div.child` 或行内数组元素。正确的层次是 `Row(children: [Expanded(child: Div(...))])`。

## 动态文本与继承变量

点击签到，数字改变时不调用 `setState`。外层声明 `accent`，内层用 `Builder` 的上下文读取，数字由独立的 `ValueNotifier` 驱动。

<flutter-preview name="divLive">

<<< @/../lib/examples/div.dart#live

</flutter-preview>

顶层通知源在字符串、数字等普通文本间变化时直接更新已有渲染对象；仍可能需要重新布局、绘制或更新语义。若变为 Widget、行内混排或富文本，框架需要协调子树，不能假设完全跳过构建。

`Div` 不会递归监听数组里的 notifier。替换来源时会取消旧订阅，离树暂停、挂回时读取最新值，卸载后移除监听。**来源仍归创建者所有**，记得释放。

## 接下来

- [尺寸、状态与语义](./usage)：为什么设置宽高后子组件没有撑满？怎样读取样式和切换主题？
- [样式](./style) · [绘制](./paint) · [动效](./motion)：逐项查看类型、构造参数和默认值。
- [渲染与文本](./render) · [样式解析结果](./resolved)：为自绘组件读取已提交的样式，或接入文本解析。
- [EventEngin 接入](../event/)：让独立 `RenderBox` 接收输入，或了解 `Div` 背后的派发过程。
