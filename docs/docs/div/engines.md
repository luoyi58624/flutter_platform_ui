# 独立解析和渲染

如果只算一次，用 `StyleEngin.resolve(context, style, selected: true)`。要持续改变选中、禁用或按压状态，就保留一个 [StyleEngin](./resolved#styleengin) 实例。两种方式得到的都是 [ResolvedStyle](./resolved#resolvedstyle)，不要求创建 `Div`。

| 已有的输入 | 用什么 | 得到什么 |
| --- | --- | --- |
| 正在使用 `Div` | [`Div.of(context).element`](#element) | 本节点的目标、当前帧、交互与实际盒子 |
| 一份 `Style` | `StyleEngin.resolve` / `resolveWith`，或一个可更新的 [StyleEngin](./resolved#styleengin) | 目标快照，不做布局 |
| 一份 `ResolvedStyle` | [`RenderDiv.resolved`](#render) | 可以独立挂入渲染树的盒子 |
| 一只需要交互的 `RenderBox` | [EventEngin](../event/) | 输入事件和反馈，不解析样式 |

## 在 Div 里读当前帧与目标 {#element}

点一下色带。箭头左边是正在显示的宽度，右边是这次点击要到达的宽度。再次点击可以在中途反向。例子中的宽度都是固定逻辑像素，动画过程中复用同一节点和同一只盒子。

<flutter-preview name="divElement" expanded>

::: code-group

<<< @/../lib/examples/div/element.dart#read [读取节点]

<<< @/../lib/examples/div/element.dart [完整示例]

:::

</flutter-preview>

**拿到哪个节点？** `Div.of(context).element` 是这个 context **上方**最近的逻辑 Div，因此例子在 `child` 中使用 `Builder`。没有祖先时可用 `Div.maybeOf(context)?.element`。如果手里已经有某个 Div 的 `GlobalKey`，从 `key.currentContext` 判断是否为 `DivElement` 就能取自身；不要对它再调用 `Div.of`。命中测试返回的是渲染对象，可用 `DivElement.from(entry.target)` 反查，手工盒子返回 `null`。

**读取还是订阅？**

- 事件回调里直接读 `node.pressed`、`node.focused`、`node.currentStyle`，不会因此登记构建依赖。不要跨卸载保留节点。
- `build` 中希望跟随状态或某个变量刷新，用 `Div.of(context).hasTap`、`isSelected` 或 `getVar<int>(#gap)`。只想跟踪当前帧用 `node.styleChanges`。只关心交互时配对使用 `addInteractionListener` 和 `removeInteractionListener`。
- `targetStyle` 是应用变体后的目标，`currentStyle` 是交给渲染和后代继承的当前帧。布局完成后，`node.renderObject.boxSize` 才是真实盒尺寸，不包含 margin。样式回调发生在布局之前，不要把此时的旧尺寸当成新尺寸。
- 用 `Div(style: …, event: …, selected: …, disabled: …)` 更新组件。不要对组件持有的盒子调用 `applyStyle` 或 `updateContent`；这两个入口属于手工渲染。

## 一个实例，两种画法

点击下方任意一条色条。两条都会从 64 × 10 变成 128 × 14，再点一次恢复。上面用 Flutter 的 `SizedBox` 和 `PhysicalModel`，下面用一个 `RenderDiv`。色条和文字均不需要 `Div` 组件，预览宿主只负责接入事件。

<flutter-preview name="divEngines">

::: code-group

<<< @/../lib/examples/div/engines.dart#rule [声明]

<<< @/../lib/examples/div/engines.dart#engine [创建与更新]

<<< @/../lib/examples/div/engines.dart#resolve [读取当前值]

<<< @/../lib/examples/div/engines.dart#render [独立渲染]

<<< @/../lib/examples/div/engines.dart [完整示例]

:::

</flutter-preview>

点击时，[`InputBox`](../event/) 把命中交给 `EventEngin`，回调只改 `engine.selected`。引擎当场算好新值，`onChanged` 直接交给原来的 `RenderDiv`。下一帧 Flutter 构建色条时读取 `engine.value`，不会再算一遍。这里的 `setState` 是为了更新 Flutter 色条、标签和语义。

## 只用样式，不创建渲染对象

```dart
final engine = StyleEngin(context, style, selected: true);
final first = engine.value;
engine.disabled = true; // 同步计算，选中状态保留。
engine.setStates(selected: false, disabled: false, hovered: true);
final next = engine.value; // 这一批改动最多求值一次。
```

- **交互**：用 `selected`、`disabled` 或 `setStates`。未给出的状态保持不变。禁用会清空并拒收悬停和按压，重新启用要等新输入。仅位置变化的拖动无需改样式。
- **换声明或环境**：在 `build` 或 `didChangeDependencies` 中调用 `engine.update(context, newStyle, parent: parentValue)`。即使 context 和声明仍是原对象，也要让引擎读到新的主题和断点。省略 `parent` 表示根，省略的交互状态保留。
- **只换父值**：写 `engine.parent = parentValue` 即可继承父级当前帧；写 `null` 断开。不需要重新读环境。
- **输出**：`onChanged` 是单个回调，注册时不回放。结果不变不通知。回调内的连续修改合并到下一轮；不要双向互连。解除连接时写 `engine.onChanged = null`。

## context 和显式环境怎么选？

- **正在构建 Widget**：用 `StyleEngin.resolve(context, style, selected: selected)`。`context` 必传。只有声明中存在对应变体（包括嵌套分支），才读取明暗或断点作用域。明暗优先读 `ThemeModeProvider`，没有时读 `MediaQuery`。
- **没有 Widget 树**：用 `resolveWith`，显式给出 `brightness` 和 `breakpointWidth`。没有「传个 null 就关闭所有环境变体」的模式。
- **需要继承**：显式传 `parent: 父级当前帧的快照`，不会自动找祖先。父级文字、段落对齐、继承盒和变量可传给子级，父级宽度与本地绘制选项不下传。

```dart
import 'dart:ui' show Color;
import 'package:core_widgets/cores.dart' show StyleEngin;
import 'package:core_widgets/style.dart' show Style;

void main() {
  const rule = Style(
    width: '50%',
    onDark: .new(bgColor: .new(0xff213454)),
    onSelected: .new(width: 'auto'),
  );
  final idle = StyleEngin.resolveWith(rule, brightness: .dark, breakpointWidth: 640);
  final active = StyleEngin.resolveWith(rule, brightness: .dark, breakpointWidth: 640, selected: true);
  assert(idle.box.bgColor == const Color(0xff213454));
  assert(idle.box.width!.percentPart == 50);
  assert(active.box.width == null);
}
```

`640` 只用于判定断点，不是百分比的参照。假如布局提供 160 个逻辑像素，`50%` 的宽度是 80。`'auto'` 清掉此前的宽度，真实宽度改由内容和约束决定；在变体中省略宽度则保留原值。

## 声明变量和读取结果

`Style.vars` 只声明这一层的值；`ResolvedStyle.vars` 是继承父级、应用本层声明和命中变体后的只读表。手动构造快照时直接传入 Map：

```dart
const parent = ResolvedStyle(vars: {#gap: 8, #size: 16});
final child = StyleEngin.resolveWith(
  const .new(onSelected: .new(vars: {#gap: 12})),
  parent: parent,
  brightness: .light,
  breakpointWidth: 800,
  selected: true,
);
assert(child.vars[#gap] == 12 && child.vars[#size] == 16);
```

`child.copyWith(vars: {#gap: 4})` 替换整张表，结果不再含 `#size`。不要修改传入的表、键和值。读取快照不会建立订阅；在 Div 后代的构建过程中需要随值更新时，用 `Div.of(context).getVar<int>(#gap)`。

## 把结果交给 RenderDiv {#render}

已有渲染树时，可以直接把 `RenderDiv.resolved(value)` 挂到普通 `RenderProxyBox` 下。色条示例中的 `_Bar` 只是让 Flutter 的 Widget 生命周期代管这个节点。

- 下一帧对原节点调用 `applyStyle(next)`。等值重送不要求重新布局或绘制；只切换纯色背景只重绘。`committedResolvedStyle` 是已提交的快照，`size` 要等布局完成再读。
- 盒子不接收 `Style` 和 `Event`，也不因挂到另一个盒子下而自动继承。需要继承时，在求值阶段显式传入 `parent`。过渡和关键帧由调用方提供每一帧。
- 字符串可作为 `child`，换字用 `updateContent`。手工管理一个 `RenderBox` 子树用 `add` / `remove`，不要和自绘内容混用。需要 `WidgetSpan` 或子组件时请用 `Div`。

```dart
final engine = StyleEngin(context, style);
final box = RenderDiv.resolved(engine.value, child: '离线');
engine.onChanged = box.applyStyle; // 绑定不回放初值，因此先传 engine.value。
engine.selected = true;
box.updateContent('在线');
// 手工管理的盒子：先解绑，若已挂入树则先由父级移除，最后自行释放。
engine.onChanged = null;
box.dispose();
```

只想处理指针或键盘？看 [EventEngin 的独立 RenderBox 示例](../event/)。样式入口中的 `disabled` 会抑制悬停和按压外观，**不会替你取消真实手势**。需要自动联动事件、焦点、继承、动画或 Widget 子树时，直接使用 [Div](./)。

## 不用 Div，自己连起来

在仓库的 `example` 目录运行 `flutter run -t lib/main_engines.dart`。按住时按钮变淡，松开时切换选中状态，取消不会选中。这里有两条独立的连接：

1. 父 `RenderProxyBox` 接收事件。`onTapChanged` 只推送按压反馈，业务 `onTap` 才切换 `selected`。
2. 子 `RenderDiv` 只收当前帧的结果。`onChanged` 直接更新这只盒子，文字内容另由宿主更新。

::: code-group

<<< @/../../example/lib/main_engines.dart#connect [连接]

<<< @/../../example/lib/main_engines.dart [含挂载和释放的完整入口]

:::

此例单独启动，因为 `EventEngin.root` 会接管整个 view 的原始指针，不是局部组件开关。只用样式或渲染时不需要事件根。
