# 从一份 Style 读起

**入口是 [StyleEngin](engin.dart)。** 看一次解析从 `resolve` / `resolveWith` 进去，看交互更新从 `setStates` → `_commit` 进去。两条路在文件内的 `evaluate` 汇合；不必先读渲染、订阅或事件。对外从 [cores.dart](../../../../../cores.dart) 导入入口，从 [style.dart](../../../../../style.dart) 导入声明和结果。

跟进 `evaluate` 时，在本目录内读 [声明与缓存](spec.dart) → [字段写入](field_spec.dart) → [组装结果](builder.dart)。[上层索引](../index.dart)只从这里导出 `StyleEngin`。[字段掩码](bit_mask.dart)和[变量快照](inherited_vars.dart)是内部实现。

| 要做的事 | 从哪里开始 | 可直接运行的用例 |
| --- | --- | --- |
| 自己绘制，只借用样式规则 | `StyleEngin.resolveWith` 或 `StyleEngin.resolve` | [一个 RenderBox 画三部分 Slider](../../../../../../test/src/cores/div/style/engin/slider_test.dart) |
| 需要跨多次交互保留状态 | `StyleEngin(context, style)` → `value`、`setStates`、`update` | [独立实例、父子连接、重入](../../../../../../test/src/cores/div/style/engin/instance_test.dart) |
| 只接收输入 | 给已有的、可命中的 RenderBox 绑定 `EventEngin` | [真实按压、取消、空格键、销毁](../../../../../../test/src/cores/div/event/dispatcher_public_api_test.dart) |
| 已经拿到每一帧，交给盒子画 | `RenderDiv.resolved` → `applyStyle` | [普通 RenderProxyBox 宿主](../../../../../../test/src/cores/div/render/resolved_test.dart) |
| 自己连接三者，不创建 Div | 在父盒子的构造器中连接按压事实和样式输出 | [独立入口与完整释放](../../../../../../../../example/lib/main_engines.dart) |
| 需要声明、输入、动画和继承一起工作 | 用 `Div`，继续读 [组合层](../README.md) | [同批提交、遮挡、重入和订阅](../../../../../../test/src/cores/div/style/internal/cascade/commit_test.dart) |

`Style.vars` 声明本层变量，`ResolvedStyle.vars` 读取合并后的只读表。手写结果传入完整表，`copyWith(vars: ...)` 也是整表替换，不执行级联：

```dart
const parent = ResolvedStyle(vars: {#gap: 8, #size: 16});
final result = StyleEngin.resolveWith(
  const .new(onSelected: .new(vars: {#gap: 12})),
  brightness: .light,
  breakpointWidth: 800,
  parent: parent,
  selected: true,
);
assert(result.vars[#gap] == 12 && result.vars[#size] == 16);
```

不要修改传入的表、键和值。读取 `result.vars` 不会订阅变化；在 Div 后代构建时按键订阅，用 `Div.of(context).getVar<int>(#gap)`。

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

### 持续更新：只在需要时创建实例

```dart
final engine = StyleEngin(context, track, selected: true);
final box = RenderDiv.resolved(engine.value);
engine.onChanged = box.applyStyle;

engine.disabled = true;
engine.setStates(disabled: false, selected: false, hovered: true);
// 以下在可以读取环境的阶段调用。省略 parent 回到根，没传的交互状态保留。
engine.update(context, nextTrack);

engine.onChanged = null; // 移除连接。手工创建的盒子由所有者离树后销毁。
```

引擎只保存声明、父快照、状态位和结果，不持有 context。`update` 按新声明重读环境，事件回调可以仅改 `selected` / `disabled`、调用 `setStates`，或通过 `parent` 推送父级当前帧。只读 `value` 没有副作用。禁用清除悬停和按压外观，但不替事件宿主取消手势。自身聚焦隐含 `focusWithin`，失焦同时清空 `focusVisible`。

`_commit` 先验证并求值，再发布。只有结果变化时才同步通知；回调内的写入合并为下一轮。状态位即便暂时未命中变体也会保存，因而先悬停、再选中仍能命中 `onSelected.onHover`。如果只需要上面的一次性入口，或已有自己的状态存储，就不用创建实例。`Div` 也不会给每个节点额外创建一份。

### 只跟一条字段看

1. [engin.dart](engin.dart)：`StyleEngin.evaluate` 读父级继承值，写入基础声明及命中的变体，稳定变量表后返回目标。它不依赖某个实例：单次解析直接给出输入，持续更新由 `_commit` 提供输入，Div 由 [`DivElement._evaluate`](../../element/style.dart) 提供输入。[StyleSpec](spec.dart) 只负责单层声明的读取、掩码和缓存。
2. [variants.dart](../../../../styles/style/variants.dart)：`StyleVariants` 记录声明树中可能命中的状态。先应用基础声明，再按层应用整条路径均成立的变体。同层从低到高：xs、sm、md、lg、xl、hover、tap、focusWithin、focus、focusVisible、selected、dark、disabled。断点是上界，能同时命中。选区颜色另按深度优先逐槽覆盖。
3. [spec.dart](spec.dart)：从 `_readDefaults` 跟进 `Style(width: 48, height: 8)`。首次在默认继承下求静态声明时，`_read` 仍检查其他字段；仅宽高和底色可直接构造不可变盒，不分配字段表或可变盒缓冲区。若还有其他属性，宽高和底色写入同一个构建器。声明用作变体时，跟进 [field_spec.dart](field_spec.dart) 的 `.width =>`，`write` 逐字段覆盖，`read` 从结果取值。`null` 表示没有声明；`'auto'` 是写入操作，把之前的宽度清空。[Dimension](../../../../styles/style/dimension.dart) 保留比例，断点宽度不是它的布局参照。继承和刷新看[字段定义](../../../../styles/style/transition.dart)上的标记。
4. [builder.dart](builder.dart) → [ResolvedStyle](../../../../styles/style/resolved.dart)：子级只借用可继承的文字、对齐、继承盒和变量。普通盒、文本段落局部字段、渲染选项、文本选项与选区贡献不能直接从父快照复制。完整相等与继承差异是两个问题。

### 什么时候能复用整份结果

`StyleSpec.of` 通过 `Expando` 按声明身份取到缓存，不代表已经有了字段表。看 `evaluate` 的 `direct` 分支：默认继承下，首次解析没有变量、变体、时序、选区和本地配置（`options`、`textOptions`、`userSelect`）的样式，且没有旧变量需要稳定时，走 `_readDefaults`。只含宽高或底色的声明直接返回 `ResolvedStyle`，其他声明由 `field.write` 写入构建器。后来若把它用作变体，才通过 `declarations` 保留非空的 `(字段, 值)` 列表。非默认继承、继承掩码、入场和关键帧等需要该表时也复用这个入口。

`Div()` 和 `Div(style: Style())` 在根默认输入下都提交 `ResolvedStyle.initial`，不需要构建器。后者即使每行分别新建声明也成立。有本地选项、选区、非默认继承值时不走此分支。是否已经提交由渲染器单独记录，所以空盒后来改宽高仍会触发布局。

同一静态声明（没有变量、变体、选区或时序）有两档复用，两者都随声明身份回收：

- **整份结果**：文字、对齐、继承盒和变量来自默认输入，且没有待稳定的旧变量表。父级只设置了自己的宽高和背景时，子级仍符合条件。
- **只复用本地盒**：父级有自己的字号、方向、变量等。`ResolvedBox` 从不继承，尺寸和装饰可以共享，其他组照常求值。缓存过的声明若被用作变体，仍要逐字段覆盖，不能拿整盒替换基础层。

非默认父快照、状态结果、宿主和 context 不进入缓存。不同身份的等值声明不做全局去重。可对照[缓存边界测试](../../../../../../test/src/cores/div/style/engin/spec_test.dart)。

## 2. 收输入：不创建样式

常规应用在绑定初始化时使用 `EventEngin.ensureInitialized()` 与 `EventEngin.root(child: ...)`。在已有命中目标上创建 `EventEngin(target, .new(onTap: ...))`，离树、重挂、销毁分别调用 `detach()`、`attach()`、`dispose()`。同一盒子只能有一个事件入口，别给已经由 Div 接管的盒子再绑一次。按压反馈接 `onTapChanged`（可见按压），不是拿原始指针 Down 当点击。焦点和键盘由宿主接入，详见 [事件入口](../../event/README.md)。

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

在手工模式下，局部 MediaQuery、主题、FocusScope 不会自动生效。物理像素读取所属视图；文字优先使用显式 textOptions。环境变化时由宿主重新给值、请求相应刷新。离树可继续赋值，重挂使用最后的快照。渲染对象只有快照入口。需要自动继承和补间时把声明交给 [DivElement](../../element/README.md)，组件持有的盒子不能被外部改写帧或内容。
