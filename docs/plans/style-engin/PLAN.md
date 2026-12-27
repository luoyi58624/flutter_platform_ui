# StyleEngin：先算样式，再决定怎么渲染

> 本文是历史提案。已实现的入口、示例和测试见[实施记录](README.md)。首版只有两个静态解析入口，不提供下文的可变实例。

**设计计划，未实施。** 以 `7b31313` 为源码基线。以下签名是提案，不是已发布 API。只把能用公共入口验证的独立使用方式算作解耦。

[行为与边界](contracts.md) · [首次挂载、性能与代码量](budget.md) · [已有 EventEngin 计划](../event-engin/PLAN.md)

**决策：StyleEngin 算目标值，Div 连接状态和时间，RenderDiv 消费当前帧的值。** 动画不运行时，目标值就是当前帧的值，同一引用到底。StyleEngin 不接收 RenderBox、Event、DivElement 或一组模拟 RenderBox 的 Host 方法。RenderDiv 也不拿到一份 Style 再把同一结果算第二遍。

## 从三个调用方倒推

| 我想做什么 | 必须能做到 | 不该为此付出的成本 |
|---|---|---|
| 自己的 RenderBox 处理 Event | 沿用 `EventEngin(box, event)`，真实命中、派发、取消、释放 | 创建 Div、Style、样式状态源或动画时钟 |
| 自己的控件解析 Style | 给定环境、声明、可选的继承输入和外部状态，直接得到能用的样式 | 造 RenderBox、注册事件根、伪造 DivElement 或让引擎负责标脏 |
| 自己的 RenderObject 使用盒子 | 按 Flutter 子节点协议持有 RenderDiv，喂已算好的样式，实测布局、绘制和命中 | 递交原始声明、二次解析、装配事件或绑定 DivElement |

正常写 `Div(style: ..., event: ..., child: ...)` 仍是第四条组合路径。三个独立示例都要能删掉另两种对象的创建和接线后单独运行；不能只把旧逻辑搬进三个目录。

**建议先卡三条红线**：只增一个公开类；首挂常规盒不分配独立引擎；Profile 首挂 UI P50 的固定宽高、纯色、单行文字分别不超过对应官方对照的 1.35、1.30、1.20 倍。还要过 P95、内存和旧版回归检查。以上是[提案门槛](budget.md)，尚未达标验证。

## 先看怎么用

沿用 [cores.dart](../../../packages/core_widgets/lib/cores.dart) 导出引擎和 RenderDiv，[style.dart](../../../packages/core_widgets/lib/style.dart) 导出声明和结果，[event.dart](../../../packages/core_widgets/lib/event.dart) 导出事件配置。下面按场景取用，不需要导入 `src`。

### 1. 一次解析，不创建引擎实例

```dart
// 在 build、createRenderObject 或 updateRenderObject 的有效依赖读取阶段调用。
const style = Style(
  width: 100,
  bgColor: Color(0xffeeeeee),
  onDark: Style(bgColor: Color(0xff202020)),
  onSelected: Style(width: 'auto'),
);
final value = StyleEngin.resolve(context, style, selected: selected, disabled: disabled);
final text = value.effectiveTextStyle();
final background = value.box.bgColor;
```

暗色且选中时，得到深色背景、`value.box.width == null`（自动宽度），不是一个预先算好的像素数。此时不需要存在任何实际被渲染的盒子。

`context` **必填但不保存**，只为声明过的明暗和断点读环境。相同 context、相同 const Style 在换主题后仍须读到新值。不会偷偷查最近的 Div；想继承就传 `parent: parentValue`，不传视作根。`StyleEngin.resolve(context, null, parent: p)` 表示没有本地声明，仍继承。返回的 `ResolvedStyle` 与传入的声明不同，也不是布局后的 Size。

完全没有 Element 时使用同一算法的显式入口，**不是**传一个可空的 context 并关掉环境变体：

```dart
final value = StyleEngin.resolveWith(
  style,
  brightness: Brightness.dark,
  breakpointWidth: 600,
  selected: true,
);
```

这两个环境参数在 `resolveWith` 都必填，另可传已有的 `BreakpointData`。宽度是**断点作用域的宽度**，不是本盒宽度或百分比参照。Widget 情形走上面的 context 入口，不需要手填环境。

### 2. 持续更新，状态从外面送进来

```dart
final engine = StyleEngin(context, style, selected: selected, disabled: disabled);
final box = RenderDiv.resolved(engine.value, child: '保存');
engine.onChanged = box.applyStyle;

// 以下是彼此独立的更新示例。
engine.selected = true;
engine.disabled = true;
engine.setStates(disabled: false, selected: true, hovered: true);
engine.update(context, newStyle, parent: parentValue, selected: selected, disabled: disabled);

// 调用方解绑自己的输出；手工创建的 box 由它的所有者在离树后释放。
engine.onChanged = null;
```

| 成员 | 约定 |
|---|---|
| `resolve` / `resolveWith` / 构造 | 三者共享可选 `parent` 和七个布尔输入：selected、disabled、hovered、pressed、focused、focusWithin、focusVisible，初始均 false。只存在一份级联实现。 |
| `ResolvedStyle get value` | 构造即有值。不计时、不布局，不会因读取而启动任何功能。 |
| `selected`、`disabled` 读写 | 单项修改同步生效，等值早退。连续改多项用下两种批量入口，不能指望两次赋值自动合并。 |
| `parent` 读写 | 父级动画或交互更新可直接推送新的 committed；null 显式断开继承。不需要在事件回调、布局或动画帧重新读 context。 |
| `setStates(...)` | 同一组可选布尔参数，只替换给出的位，一次计算、最多一次结果通知。未命中声明也保留事实，供下次换声明使用。 |
| `update(context, style, {parent, ...})` | 整体替换声明和父输入，省略 parent 表示根；未传的状态位保留。先按**新**声明重读依赖，再统一计算。没有裸 style setter，避免从无变体换成 onDark 时缺少环境。 |
| `ValueChanged<ResolvedStyle>? onChanged` | 一个输出槽，不在构造或注册时回放；先发布 value，结果真的变了才同步回调。不是状态总线。调用者负责解除连接；引擎不拥有长期订阅、Ticker 或渲染资源，不要求空壳 dispose。注意回调本身可能引用盒子，拆除时要置空。 |

在 State 中，首次读环境放在 `didChangeDependencies` 或 build，后续声明/依赖变动都在可读依赖的阶段调 update。**保留实例并不会自动重读环境**；在 build 内同步更新不要再用回调对当前 Element 调 setState。独立父子可把父级输出推给 `childEngine.parent`；这条单向连接由调用者维护，禁止成环。

**不要求每个 Div 都 new 一个 StyleEngin。** 高频静态节点直接用一次解析的同一内核。长期实例是给需要自行持有并推送状态的调用方，不是 Div 的强制中间层。

### 3. 只持有一个渲染子节点

```dart
// 也可以完全手写快照，示例不创建 Style、StyleEngin 或 EventEngin。
const badge = ResolvedStyle(
  box: ResolvedBox(width: Dimension.pixels(48), height: Dimension.pixels(24)),
);

// 由父宿主创建 RenderBadge(badge)，只知道 ResolvedStyle。
class RenderBadge extends RenderProxyBox {
  RenderBadge(ResolvedStyle value)
      : super(RenderDiv.resolved(value, child: 'A'));

  set appearance(ResolvedStyle value) {
    (child! as RenderDiv).applyStyle(value);
  }

  @override
  void dispose() {
    final owned = child;
    child = null;
    owned?.dispose();
    super.dispose();
  }
}
```

宿主可直接构造 `ResolvedStyle`，无需调用任一引擎。由父级正常接管 attach、layout、paint、hit test、detach；不用手动再 attach 一次。示例只管理自己创建的 child，不接管外部所有权。普通自定义 RenderBox 请遵守 adopt/drop、visitChildren、坐标和释放协议。

`RenderDiv.resolved(ResolvedStyle value, {Object? child, Semantics? semantics})` 是**固定输入模式**：后续只用 `applyStyle(ResolvedStyle)` 更新，复用已有 `committedResolvedStyle` 读取。父链换了也不自动覆盖值；事件不自动绑定。旧 `RenderDiv(style: Style(...), event: ...)` 是组合兼容模式，仍服务手工创建的既有宿主。两种模式终身互斥。给旧模式调用 applyStyle，或给独立模式写原始 style、event、变体状态，都应在发布版抛出 StateError，不能让两个来源竞争。

### 4. 只处理事件，或自己把两者连上

```dart
// 放在真正进入命中路径的自定义 RenderBox 中。
final input = EventEngin(this, event);
// 到此已经能独立处理 Event。下行只有希望联动按压样式时才接。
input.onTapChanged = (visible) => engine.setStates(pressed: visible);
```

不要在同一个盒子上同时使用旧 `RenderDiv(event: …)` 的自动绑定和手工 EventEngin。若独立盒还要交互，最简单是像上例把输入绑在自己的 RenderProxyBox 上，由它决定命中和转发；不要假设空白 RenderDiv 会自动拦下指针。透明监听需要有命中记录但允许后方继续命中。

单独使用看 [main_event.dart](../../../example/lib/main_event.dart) 和 [事件入口](../../../packages/core_widgets/lib/src/cores/event/README.md)：独立输入域须在 binding 前初始化、为相应 view 登记 root、让盒子进入命中表，随盒子 attach/detach/dispose。不能为了接样式强制全应用挂输入根：接管的 view 会改变原有 Flutter 指针派发，普通 Div 还要保留已有兼容路径。EventEngin 不需要样式；上例连线属于调用方，不是引擎之间的 import。只有按压反馈有这条线，hover、焦点、选中和禁用都不是从 onTap 推断。

## 先认清旧入口

**第一次断点只跟 `Style(width: 48, height: 8, bgColor: c)`**。沿 [createRenderObject](../../../packages/core_widgets/lib/src/cores/div/div.dart#L103) → [attach](../../../packages/core_widgets/lib/src/cores/div/render/div.dart#L1883) → [_reresolve](../../../packages/core_widgets/lib/src/cores/div/render/div.dart#L889) → [tick](../../../packages/core_widgets/lib/src/cores/div/style/cascade/tick.dart#L43) → [resolve](../../../packages/core_widgets/lib/src/cores/div/style/cascade/resolver.dart#L34) → [_commitResolved](../../../packages/core_widgets/lib/src/cores/div/render/div.dart#L952) 看一遍。第二遍只改颜色，核对宽高没变、没有二次布局。最后才加 onTap 或 transition。行号对应计划基线。

1. [Div.createRenderObject / updateRenderObject](../../../packages/core_widgets/lib/src/cores/div/div.dart) 读环境与逻辑父节点。[RenderDiv.attach](../../../packages/core_widgets/lib/src/cores/div/render/div.dart) 补物理父节点后首次计算。
2. [StyleSpec](../../../packages/core_widgets/lib/src/cores/div/style/cascade/spec.dart) 编译声明、排列变体 → [StyleResolver.resolve](../../../packages/core_widgets/lib/src/cores/div/style/cascade/resolver.dart) 得到目标 → [CascadeTick](../../../packages/core_widgets/lib/src/cores/div/style/cascade/tick.dart) 处理差异和动画 → RenderDiv 提交、传播和标脏。读源码不要从 700 行的字段表开始。
3. [EventEngin](../../../packages/core_widgets/lib/src/cores/event/engin.dart) 已有独立入口；当前还从 Div 样式目录引入调试计数器。[RenderDiv](../../../packages/core_widgets/lib/src/cores/div/render/div.dart) 在样式需要按压或焦点跟踪时也会建派发器。把 `event` 留空，不代表切断了这条联系。
4. [Style.resolveEnvironment](../../../packages/core_widgets/lib/src/styles/style/style.dart) 只返回合并后的声明，不能当最终样式。反过来，[ResolvedStyle](../../../packages/core_widgets/lib/src/styles/style/resolved.dart) 也还不是完整渲染输入：只改变本地 `textOptions.textBaseline` 就能让两个相等的旧快照画出不同的文字。

## 真正要断开的依赖

```text
环境（context 读取或显式值）+ 外部布尔状态 + Style + 父 committed
                          │
                          ▼
                  StyleEngin  ──→  ResolvedStyle（目标）
                                         │
独立使用：自己的绘制 / 任意控件  ←──────────┤
                                         ▼
组合使用：Element / 焦点 / EventEngin → Div 组合逻辑 → 可选过渡与关键帧
                                          │                    │
                                          └──── 本帧快照 ───────┘
                                                   ▼
                                      RenderDiv：布局、绘制、命中、语义
```

有三条反馈不能假装消失：输入改变的是**状态**，父节点传递的是**已提交的可继承值**，auto 动画需要的是**本次渲染测量**。前两条由组合方作为下一轮解析的输入，第三条只在渲染和动画之间传递。三者都不是让 StyleEngin 回调 RenderBox 的理由。

| 现有连接 | 拆分动作 |
|---|---|
| `Style → StyleResolver / StyleSpec → state.dart → RenderDiv → EventEngin` | 把纯位序、变体顺序和环境判定与 Element 订阅分开。沿用现有枚举，内部可改名 StyleState，不公开第二套状态类型；DivStateSource 仍只在有读者时创建。 |
| `ResolvedStyle → InheritedVars → BenchmarkProbe → FocusRing 所在库 → EventEngin`；EventEngin 也反向引入该探针 | 把 [BenchmarkProbe](../../../packages/core_widgets/lib/src/cores/div/style/internal/benchmark_probe.dart) 下沉为无业务 import 的断言计数器，焦点模块在操作点写计数，不能让计数器反查焦点。只移动文件名解决不了这个环。 |
| [StyleResolver](../../../packages/core_widgets/lib/src/cores/div/style/cascade/resolver.dart) 同时提供环境读和计算；[Style](../../../packages/core_widgets/lib/src/styles/style/style.dart) 的旧帮助方法也依赖它 | 环境选择、变体扫描放到 Style 与引擎共享的声明侧；旧帮助方法复用同一处规则。把现有 resolve 的算法并入 StyleEngin，不留同义 Resolver 外壳。 |
| 当前 [CascadeTick.tick](../../../packages/core_widgets/lib/src/cores/div/style/cascade/tick.dart) 内部再次决定如何求目标 | 改为直接接收目标，旧结果中的 newTarget 不再由 tick 计算。共享差异比较；只有存在动画才进入时间处理。 |
| `RenderDiv → DivContent → ContentElementBinding`，`RenderDiv → selection/core → Div` | 内容渲染只读 committed 和环境；Widget 解包、绑定、读者与选择策略留在 Div 一侧。不能只查 render/div.dart 的直接 import 就宣布所有源码环消失。 |

### Div 的调用顺序

1. **创建**：Element 只收集本次声明、环境和逻辑父，不提前算一份无父样式。组合节点在父输入已知时才算第一次；手工 resolved 节点已拿到输出，直接跳过整段。预装子树要在子读取前准备好父值，不能因父子 attach 顺序先错算再整树补算。
2. **输入变化**：Div 合并外部属性、真实交互和父 committed，按声明需求算出唯一 target。某一位只被读者订阅、没有变体使用时，只通知读者。不要让 EventEngin 自己遍历 Style。
3. **提交**：直接提交 target，或由已有动画逻辑采样后提交。无论入口，渲染正文都只认 committed 与内容/环境。差异可在内部随值传递，公开 applyStyle 自己比较，不让用户管理掩码。
4. **副作用**：RenderDiv 调自身的 markNeedsLayout、markNeedsPaint 等；Div 组合侧才做传播和同步输入。每帧动画不重新解析自己的原始声明，继承变化另按需通知后代。

### 文件怎么落，不再造一层框架

以下位置均相对 `packages/core_widgets/lib/src/`。目录代表职责，不代表要给每行再造一个类。

- **`styles/style/`**：保留声明、Dimension、结果，移入 InheritedVars 和现有变体扫描/校验部分；纯状态位随变体表存放。主题和断点两个 Provider 移到共享环境位置，原公开导出名不变。模型不反向引用引擎或 Div。不要为一份状态再造 DTO。
- **`cores/style/engin.dart`**：唯一要从头阅读的入口。公开 resolve、resolveWith、持有状态的实例都进入同一个包内计算方法。组合方可以在 Element 中取好环境位，等 attach 确定父值后直接调用这个内部方法，不二次建依赖，也不把位图交给业务。编译稀疏字段的 StyleSpec、field_spec、bit_mask、builder 随计算放在这里的同级目录，按职责保留必要文件。
- **`cores/div/`**：沿用 Div、DivElement 和 RenderDiv 现有生命周期存放组合代码，不新增 DivCoordinator。原 style 下的作用域、读者、跨树传播留给 Div；动画采样留在组合侧；内容、标脏、几何和本地资源靠近 render。对同一库内的长逻辑可用现有 part 组织，不能把 part 数当解耦成果。
- **`cores/event/`**：保留输入、认领、手势和键盘。普通 RenderBox 仍可用；不加 Style 属性、样式回调接口或新的注册表。**只在组合处**由按压需求接入已有 onTapChanged，外部自行接线时也只有一个槽，不能覆盖别人的回调。
- **`foundation/`**：只接收无反向依赖的通用计数器；不在这里堆放宿主、状态、主题、动画或渲染逻辑。

**验收分两种，不混报。** 两个引擎的实现入口做源码传递依赖检查：沿本包 import、export、条件分支和 part 遍历，禁止到达对方实现、Div、DivElement、RenderDiv 或渲染订阅层；允许 Flutter 平台类型及各自的配置。聚合入口 `cores.dart` 不是遍历起点，`show` 也不会消除源码依赖。独立 RenderDiv 做**运行时**检查：即便曾经挂在 Div 下也不能建引擎、解析声明或读 Element。为保留旧构造器，同一 Dart 库仍可引用旧组合代码，这不等于能物理删除整个事件目录继续编译。若未来要求 RenderDiv 的整个库也绝无这些 import，需另行迁移旧构造器、子类 super 调用及内容/选区依赖；此次不默默引入破坏性改动。

## 实施顺序与停止条件

| 顺序 | 最小交付 | 进入下一步前必须成立 |
|---|---|---|
| S0 锁基线 | 先加三个独立用例的旧路径对照、首挂矩阵和依赖检查；复现两个缺陷 | 跑出官方 / 旧版、声明复用 / 动态、冷热、分配明细。无法区分新挂与重建先修基准。 |
| S1 先清边界 | 单独修复遮挡撤销和读者恢复；下沉探针，拆开状态位与订阅、变量值与读者 | 两个反例转绿；事件、焦点、变量原套件无回退。每个修复独立评审，不把行为改变藏进移动文件。 |
| S2 提供独立计算 | 先审阅本地项与相等性迁移，再抽 StyleEngin，保留原帮助方法 | 无 Div、无事件根、无 RenderBox 的解析通过；全部字段及状态组合与参考对照相符，依赖图断开。 |
| S3 先通独立渲染 | 加 RenderDiv.resolved 和 applyStyle，共用差异与刷新实现 | 手工宿主反复挂卸、换值、文字、纯色、裁剪、合成、命中通过；盒内 resolver 调用为零。 |
| S4 切换 Div | 首挂和批量更新统一算一次；接入继承、事件需求、主题与动画；删除旧重复求值和回读 | 原 Div API、旧手工构造、编辑器、选区、图标、浮层及所有事件回归通过；没有两份长期运行的实现。 |
| S5 逐项优化与放行 | 按预算逐项做静态盒、背景、文本、首次布局优化。每项单独对照，收益不确定就撤掉该优化 | 真实首挂、分配、体积、完整语义、全量回归均达标。任何一项未测或超限都明确记录，不宣布完成。 |

**第一份实施提交应是 S0，不是移动整个 style 目录。** 先看 [首挂测量](budget.md) 和[最小反例](contracts.md)，再分别实现“一次计算、一个可直接消费的结果、一次提交”。本计划不要求先改写样式 DSL、事件系统、滚动或品牌组件库。
