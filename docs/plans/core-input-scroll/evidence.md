# 为什么要切两层：源码证据、历史与对照

[总计划](README.md) · [实验源码](probes.md) · [新合同](acceptance.md)

## 1. 基线与范围

本仓 `ef141ce87672b91dda9e3a3cbab7153fb24606a0`，以 git 对象而非并行编辑中的工作文件计数。路径若省略前缀，以下从 [core_widgets/lib/src](../../../packages/core_widgets/lib/src/) 起算。按每个 Dart 文件的物理行（含注释与空行），递归但不重复计入子目录。

| 目录 | Dart 文件 | 行 | 现有资产 |
|---|---:|---:|---|
| cores/div/event | 15 | 3,893 | 含 event.g.dart 391 行；手写 3,502 行 |
| cores/scroll 根部 | 4 | 1,199 | index、scroll、position、viewport |
| scroll/box + nested | 6 | 813 | 557 + 256；布局、嵌套链 |
| scroll/internal | 3 | 1,270 | 拖动接力 260、平滑轮 373、双轴 637 |
| scroll/refresh + scrollbar | 12 | 1,769 | 1,145 + 624；视觉部分可用 |
| scroll/sliver（含 internal） | 13 | 3,119 | 外层 1,458 + 内部 1,661 |
| **scroll 总计** | **38** | **8,170** | 不是 8,170 行都要推翻 |
| test/src/cores/div/event | 34 | 15,362 | 现成合同多于实现，先分类再迁移 |
| test/src/cores/scroll | 27 | 8,210 | 另有根测试、分页、基础组件与跨包基准 |

## 2. 不是看 import 就能判断

| 已核实的事实 | 证据与影响 |
|---|---|
| 手势识别主要自有，但仲裁非自有 | [pointer_route.dart](../../../packages/core_widgets/lib/src/cores/div/event/pointer_route.dart#L6) 的 `_Route extends GestureArenaMember`，43–64 行原始路由与竞技场分别注册；85–93 行借 `_waitingFor` 等中间 Flutter Scrollable；361–391 行接收胜负。不是每个 Div 都报一次名，raw-only、纯样式通常不报名。 |
| 去掉一次 add 不够 | [ownership.dart](../../../packages/core_widgets/lib/src/cores/div/event/ownership.dart#L169) 还有 raw eager 补报名、pendingOwner、失败回放；[tap.dart](../../../packages/core_widgets/lib/src/cores/div/event/tap.dart#L296) 在长按专用路径主动让出，`pendingUp` 可在路线关闭后补 Tap。drag.dart:241–262 交棒、scale.dart:216–228 多指预留也查胜负。 |
| 显式以外的输入 | [text/engine.dart](../../../packages/core_widgets/lib/src/cores/div/text/engine.dart#L657) 把 span 直接作为命中目标，`style_adapter.dart` 转抄 recognizer；本机 SDK `painting/text_span.dart:272–275` 在 Down 代为报名。PageView、TouchAction、Preview、滚动条另持识别器。[完整旁路](event.md)。 |
| 三个滚动构造共用官方宿主 | [scroll.dart](../../../packages/core_widgets/lib/src/cores/scroll/scroll.dart) 的 `_HostScrollView extends ScrollView` 依赖其键盘、恢复、语义、默认配置；`buildViewport` 接收官方 offset，即使 single / children 最终用 RenderBox 也没有脱离。 |
| 自有位置是子类而非独立实现 | [position.dart](../../../packages/core_widgets/lib/src/cores/scroll/position.dart#L23) 继承 ScrollPositionWithSingleContext；内部 Physics、BallisticActivity、Controller 分别继承官方实现；`drag_relay.dart` 沿 ScrollableState 查找任意官方祖先。 |
| 自有滚动条与虚拟算法也有官方基座 | [盒视口](../../../packages/core_widgets/lib/src/cores/scroll/box/base.dart) 仍用 ViewportElementMixin/RenderAbstractViewport；[虚拟视口](../../../packages/core_widgets/lib/src/cores/scroll/sliver/viewport.dart) 继承 RenderViewport 和 RenderShrinkWrappingViewport；[RenderNaturalSliver](../../../packages/core_widgets/lib/src/cores/scroll/sliver/internal/render.dart#L52) 继承 RenderSliver；[滚动条 painter](../../../packages/core_widgets/lib/src/cores/scroll/scrollbar/painter.dart) 继承 ScrollbarPainter。 |
| 头部几何和类型查询是两个独立问题 | [render.dart:225](../../../packages/core_widgets/lib/src/cores/scroll/sliver/internal/render.dart#L225) 按 generation 或 count 变化生成全量类型表；layout.dart:26 比较类型序列；[extent_index.dart](../../../packages/core_widgets/lib/src/cores/scroll/sliver/internal/extent_index.dart#L13) 有逐项数组，多类型首次正值还会整组扫描并重建。固定格算术布局也不自动消除上游读类型。 |
| 工作区导出会把官方协议带回来 | [cores.dart](../../../packages/core_widgets/lib/cores.dart) 转导 [flutter_widgets.dart](../../../packages/core_widgets/lib/flutter_widgets.dart)，目前只 hide 部分同名符号；[scroll/index.dart](../../../packages/core_widgets/lib/src/cores/scroll/index.dart) 还导出 ScrollHostPosition、Sliver 系列。只删除组件内部引用不能保证对外 API 独立。 |

本机验证用 Flutter 3.50.3（`493b58a7f9`）、Dart 3.14.3。SDK 以该安装的 `packages/flutter/lib/src` 为准：`gestures/binding.dart:405–452,477–546` 区分持有的命中路径、逐目标变换与最后的 router/arena/resolver；`rendering/binding.dart:465` 还有 mouseTracker；`gestures/pointer_signal_resolver.dart:106` 无注册时允许平台默认行为。故“提前 respond(false) 再让 SDK 结算”不能保证只应答一次。这里是本机特定版本的实现证据，不是对未来 SDK 的承诺。

## 3. 旧仓库不是一条线

调查 `D:\project\my-project\el`。当时检出的分支是 `rollback/pre-refactor-20260914`，HEAD 为 `91f51a72c`；仅看该分支会漏掉归档的 8 月事件实验。以下按提交对象回查，路径均相对旧仓库。7、8 月为 2026 年，9、10 月仅做反证或补充。

| 时间、提交 | 证据 | 采用 / 不采用 |
|---|---|---|
| 07-02 `32ef475ec` | `packages/el_flutter/lib/src/view/event/sequence.dart`、`machines.dart`：一指一序列，手动长按、缩放、侧键 | 采用单序列与同步重入保护；不从最内层直接合成所有祖先 raw，保留本仓真实命中次序。 |
| 07-02 `6bdcc48ba`、`d95ba7264` | 惰性 builder；撤回不分身份的 element 领养池 | builder 必须真惰性；有状态复用仅显式 recycler，同类型、解绑后再换绑。 |
| 07-17 `0beb13844`、`6ec27aca2`；07-18 `8191130e6` | fling 穿越未测区回跳；引入嵌套滚动 pre/post | 选稳定实测锚；保留现有协作概念，不把普通祖先都变成 post 消费者。 |
| 07-19 `939c71b55`、`8a5677062`、`ac4ccb32a`、`f7f097466` | 当时目录拼作 `src/scoll/virtual/`；gap 计入下降、只改窗口边缘、帧内测量并重定位、绘制时推边界 | 用同一模型推算偏移与绘制；反向坐标须先确定原点，不照抄补偿公式。 |
| 07-21 `99929b16c`；07-25 `7e6abbd53` | 自有保活；`packages/el_view/lib/src/tab/el_tab_view.dart` 的分页 RenderBox | 采用挂载资格与统一变换；不要为分页照搬全量挂载。 |
| 08-04 `46a88066c`、`95aa8bfae`、`84c436afe` | `packages/el_view/lib/src/layout/scroll2/plan/segment_plan.dart` 分段、行、项；统一管线、纯静态只绘制 | 采用段计划、差量、静态快路径；不拆解官方 Widget 来猜段类型。 |
| 08-09 `10587177e`、`2689c477d` | shrinkWrap 自动全量与显式 pinToEnd | 跟随尾部需显式选择；新方案禁止百万项因 shrinkWrap 悄悄失去虚拟化。 |
| 08-16 `5466abcb7`、`9a70b4810` | `packages/el_view/lib/src/scroll/virtual/virtual_pipeline.dart` 拆 host、render、mount、selection；`benchmark/reports/scroll-architecture-baseline-2026-08-16.md` | 拆职责有用，但 part 不等于扩展协议。同版 `el_scroll_view.dart`、`common/viewport/scroll_position_binding.dart`、`smooth_scroll/smooth_pointer_scroll.dart` 仍依赖 ScrollController、ScrollContext、ScrollActivity。 |
| 08-17 `9733ada70` | `packages/el_view/lib/src/event/arena/arena_transaction.dart`；本地 `git branch -a --contains` 只见 `origin/codex/event-system-archive-20260823` | 仅采用名单冻结、全量预检与一次提交；不搬候选团队、投票和第二套通用竞技场。 |
| 08-24/25 `0acc15d4b`、`2827e50b3`、`4be9dbe92` | 归属去重复扫描；`.claude/memory/event-feature-scope.md`；`common/pointer/scroll_drag_controller.dart` 在 hold/更新之前认领 | 认领返回前结束 loser，零消费不夺权。旧 interceptor 可能有探测副作用，所以本次显式拆 plan / commit。 |
| 08-27/30 `fa5dce657`、`32835b100`、`2b2dc3453` | 同指轴锁、累计判向、可取消索引定位 | 起手锁一次；未完成的定位要能被新命令、输入或卸载取消。 |
| 09-04 至 09-09 `9da99be7c`、`000528792`、`c20480224` | 9 月 4/5 日在 `scroll/virtual/effects/scroll_mixin.dart`，9 日在 `packages/el_ui/lib/src/cores/scroll/effects/scroll_mixin.dart`，是**后代 State** 订阅；`plan/segment_extent_index.dart` 固定段只保留算术参数 | 采用稳定快照和固定段零逐项存储；增加真正能组装能力的**宿主子类**，不复制旧 controller。 |
| 10-26 `365e71591` | 另一历史线再次处理原生竞技场成员包装 | 不拿时间较晚的实现覆盖 7/8 月的独立目标。 |

复核示例（只读，不需要 checkout）：

```powershell
$el = 'D:\project\my-project\el'
git -C $el log --all --since=2026-07-01 --until=2026-08-31T23:59:59 --format='%h %cs %s'
git -C $el show 32ef475ec:packages/el_flutter/lib/src/view/event/sequence.dart
git -C $el show 46a88066c:packages/el_view/lib/src/layout/scroll2/plan/segment_plan.dart
git -C $el show 5466abcb7:packages/el_view/lib/src/scroll/virtual/virtual_pipeline.dart
git -C $el branch -a --contains 9733ada70
git -C $el show 4be9dbe92
git -C $el show 2827e50b3:.claude/memory/event-feature-scope.md
```

## 4. 实测：把因果和速度分开

2026-12-26，Windows 同机无头 debug，隔离快照使用本机已解析依赖；未改生产代码。运行子集参数 `flutter test --no-pub --no-test-assets --concurrency=1 --reporter=expanded <文件>`。冷加载三次未在限时内出结果，已终止并检查残留；复用跨目录缓存没有稳定解决。用隔离路径自己的编译产物预热后，事件 allocation 11 项 / 4.77 s，滚动 builder 基准 2 项 / 5.67 s，[临时对照](probes.md) 2 项 / 3.73 s，第一轮输入原型 1 项 / 4.33 s，第二轮（含复测）2 项 / 3.27 s，最终均通过。冷加载不计通过，不把编译耗时混入样本。未跑全量、profile 或设备帧测量。

**实验 A：只改变外部仲裁。** 同一裸 RenderBox 宿主，主键按下到抬起 16 ms，位置不变。下表是派生回调而非物理输入：

| 路径 | 实测 | 分离后应有的结果 |
|---|---|---|
| 正常投递及 close/sweep | Down → Up → Tap | Down → Up → Tap |
| EagerGestureRecognizer 先 addPointer | Down → Cancel | Down → Up → Tap，外部胜负与本序列无关 |
| 仅 raw + router；最后再补结算 | Down → Up；补结算才 Tap | Up 同步完成 Tap，补结算不产生任何回调 |

**实验 B：切断“槽少 = 首屏工作少”的推论。** `SliverList.recycler`，双类型 `i % 2`，400×600、DPR 1、每项 72、缓存 250，原地重建同参数新配置。读类型与构建业务槽分别计数，各阶段清零。

| N | 首屏类型读取 / 构建 | 父级重建类型读取 / 构建 |
|---:|---:|---:|
| 1,000 | 1,012 / 12 | 1,024 / 12 |
| 100,000 | 100,012 / 12 | 100,024 / 12 |

探针只断言类型读取不少于 N；精确次数取自各阶段清零后的日志。该场景直接观察到 N+12、N+24；代码中 `List.generate(count, source.typeOf)` 可解释 N 项。不能推断每帧都读 N，不能把 `itemType` 当成普通 builder 参数。

**实验 C：已有基准。** [builder_performance_test.dart](../../../packages/benchmarks/test/src/cores/scroll/sliver/internal/builder_performance_test.dart) 的 1,000 项、同视口、同缓存、12 帧预热、32 帧每帧跳 48。表中为 `jumpTo + pump` 中位数 / p95（µs）；“逆序”是切换用例执行顺序，不是 reverse 轴。

| 模式 | 正序 | 逆序 | 两次各自的 build / layout |
|---|---:|---:|---:|
| 官方列表段 | 4,636 / 7,820 | 1,987 / 3,117 | 22 / 22 |
| 现有列表段 | 4,677 / 6,906 | 2,347 / 4,491 | 22 / 22 |
| 官方网格段 | 6,899 / 9,395 | 4,122 / 6,415 | 44 / 44 |
| 现有网格段 | 5,228 / 9,313 | 5,581 / 7,973 | 44 / 44 |

四组**共用当前 Scroll.sliver 宿主**，测的是内容实现，不是两种独立滚动容器。当前官方格用固定 72，现有 Grid 使用自然行高；新基准还需固定对固定、自然对自然。两轮耗时次序差异很大，不据此宣称更快。现有计数硬门槛是官方对照 +2。

**实验 D：输入边界最小原型。** 在专用测试 binding 里，只把原始命中记录中的测试 RenderBox 送入上层派发。全局 (32,40) 正确变为局部 (20,32)，Up 和滚轮各 1；外来 tap、signal、router 计数 0/0/0；应答仅 false 一次。移除该目标后，同样事件外来计数 1/1/3，新增应答 true。证明可以保留变换并绕开末尾官方结算；**没有**证明生产绑定初始化、hover、平台视图、移除设备、Web 或多 view 已正确，更没有证明新内核性能。

**实验 E：把筛选前移至 hitTestInView。** 第一轮的 dispatchEvent 过滤覆盖不到鼠标跟踪器自己的重命中。第二轮用原始变换重建受控盒记录，复测 D 的断言；在另一个测试中，鼠标进入、按住移出再移入、鼠标静止时左边距 12 → 80 → 12，自有目标累计 Enter/Exit = 3/2，外部 MouseRegion Enter = 0。恢复普通命中并重建同一布局后，外部 Enter = 1。初版负控只调用 pump、未请求新帧，外部 Enter 仍为 0；改为明确 pumpWidget 后同条件正负对照均通过。这个样例只覆盖单 view、盒目标和平移，不覆盖任意旋转、内联目标、指针捕获或平台视图。生产以第二轮切口为准。

**实验 F：子类扩展形状。** 将 [ChatScroll 和 LoadAhead 示例](scroll.md) 原样放到与最小宿主声明不同的 Dart 库。Widget 重建前后同一 State，安装计数 1；第一次接近尾部只读旧回调一次，换配置、离开再进入阈值区后只读新回调一次；卸载后观察表为空。1 项 / 3.58 s。只证明示例中的泛型继承、构造转发、监听及生命周期，没有用空壳 mixin 验收滚动功能。

## 5. 最后复核

对照文档内 A/B、D/E 两段源码与格式化后的临时测试，内容相同；再次顺序运行 4 项 / 6.41 s，均通过，类型计数和点击序列与首次一致。复核期间本仓前进到 `3f97481`：相对实验基线，event 目录未变，scroll 目录 4 个文件为样式导入调整（净增 4 行），直接构造仍为 73 处。本文的行数、代码行号与性能读数仍固定在 `ef141ce`，非对新提交重跑后的结果。
