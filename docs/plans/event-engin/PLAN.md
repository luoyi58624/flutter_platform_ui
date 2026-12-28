# EventEngin：任意 RenderBox 的独立事件引擎

**阶段：EventEngin 实施中。** 已接入独立 view、同步认领、拖拽接力和多指路径；下文为原始设计与完整验收目标，不代表性能已达标。以 `1a76e1e` 为基线。本计划替代[上一版事件设计](../core-input-scroll/event.md)的入口与实施顺序；不要求认可或实现上一版 Scroll API。

[功能拆分、接力与交互合同](contracts.md) · [官方对照、代码量与验收标准](budget.md) · [此前实际跑过的输入探针](../core-input-scroll/probes.md)

## 1. 先看使用方式

**只造一个对外引擎类，准确拼作 `EventEngin`。** 它接收一个已有的 `RenderBox` 和一个不可变的 `Event`，不需要 Div、额外 Widget、共同 Render 基类、特定 mixin 或手动拼识别器。每个参与输入的盒子最多一个实例；所有手势功能按声明和实际输入自动开启。

```dart
import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:core_widgets/event.dart' show Event;
import 'package:flutter/rendering.dart' show PipelineOwner, RenderProxyBox;
import 'dart:ui' show Offset;

// 示例是一个既有的 RenderBox 子类；也可接入自行布局的 RenderBox。
class RenderCard extends RenderProxyBox {
  RenderCard(Event event) {
    input = EventEngin(this, event);
  }

  late final EventEngin input;

  set event(Event value) => input.event = value;

  @override
  bool hitTestSelf(Offset position) => input.hitTestSelf(position);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    input.attach();
  }

  @override
  void detach() {
    input.detach();
    super.detach();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }
}
```

给该盒子一块真实尺寸并传入声明：

```dart
final card = RenderCard(Event(
  onTap: (e) => openCard(),
  onHorizontalDragUpdate: (e) {
    final dx = e.remainingDelta.dx;
    final used = e.consumeDelta(Offset(availableSwipe(dx), 0));
    if (used.dx != 0) applySwipe(used.dx);
  },
));
```

这里没有调用 `handleEvent`、注册全局路由或解析竞技场。上例是参与接力的横向控件；若要独占而不是共享，见[认领与接力](contracts.md)。普通组件只传 `Div(event: Event(...))`，也无需直接持有引擎。

**两个不可省的条件**：

1. 盒子需要真的进入命中路径。引擎不会改写第三方 RenderBox 的布局、裁剪或命中方法。已有正确命中行为时不用再覆写 hitTestSelf；没有命中记录的盒子不会凭空收到事件。需要空白透明穿透的自定义 hitTest 另见下文。
2. 每个 Core 输入域需要原始事件入口。由应用根负责一次，不是让每个 Render 接一次。方案为 `EventEngin.ensureInitialized()` 在任何 binding 创建前执行，`runApp(EventEngin.root(child: app))` 显式登记当前 view；已有本包根时由根集成登记。两者是同一类的静态入口，内部 binding、注册表、序列均不公开。若已有不支持的 binding，启动时给出确定错误和正确顺序，不偷偷切回官方识别器。

## 2. 公共面：一个实例，两项必填

[`event.dart`](../../../packages/core_widgets/lib/event.dart) 只导出配置。`lib/src/events/` 与 `lib/src/styles/` 同级，通用声明放在 `event.dart`，组件专属声明放在 `base/table.dart`、`base/tree.dart`。[`cores.dart`](../../../packages/core_widgets/lib/cores.dart) 导出 `EventEngin` 和回调详情，调度和手势实现位于 [`lib/src/cores/div/event/`](../../../packages/core_widgets/lib/src/cores/div/event/)。使用者无需导入 src。下表为设计合同，当前接入示例见[引擎说明](../../../packages/core_widgets/lib/src/cores/div/event/README.md)。

| 签名 | 合同 |
|---|---|
| `EventEngin(RenderBox render, Event event)` | 绑定单一身份。已 attached 的盒子立即登记，否则待 attach。对同一盒的第二个存活实例直接报错；不可把实例换给另一个盒子。 |
| `RenderBox get render`、`Event get event`、`set event(Event value)` | render 只读；更新声明替换闭包，按能力差量更新，不能用 == 跳过同形新闭包。移除交互时由宿主释放，不能把空声明当成命中策略。 |
| `bool get/set disabled`、`void cancel()` | disabled 同步结清并拒绝新输入；cancel 终止当前宿主活动，不销毁配置。禁用整个分支另由 `EventEngin.cancelSubtree(RenderObject root)` 只访问活动分支。无监听的禁用表面仍可由 Render 挡住穿透。 |
| `void attach()`、`void detach()`、`void dispose()` | 重复挂接幂等，临时离树与永久释放分开。释放后不能重新登记。宿主可在自己的共同基类中封装这三处，但不强制继承。 |
| `bool hitTestSelf(Offset local)` | 只回答已在合法几何内时该盒是否主动挡住后方。指针交互缺省 opaque；纯键盘/焦点不因默认值吞掉空白触摸。deferToChild 依赖真实子命中，translucent 还需下文的命中记录。 |
| `bool get hovered / pressed / pressVisible / dragging / scaling / focused`、`int get pointerCount` | 只读、无隐式分配。物理按压与延迟视觉反馈拆开；读取不建立识别器或计时器。 |
| 可选 `onStateChanged`、`containsGlobal`、`toLocal` | 仅特殊宿主设置。状态位实际改变才通知，坐标缺省读原始命中矩阵。自绘 Div 的内容偏移、边界和视觉标脏由适配方提供。 |
| 可选 `bindFocus(FocusNode? node)`、`activate(SemanticsAction action)` | Element/State 管节点 attach、reparent 和所有权。引擎只订阅已接入的节点，解绑还原旧回调；语义动作按来源进入同一业务回调，不伪造触点。 |

**透明命中不能只靠一个 bool**。自定义 Render 在尺寸和裁剪范围内先命中子项。命中子项、自身挡住后方、或需要透明监听时，向结果添加一次 `BoxHitTestEntry(this, position)`；只在子项命中或自身挡住时返回 true。透明空白要有记录但返回 false，允许后方继续命中。已有等价逻辑的盒子不要重复添加。仅 cursor / hover 的盒子按需要留下几何和边界信息，不因此建立按下序列。

`Event` 是声明，不持有 Render、State、timer 或活动指针。保留通用 `Event` 和各组件的配置名称，不引入第二套声明。保留 EventConfig、KeyboardActivation、各类型化 Details 与 handler 的职责，`Event.defaultConfig` 逐字段回落。具体 55 个回调见[合同表](contracts.md)。生成的 copy/merge 从声明重新生成；公开和重要私有 API 保留中文文档。旧仓 `2827e50b3:packages/el_view/lib/src/event/event.dart` 仅作声明设计参考，不移植旧 dragProxy 和全局状态。

**非目标**：不增加 `TapEngin`、`DragEngin`、手势插件安装器、字符串事件总线、每个盒子一个原始 Listener 或可写的全局单例。按功能分文件夹是内部组织，不是要求用户配置开关。

### 最小路径：只写了 onTap，会发生什么？

1. 创建时记录盒子和点击能力，挂树登记身份。此时不创建按压、连击、拖动、缩放、速度或键盘状态，也不设定时器。
2. 首次有效 Down 从真实命中表取到该身份。只存当前点击所需的按键、位置、边界和代次；没有监听的 Down 详情不构造。单目标不建祖先列表。
3. Move 只更新点击是否合格；没有交互样式就不做视觉通知。Up 在界内、按键配对且未被取消时只构造一次 Tap 详情，**同批调用 onTap 一次并释放序列**。不等下一帧、微任务或 300 ms 双击窗口。
4. 换成同形的新闭包不重建引擎；下一次只调新闭包。若在 Down 后取消、禁用或永久离树，本轮 Tap 为零，旧 Up 也不能激活新实例。E1 先把这四步做成可观测的回归，再接其他能力。

## 3. 三层状态，不是三个公开入口

```text
原始输入 → 每 view 的内部接入层 → 一次命中路径 / 一根指针一条序列
                                      │
                 [EventEngin 内] → [EventEngin 外] → …
                        ↑                   ↑
                    RenderBox           RenderBox
                        ↑
                   焦点 / 语义
```

| 状态放在哪里 | 具体内容 | 生命周期 |
|---|---|---|
| 每个实际参与的盒子 | 声明、能力位、版本、禁用、按需的按压/连击/键盘历史、当前多指组引用 | 与盒子身份一致；无交互宿主为 0 个引擎 |
| 每条序列 | Down 原件与代次、实际命中成员和变换、阶段屏蔽位、驱动者、按需的拖动采样与剩余量 | Down 或 PanZoomStart 至对应终态；两个手指两条序列，共享一份合格缩放组 |
| 每个 view | 活动序列索引、只读全局观察、设备 hover、轮锁、捕获及帧尾待结清集合 | 根登记至退场。不同 view 不共享 owner、位置、定时器或设备锁 |

从旧 `EventDispatcher` 抽出真正的宿主职责；不做 `EventEngin → EventDispatcher → 旧路由` 的包装。跨盒子派发只经过同一个序列。弱登记以盒身份查询，活动引用单独管理并在终态删除。即使 RenderBox 的相等方法被覆写也不能混淆实例。

### 原始桥的可行路径与第一道验证

- 保留 Flutter 的平台原始包、逐视图坐标、命中几何、绘制、焦点与语义基础设施。**不使用官方的 gestureArena、GestureRecognizer、pointerRouter、pointerSignalResolver 作为引擎执行路径**。不主动输、不抢赢、不等待、不复制另一套通用竞技场。
- Core view 的内部 binding 在 `hitTestInView` 通过父实现取原始命中记录。保留原始 target、局部坐标、矩阵和顺序供几何查询；另编译**输入投递路径**：一个批次目标引用真实命中成员，只有 hover 参与者才有额外鼠标注解。对 Core 路径不携带末尾 GestureBinding 目标，不直接转发给外来 recognizer 或 RenderBox.handleEvent。真正输入只投递一次，不能同时走旧 Render 转发。新 entry 保留自己的变换，不把已带 transform 的旧 entry 再 add。
- **查询与派发分离**。`hitTestInView` 也会被静止鼠标重命中和手动几何查询调用，只构建本次结果，不开序列、不改状态、不调业务。到 `dispatchEvent` 收到真实 Down / PanZoomStart 才开序列。Core view 的 Added / Removed 即使没有路径，也要独立更新设备、鼠标追踪和结清，不把空路径交给会转入官方 pointerRouter 的默认分支。
- 两条路径不能混用。现有 `TouchAction`、`Selection`、`ListTile`、Div 的透传重启用等直接读 `entry.target`，应通过保留 RenderObject 的几何查询入口读取，不能把引擎当 RenderBox 强转。按住鼠标移动和鼠标不动但布局变化的重命中也必须过滤。Down 路径不为每笔 Move 重建；纯 hover 不产生 Down 序列。
- 已有[小样 D/E](../core-input-scroll/probes.md)验证了命中筛选、平移、鼠标重命中、平台一次应答，**没有**验证任意盒自动投递、无绑定转发、缩放矩阵、真实 Web 或多 view。E1 必须先在两个不同基类的盒子上完成正负对照；若发现输入漏发或两次投递，就在接入层解决，不能要求 Render 再加一条备用派发。
- 拦截范围必须以明确登记的 view 为边界，不能按某次是否命中 Div 来决定整条序列的归属。非 Core view 保持原状；同一 Core view 内不支持官方交互组件混用。已有依赖官方滚动的应用**不能直接全局启用**，开发阶段只跑专属测试根。正式切换前先解除依赖或保留旧应用入口未切换的状态，绝不把同一输入同时喂给两套系统。
- 测试根使用与生产共用接入逻辑的专用测试 binding，先初始化再创建测试树，不在同一进程替换已有 binding。若底层按 pointer 缓存路径，跨 view 在途编号必须唯一，测试编号复用和旧终态隔离。原生 platform view 是嵌入边界，不承诺能接管系统原生控件的输入。

## 4. 分阶段实施

| 阶段 | 实际工作 | 退出条件 / 失败后去哪查 |
|---|---|---|
| E0 冻结合同 | 固定旧提交、平台、测试样本和代码清单；对官方、现有 Event 建基线。分类旧 34 个 event 测试文件：保留行为、主动改变、仅验证旧仲裁 | 旧实现能复现官方先赢、补 sweep 才 Tap；基准校验能拒绝故意漏发的实现 |
| E1 垂直切片 | `EventEngin(box, Event(onTap: ...))`，输入桥、挂卸、原始投递、单击。先不做其余手势 | 独立 RenderBox 和 RenderProxyBox 均无需 handleEvent；无 arena 也完成 Tap；同批仅一次；先测单击能否赢官方，失败先修热路径 |
| E2 共用序列 | 迁移传播、所有权、取消、结构更新、反馈、连击、长按、各鼠标键 | 真实命中、原始终态、嵌套同步认领和重入断言通过；未装功能不分配 |
| E3 连续交互 | 拖拽、速度、接力、多指、缩放、旋转、PanZoom | 位移守恒、丢帧补偿、接棒、双指原子升级，遇到退役宿主不复活 |
| E4 离散与环境输入 | hover、光标、滚轮、焦点、键盘、语义、离树和设备移除 | 轮锁和单次应答、真实鼠标重命中、按键配对、重挂、两 view 隔离通过 |
| E5 迁移宿主 | 接 Div、Image、文档选区、内联文字和输入旁路；迁移事件类型、入口、生成与公开示例 | 禁止靠旧 Dispatcher 或 SDK 识别器兜底；逐调用方复核，列出仍会阻断启用的官方滚动依赖 |
| E6 发布审计 | 运行契约、包外示例、静态依赖、全量回归、正式基准和行数审计；删除旧代码 | 通过[行为和性能验收](budget.md)，记录代码量与剩余冗余；功能缺口、平台未验、依赖未消除均标未完成 |

顺序上先让 E1 的最小真实路径跑赢，再增加功能；每层完成重测 tap-only，找到是哪次改动把成本带回了所有宿主。开发用隔离测试树，不发布兼容 flag。事件引擎可先独立验收，不能把它和全应用的滚动切换混为一事。

## 5. 迁移核对点

- `git grep -l -E '\bEvent\b' 1a76e1e -- '*.dart'` 给出 142 个候选文件：core lib 49、core test 73、根 test 11、example lib 8、example test 1。包含注释/导入及可能的同名类型，必须按 Dart 符号迁移，不能全局字符串替换。旧目录是 `cores/div/event/`，不是独立包。修正 `Event.defaultConfig`、生成器、copy/merge、show/hide、内部 src 路径和公开文档。
- 这不只是类型改名。`eagerGesture` 从 void 变成 bool，独占控件必须在副作用前检查结果；消费函数从 void 改为返回实际用量，移除对剩余位移的外部写入。按调用点检查速度类型、信号应答权限、旧详情缓存、闭包替换和语义激活时的空指针。把这些差异列入破坏性变更清单。
- `RenderDiv` 移除重复的 pointer/hover/key 传递，保留内容坐标、裁剪、样式失效、禁用遮挡，整棵子树穿透由外层 IgnorePointer 负责；`ElRenderImage` 保留自身命中；`RenderSelectionView` 保留文档定位。三者都以引擎为唯一输入宿主。[独立输入测试](../../../packages/core_widgets/test/src/cores/div/event/engin_binding_test.dart)覆盖自定义 RenderBox 接入与真实输入。
- `StopPropagation` 是 Div 组件，留在 Div 一侧，不能让独立事件模块导回 Div。内联文字按字形范围注册到所属盒的子目标，不向 SDK TextSpan 识别器报名。选区、焦点指示、弹层、菜单、滑块的全局观察改为受控订阅。PageView、TouchAction、Preview、滚动条的私有识别器及四处信号裁决逐个替换；仅定义输入与余量合同，**这里不决定滚动容器 API**。
- 独立根已覆盖 [TouchAction 滑选](../../../packages/core_widgets/test/src/widgets/touch_action_test.dart)、[滚动条](../../../packages/core_widgets/test/src/cores/scroll/scrollbar_binding_test.dart)、[双轴正文及换指接力](../../../packages/core_widgets/test/src/cores/scroll/two_axis_binding_test.dart)和[真实表格](../../../packages/core_widgets/test/src/base_widgets/data/table/scroll_binding_test.dart)。`TwoDimensionalScrollable` 仍负责位置、语义和键盘，但 SDK 宿主的拖动设备为空，正文沿用原设备策略。
- 焦点指示、滑块、菜单、弹层、正文拖选、句柄和框选已改用[视图级订阅](../../../packages/core_widgets/test/src/cores/div/event/observer_binding_test.dart)。仅未接管视图需要 SDK 指针入口和信号仲裁。第三方控件自身仍依赖 Flutter 识别器时，不能直接为整个应用接管输入。
- [双视图回归](../../../packages/core_widgets/test/src/cores/div/event/view_binding_test.dart)使用两个独立 RenderView 和真实命中树，覆盖同设备并发拖动与取消重入、跨视图重挂和触控板提前退出。测试引擎只提交一个场景，不等于两个物理窗口的设备测试。
- [旧代码证据](../core-input-scroll/evidence.md)：保留旧 el `32ef475ec` 的单序列、`2827e50b3` 的同步结清和 `4be9dbe92` 的首个副作用前认领。只借用归档分支 `9733ada70` 的多指事务预检，不移植其竞技场和投票系统。
