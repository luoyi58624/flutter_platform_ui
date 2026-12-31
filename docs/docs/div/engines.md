# 独立解析和渲染

## 在 Div 里读当前帧与目标 {#element}

点击色带。箭头左边是当前宽度，右边是目标宽度；动画中再点可反向。

<flutter-preview name="divElement" expanded>

::: code-group

<<< @/../lib/examples/div/element.dart#usage [Usage]

<<< @/../lib/examples/div/element.dart#implementation [Implementation]

<<< @/../lib/examples/div/element.dart [Full example]

:::

</flutter-preview>

## 一个实例，两种画法

点击任意色条，让同一份计算结果同时更新 Flutter 组件和 `RenderDiv`。

<flutter-preview name="divEngines">

::: code-group

<<< @/../lib/examples/div/engines.dart#engine [Usage]

<<< @/../lib/examples/div/engines.dart#rule [Style]

<<< @/../lib/examples/div/engines.dart#resolve [Resolve]

<<< @/../lib/examples/div/engines.dart#render [Implementation]

<<< @/../lib/examples/div/engines.dart [Full example]

:::

</flutter-preview>

## 批量切换状态

```dart
final engine = StyleEngin(context, style, selected: true);
final first = engine.value;
engine.disabled = true; // Resolve now and keep the selection.
engine.setStates(selected: false, disabled: false, hovered: true);
final next = engine.value; // Resolve the batch once.
```

## 不依赖组件树的样式解析

显式传入亮度和断点宽度；百分比宽度仍由布局约束决定。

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

## 继承和覆盖变量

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

## 把结果交给 RenderDiv {#render}

复用同一个渲染对象，分别更新样式与文字。释放前先断开回调。

```dart
final engine = StyleEngin(context, style);
final box = RenderDiv.resolved(engine.value, child: 'Offline');
engine.onChanged = box.applyStyle; // Bind after passing the initial value.
engine.selected = true;
box.updateContent('Online');
// Unbind, detach from the parent, then dispose.
engine.onChanged = null;
box.dispose();
```

[让自定义 RenderBox 也能响应点击](../event/)
