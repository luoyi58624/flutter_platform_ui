# 从一份 Style 读起

**入口只有 [StyleEngin](engin.dart)。** 想知道某个状态下会得到什么，先跟进 `resolveWith`，不用先读渲染、订阅或事件。对外从 [cores.dart](../../../cores.dart) 导入入口，从 [style.dart](../../../style.dart) 导入声明和结果。

| 要做的事 | 从哪里开始 | 可直接运行的用例 |
| --- | --- | --- |
| 自己绘制，只借用样式规则 | `StyleEngin.resolveWith` 或 `StyleEngin.resolve` | [一个 RenderBox 画三部分 Slider](../../../../test/src/cores/style/slider_test.dart) |
| 只接收输入 | 给已有的、可命中的 RenderBox 绑定 `EventEngin` | [真实按压、取消、空格键、销毁](../../../../test/src/cores/div/event/dispatcher_public_api_test.dart) |
| 已经拿到每一帧，交给盒子画 | `RenderDiv.resolved` → `applyStyle` | [普通 RenderProxyBox 宿主](../../../../test/src/cores/div/render/resolved_test.dart) |
| 需要声明、输入、动画和继承一起工作 | 用 `Div`，继续读 [组合层](../div/style/README.md) | [同批提交、遮挡、重入和订阅](../../../../test/src/cores/div/style/cascade/commit_test.dart) |

## 1. 算样式：环境从哪来

```dart
import 'package:core_widgets/cores.dart' show StyleEngin;
import 'package:core_widgets/style.dart' show Style;

void main() {
  const track = Style(
    width: '50%',
    height: 4,
    onHover: .new(height: 8),
    onDark: .new(bgColor: .new(0xff79d3ff)),
    onSelected: .new(width: 'auto'),
  );
  final value = StyleEngin.resolveWith(track, brightness: .dark, breakpointWidth: 640, hovered: true);
  assert(value.box.height?.pxPart == 8);
  assert(value.box.width?.percentPart == 50); // 50%，此处没有换成具体像素。
  final selected = StyleEngin.resolveWith(track, brightness: .dark, breakpointWidth: 640, selected: true);
  assert(selected.box.width == null);
}
```

有 Widget 时写 `StyleEngin.resolve(context, track, hovered: true)`。这里的 context 是必选的，只有声明树包含对应变体才订阅明暗或断点。无 Widget 时用显式入口，**明暗和断点宽度都要给**，不会静默关闭变体。两者都不自动找父盒；需要继承时显式传 `parent: 上一层的当前帧快照`。

解析不接管手势，不测量尺寸，也不保存状态。调用方只在输入变化时重新调用。拖动中若只有位置变化，无须重复解析。`disabled` 会抑制 hover 和按压的视觉位，不会替事件宿主取消手势。`focused` 包含 `focusWithin`，`focusVisible` 只在自身聚焦时有效。

### 只跟一条字段看

1. [engin.dart](engin.dart)：两个入口归一化环境与交互事实，都进入 [StyleSpec.resolve](spec.dart)。
2. [variants.dart](../../styles/style/variants.dart)：`StyleVariants` 记录声明树中可能命中的状态。先应用基础声明，再按层应用整条路径均成立的变体。同层从低到高：xs、sm、md、lg、xl、hover、tap、focusWithin、focus、focusVisible、selected、dark、disabled。断点是上界，能同时命中。选区颜色另按深度优先逐槽覆盖。
3. [field_spec.dart](field_spec.dart)：搜索 `TransitionField.width:`。这里集中描述如何从声明取值、写到结果、插值、继承和刷新。`null` 表示没有声明；`'auto'` 是写入操作，把之前的宽度清空。[Dimension](../../styles/style/dimension.dart) 保留比例，断点宽度不是它的布局参照。
4. [builder.dart](builder.dart) → [ResolvedStyle](../../styles/style/resolved.dart)：子级只借用可继承的文字、对齐、继承盒和变量。普通盒、文本段落局部字段、渲染选项、文本选项与选区贡献不能直接从父快照复制。完整相等与继承差异是两个问题。

### 什么时候能复用整份结果

只在四组继承输入仍是默认引用、没有待稳定的旧变量表，且同一个声明不带变量、变体、选区或时序时，才在已有的声明身份缓存里保存一份结果。局部宽高和背景不会阻止子节点继续使用默认继承输入。非默认父快照、状态结果、宿主和 context 不进入这个缓存。不同身份的等值声明不做全局去重。可对照[缓存边界测试](../../../../test/src/cores/style/spec_test.dart)。

## 2. 收输入：不创建样式

常规应用在绑定初始化时使用 `EventEngin.ensureInitialized()` 与 `EventEngin.root(child: ...)`。在已有命中目标上创建 `EventEngin(target, .new(onTap: ...))`，离树、重挂、销毁分别调用 `detach()`、`attach()`、`dispose()`。同一盒子只能有一个事件入口，别给已经由 Div 接管的盒子再绑一次。按压反馈接 `onTapChanged`（可见按压），不是拿原始指针 Down 当点击。焦点和键盘由宿主接入，详见 [事件入口](../div/event/README.md)。

## 3. 只渲染：不解析声明

```dart
import 'package:core_widgets/cores.dart' show RenderDiv;
import 'package:core_widgets/style.dart' show ResolvedStyle;
import 'package:flutter/rendering.dart';

void main() {
  const first = ResolvedStyle(box: .new(width: .pixels(48), height: .pixels(8)));
  final box = RenderDiv.resolved(first);
  final host = RenderProxyBox(box);
  box.applyStyle(const .new(box: .new(width: .pixels(48), height: .pixels(8), bgColor: .new(0xff0066cc))));
  // 宿主参与正常 Flutter 布局和绘制。永久销毁时先从父树摘下，再解除子关系。
  host.child = null;
  box.dispose();
  host.dispose();
}
```

`applyStyle` 也可以直接接收 `StyleEngin` 的返回值。快照就是调用方决定的这一帧；盒子只比较差异、执行布局和绘制，不找上游声明、不自动订阅输入或补间。等值不刷新；只换背景不重新布局。支持字符串和无需 Widget 的混排；装一个手工 RenderBox 子树请用 `add/remove`，不是 `child:`。Widget、WidgetSpan 和需要拆语义子树的场景用 Div。

在手工模式下，局部 MediaQuery、主题、FocusScope 不会自动生效。物理像素读取所属视图；文字优先使用显式 textOptions。环境变化时由宿主重新给值、请求相应刷新。离树可继续赋值，重挂使用最后的快照。声明模式 `RenderDiv(style: ...)` 与快照模式终身互斥，发布构建同样拒绝混用。
