# 独立解析和渲染

如果只是想知道「这份 `Style` 在选中时有多宽、是什么颜色」，从 [StyleEngin.resolve](./resolved#styleengin) 开始。它返回一份 [ResolvedStyle](./resolved#resolvedstyle)。谁监听输入、谁画出结果，由调用方决定。

## 一次计算，两个画法

点击下方任意一条色条。两条都会从 64 × 10 变成 128 × 14，再点一次恢复。上面用 Flutter 的 `SizedBox` 和 `ColoredBox`，下面用一个 `RenderDiv`。这个示例没有创建 `Div`，也没有把手势交给样式引擎。

<flutter-preview name="divEngines">

::: code-group

<<< @/../lib/examples/div/engines.dart#rule [声明]

<<< @/../lib/examples/div/engines.dart#resolve [解析一次]

<<< @/../lib/examples/div/engines.dart#render [独立渲染]

<<< @/../lib/examples/div/engines.dart [完整示例]

:::

</flutter-preview>

`selected` 是示例自己的状态。Flutter 的 `GestureDetector` 更新它，下一次构建才重新解析。若在自绘进度条中拖动滑块，只有位置变、样式输入没变，可以直接使用上一次的结果，不需要每次移动都重算。

## context 和显式环境怎么选？

- **正在构建 Widget**：用 `StyleEngin.resolve(context, style, selected: selected)`。`context` 必传。只有声明中存在对应变体（包括嵌套分支），才读取明暗或断点作用域。明暗优先读 `ThemeModeProvider`，没有时读 `MediaQuery`。
- **没有 Widget 树**：用 `resolveWith`，显式给出 `brightness` 和 `breakpointWidth`。没有「传个 null 就关闭所有环境变体」的模式。
- **需要继承**：两种入口都显式传 `parent: 父级当前帧的快照`，不会自动找祖先。父级文字、段落对齐、继承盒和变量可传给子级，父级宽度与本地绘制选项不下传。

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

## 把结果交给 RenderDiv {#render}

已有渲染树时，可以直接把 `RenderDiv.resolved(value)` 挂到普通 `RenderProxyBox` 下。上面的 `_Bar` 只是让 Flutter 的 Widget 生命周期代管这个节点。

- 下一帧对原节点调用 `applyStyle(next)`。等值重送不要求重新布局或绘制；只切换纯色背景只重绘。`committedResolvedStyle` 是已提交的快照，`size` 要等布局完成再读。
- 这是固定的输入模式。不要再设置 `style`、`event` 或自动继承源；反过来，声明模式的 `RenderDiv(style: ...)` 也不接收 `applyStyle`。手工节点需要调用方提供每一帧，不自动补间。
- 字符串可作为 `child`。手工管理一个 `RenderBox` 子树用 `add` / `remove`，不要和自绘内容混用。手工持有节点时，先从父树摘下再 `dispose`。

只想处理指针或键盘？看 [EventEngin 的独立 RenderBox 示例](../event/)。样式入口中的 `disabled` 会抑制悬停和按压外观，**不会替你取消真实手势**。需要自动联动事件、焦点、继承、动画或 Widget 子树时，直接使用 [Div](./)。
