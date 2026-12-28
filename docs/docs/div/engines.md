# 独立解析和渲染

如果只算一次，用 `StyleEngin.resolve(context, style, selected: true)`。要持续改变选中、禁用或按压状态，就保留一个 [StyleEngin](./resolved#styleengin) 实例。两种方式得到的都是 [ResolvedStyle](./resolved#resolvedstyle)，不要求创建 `Div`。

## 一个实例，两种画法

点击下方任意一条色条。两条都会从 64 × 10 变成 128 × 14，再点一次恢复。上面用 Flutter 的 `SizedBox` 和 `ColoredBox`，下面用一个 `RenderDiv`。这个示例没有创建 `Div`，也没有把手势交给样式引擎。

<flutter-preview name="divEngines">

::: code-group

<<< @/../lib/examples/div/engines.dart#rule [声明]

<<< @/../lib/examples/div/engines.dart#engine [创建与更新]

<<< @/../lib/examples/div/engines.dart#resolve [读取当前值]

<<< @/../lib/examples/div/engines.dart#render [独立渲染]

<<< @/../lib/examples/div/engines.dart [完整示例]

:::

</flutter-preview>

点击时，`GestureDetector` 只改 `engine.selected`。引擎当场算好新值，`onChanged` 直接交给原来的 `RenderDiv`。下一帧 Flutter 构建色条时读取 `engine.value`，不会再算一遍。这里的 `setState` 是为了更新 Flutter 色条、标签和语义。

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

已有渲染树时，可以直接把 `RenderDiv.resolved(value)` 挂到普通 `RenderProxyBox` 下。上面的 `_Bar` 只是让 Flutter 的 Widget 生命周期代管这个节点。

- 下一帧对原节点调用 `applyStyle(next)`。等值重送不要求重新布局或绘制；只切换纯色背景只重绘。`committedResolvedStyle` 是已提交的快照，`size` 要等布局完成再读。
- 这是固定的输入模式。不要再设置 `style`、`event` 或自动继承源；反过来，声明模式的 `RenderDiv(style: ...)` 也不接收 `applyStyle`。手工节点需要调用方提供每一帧，不自动补间。
- 字符串可作为 `child`。手工管理一个 `RenderBox` 子树用 `add` / `remove`，不要和自绘内容混用。手工持有节点时，先从父树摘下再 `dispose`。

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
