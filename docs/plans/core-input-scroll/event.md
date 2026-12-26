# Event：原始输入、同步认领与滚动接入

> **实施入口已改为 [EventEngin 专项计划](../event-engin/PLAN.md)。** 本文保留早期调研；引擎命名、接入、功能拆分、代码量与性能验收以新计划为准。

[总计划](README.md) · [实测与 SDK 切口](evidence.md) · [滚动协议](scroll.md)

## 1. 去掉的是谁的决定权

不再有“Div 全体先赢 Flutter，然后某个 Div 再赢全体”两轮结果。不以全局 EagerGestureRecognizer 抢赢、不造空 arena、不靠先报名、不等微任务 sweep。**路线不是赢家**：普通父子点击仍能冒泡；只有显式独占、默认手势互斥或停止传播才收窄参与范围。外部识别器是否存在、谁先赢、是否结算，均不是状态机输入。

### 应用启动与命中边界（拟议，破坏性）

```dart
void main() {
  CoreBinding.ensureInitialized(); // 必须早于任何创建 WidgetsBinding 的调用
  runApp(CoreInputRoot(child: MyApp()));
}
```

- `CoreBinding` 继承宿主 binding，用 `CoreInputBinding` mixin 提供派发切口；测试入口在 `testWidgets` 安装默认 binding 之前创建同 mixin 的测试 binding。已有不支持该能力的 binding 时明确报错，给出启动顺序，不回退到竞技场。业务不需要手动喂路由。
- `CoreInputRoot` 按 view 注册唯一输入根，覆盖本 view 的正文、菜单、浮层及空白；通过根的生命周期和 viewId 注册，不以某个 Div 命中才临时接管页面。独立的非 Core view 不装这条路径。重复根、换 view、卸载、热重启有显式检查和清场。
- 保留平台原始包、重采样、Flutter 原始命中及矩阵、绘制树和帧调度。在 Core view 的 `hitTestInView` 取得原始结果，按原序只写入**允许的输入目标**，排除末尾 GestureBinding 目标和外来手势目标；`dispatchEvent` 只负责批次、渲染层鼠标跟踪与原始交付、末尾推进。用 `BoxHitTestResult.wrap` 和 `addWithOutOfBandPosition(rawTransform: ...)` 为盒目标构造同局部坐标的新记录；非盒目标提供保留业务数据的 entry 工厂。不能把旧 entry 再 `add` 给另一个 HitTestResult 重写 transform。用显式 `CoreHitTarget` 或受控登记表标记 Div、内联文字、滑块、条、遮罩等；不能只筛 RenderDiv。对非 Core 目标不作事件兼容，开发态诊断可疑的外部交互宿主；原生 platform view 单列为不支持的嵌入边界，不声称能阻止系统原生手势。
- Down/PanZoomStart 缓存筛过的路径，Move/Up/Cancel 沿该序列复用；Hover/Signal 用当次命中，mouseTracker 对按住移动可能重命中，须只登记自有 hover 注解。Added/Removed 的空路径单独交给自有设备表，保留必要的鼠标跟踪更新，不把空结果误当成切回 SDK 的条件。平台 cancel 可能只含 pointer，先用活跃指针映射找真实 view；Removed 还要按 view/device 结清对应触点。view 退场后，在途序列丢弃后续输入直至终态，不移交新树。
- 每次输入都用 `try/finally` 收束一个 batch。普通手势只在命中投递结束后推进一次；signal 汇总完成后**只应答一次**，不再交 SDK resolver。按批次隔离回调异常，当前序列按取消结清，不阻断其他指针。覆盖原始 hit、translucent 穿透、多目标同原事件、空白根、遮罩、焦点、硬件鼠标进入/离开。计数确认没有每个 Move 复制一整条新路径。
- [独立小样](probes.md)已验证基本路径过滤、坐标、对照组与单次滚轮应答；它不是最终绑定实现。**P1 阻断项**：真实测试壳初始化、框架内部全局观察（焦点、鼠标、外部点击）、view 生命周期、Web 默认动作不能靠这个最小样例推定。先做真实树灰盒测试，再切换产品入口。

### 过滤一次 path 还不够

1. 本机 SDK `rendering/binding.dart:453–473,575` 对按住的鼠标 Move 和静止帧会再做命中。两者也要走上面的命中入口，不依赖标为 visibleForTesting 的 initMouseTracker。覆盖 mouse / stylus 的 enter、exit、光标及设备移除；不能让外部 MouseRegion 通过布局变更绕回来。检查首次 hover、按住移动、静止时弹层覆盖和滚动换行四条路径。
2. SDK 原始命中缓存按 pointer 而非 view 建索引，Removed 本身不清除 Down 缓存。入口要求在途 pointer 全局唯一；设备移除或宿主退出时，为仍持有原始路径的 pointer 安排一次底层 cancelPointer，保留结束标记拦住重复 Cancel，不能全局 reset。用新增设备复用编号与另一个 view 正在拖动做反例。
3. SDK 逐目标派发与现有 dispatcher 都能先截获异常。Core 目标入口和业务调用边界要在上报错误前设置批次失败位，不能只依赖最外层 catch。平台原件只归桥持有，signal 暴露不含 respond 权限的事实快照（包括 originalEvent 入口），finally 读失败位和已提交的账应答。
4. 路由切换不能依赖 Flutter Navigator 的 Listener 帮忙取消。Core 根注册可见域，push/pop、遮罩与窗口失焦按域取消；键盘/指针切换独立更新焦点高亮。无障碍 tap/longPress 单独接入区域组，不伪造物理 Down，也不重复触发“点击外部”。

## 2. Event 形状与兼容决策

```dart
Div(
  event: Event(
    config: const EventConfig(dragStartDistance: 8),
    onTap: (e) => openRow(),
    onHorizontalDragUpdate: (e) {
      final dx = e.remainingPrimaryDelta(Axis.horizontal);
      final take = previewSwipe(dx); // 只读；边界不动则留给外层
      if (take == 0) return;
      final used = e.consumePrimaryDelta(Axis.horizontal, take);
      if (used != 0) applySwipe(used);
    },
  ),
);
```

- 保留 `Event` / `EventConfig`、形状掩码、按字段默认值、`onPointer*`、`onTap*`、侧键/双三击、长按、自由/轴向拖拽、缩放旋转、键盘与焦点系列。相同形状只更新闭包，结构改变才重新核对候选；显式 false/0/空设备集不能被默认值覆盖。
- 保留 `stopPropagation()`、`preventDefault()`、`preserveFocus()`、`consumeDelta/consumePrimaryDelta/consumeAllDelta`、`hasAncestorDragConsumer`。分别控制后继交付、默认行为、焦点、位移余额和同一路线的有效祖先查询，互不代替。余额改为只读，消费方法返回实际钳制量（单轴 double，双轴 Offset）。上例是**协作拖动**，不调用 eager，余量可被后继处理。
- `GestureDetails.eagerGesture({bool cancelSelfTap = false, bool allowScaleUpgrade = false})` 保留调用名，拟返回 `bool`：仍然持有才 true，失效、迟到或失败 false。已有忽略返回的调用需审查是否先做了业务副作用。独占者必须 `if (!e.eagerGesture(cancelSelfTap: true)) return;` 后再写业务值。键盘、hover、signal 和迟到双击不认领指针。内部 scroll 用同一事务的批量入口，不能每个祖先各调用一次。
- 对外仅保留原始事件/设备等事实；公开签名不出现 Flutter Drag、GestureRecognizer、GestureArena* 或官方拖拽详情。`DragEventDetails.velocity` / `ScaleEventDetails.velocity` 改成自有 `InputVelocity`（`Offset pixelsPerSecond`），速度采样和 slop 封在自有策略；使用受控时钟与每指环形样本，保留稀疏甩动和限幅回归。生成文件从声明重生，不手改。
- 富文本拟用 `EventSpan(text: '帮助', event: Event(onTap: ...))`。只把字形命中范围映射到自有内联目标，样式复制保留内联 ID；占位 RenderBox 优先。普通 InlineSpan 可供排版，带官方 recognizer 的输入明确拒绝，不静默复用或转抄；语义点击转到同一自有目标。

## 3. 一次物理输入的执行顺序

```text
原始 batch → 收集有资格的真实 hit（内 → 外）→ raw 交付/按需延后
           → 按相位推进候选 → 纯探测 → 认领并结清 loser → 有效动作
           → 默认动作/滚轮应答 → 终态释放
```

身份 = view + pointer + down 原始对象/代次；设备标识用于移除和轮锁，不能用 pointer 整数跨轮认领。状态分三条正交轴：生命周期 collecting → tracking → ending → closed；所有权 shared → owned → retired；手势组各自 candidate → active → ended/canceled。不要以“未赢”表达“未开始”。计时器、帧任务和延迟回调捕获代次，不保留整颗树。

| 输入 | 处理与不变量 |
|---|---|
| Down | 以 `original ?? event` 去重，内到外单次 raw；按下期间就能认领，后来命中的外层若已失权，既不得 Down 也不得补 Cancel。冻结成员后 DragDown 协商 → TapDown/反馈 → 连击与长按截止 → scale 点登记。没有声明的候选不创建；纯样式仍可 press。 |
| Move | 逐成员确保 raw 早于自己的派生；可能被内层独占的祖先 raw 延至本成员真正处理前，不能按祖先树重播。先核对是否实际收到，再判 tap 边界、已在拖拽的 update、scale/rotation、尝试新拖拽。被跳过的位移只同步采样基线，Up 不追回。 |
| 多指 / PanZoom | 双指按每条路线共同资格预检；触点增减重置焦点、跨度和角基准，不重置累计倍率/角度，最后一指才正常 End。PanZoomStart 不发 Tap；累计 pan 与每次 panDelta 分开；缩放和旋转各自截断。主指交接仅可选未退役的同宿主触点，分页默认单主指。 |
| Up | 未收到 raw Up 的成员取消；停计时，求速度与交棒，结束拖动，重核 tap 边界、稀疏 fling 补偿，交付配对 TapUp 和有资格的 Tap，释放 scale，再关路线。不再有等待官方胜出的 pendingUp；只留业务双击时间窗，延迟点击不再冒泡。 |
| Cancel / Removed / 失活 | 已见 raw Down 的成员恰有一次 raw Up 或 Cancel；未见 Down 不凭空 Cancel。真实取消先 raw 再按既有 drag → scale → tap 清理，单成员 drop 保留其自身顺序；started 手势只能 End 或 Cancel 其一。失焦、禁用、dispose、路由隐藏、设备拔出要清悬挂任务；同 view 的暂时重挂按身份保留，换 view 取消。 |
| Hover / Signal | 不建立 Down 路线；全局观察默认只读。滚轮先读取已有锁，再用真实命中和已消费余额探测；选区、预览、滚动共用一份消费记录。非零信号被明确阻止、接管或有效消费则禁止平台默认操作，否则允许；零位移不意外吞掉默认动作，惯性取消单独处理。 |

### 认领事务

1. 收集本次涉及的所有路线和候选；校验指针代次、owner、存活、已截断家族、scale 升级许可。缺任一条件，**零修改、零通知**。
2. 同步写完全部 owner、retired、准许升级者和待清理资格。首个有效 owner 优先；同主重复请求幂等。失效 owner 不复活 loser；冷启动时以后加入的成员也要核对 owner，不能只查已有 retired 集。
3. 在任意业务动作前结清旧成员。先写状态再调用 Cancel，回调可能移除 owner、换回调、重入新指针；每个出口复核代次和存活。若 owner 在通知中消失，返回 false，不执行原动作，不能把权力回授给已取消者。
4. `cancelSelfTap` 取消最终点击及其连击资格，不吞真实的配对释放；`allowScaleUpgrade` 仅保留合格的缩放候选，不能恢复其 raw 或 drag。双指升级先完成两指原子提交，再逐个取消旧驱动。任一路失败另一指不受影响。
5. raw Down 时 `stopPropagation` 排除外层整轮；raw Move 只截本帧。TapDown 截本键家族，DragStart 截后继并取消已启动的外层拖动，Update 只截本次，End 被挡者收 Cancel。长按保持默认 500 ms、连击 300 ms、触摸反馈 0/100 ms 和按键重复 100 ms 的现有可配置语义。阻止默认动作不自动阻止冒泡。

### 与滚动的唯一交界

命中链中每个 Scroll 声明内部 drag 候选和只读探测器；Event 只认识“能否接受本方向、提交后由谁处理、释放/取消”接口，不知道 Scroll 的类型。子控件先消耗后，滚动只能看到剩余量。过阈值时按累计方向锁轴并选定**一个**驱动、快照显式协作链，预检非零消费（或有意义的回弹/刷新），再认领。外层协作是 driver 的参与者，不是被取消后重新冒泡的手势。消费收据只回写一次；已锁定的普通祖先不再用同笔余量起拖。详见[分账算例](scroll.md)。

过阈值不等于已消费。默认 `.start` 当笔 DragStart 的 delta 为 0，只保存累计方向和候选；第一笔可消费的非零 update 才提交独占。若策略是 `.down`，起手可用未被挡住的累计量，当笔入账一次。稀疏 Up 补偿必须同样先探测；已被截断的移动和已归零的 slop 不可凭速度补回。起手后第一笔反向移动也不能篡改累计起手方向。

## 4. 删除与替换清单

| 现有路径 | 迁移后 |
|---|---|
| div/event/pointer_route.dart | 删除 ArenaMember/Entry、`_accepted/_rejected`、`claim/_resolve/acceptGesture/rejectGesture`、`_registerDrag/_waitingFor/_dragRoutes` 及对应 router 清理；每批末统一调用序列推进。 |
| ownership、tap、drag、scale、dispatcher、keyboard | 删等待官方裁决的 pendingOwner 与失败回放、`pendingUp/firePendingUp`、长按让给官方的分支；保留同批延后 raw、双击业务计时和 reentrant revision。交棒/缩放查自有资格；时钟不再从 GestureBinding 取。 |
| widgets/page_view.dart；cores/touch_action.dart；base_widgets/data/preview.dart；scroll/scrollbar/view.dart | 替换轴向 DragGestureRecognizer、两个 OneSequenceGestureRecognizer、EagerGestureRecognizer。分页走宿主 mixin；滑选保留滚动优先/长按接管；预览仅在能平移或缩放时接管；滑块确实命中且可交互才独占。 |
| dispatcher.dart、scroll/position.dart、selection/core/auto_scroll.dart、preview.dart | 四个 signal resolver 注册点全部撤掉，只有桥能回应平台。父子轴锁、修饰键与平滑轮不再次消费。 |
| selection/core/{interaction,session}、selection/box、slider/interaction、menu/desktop_interaction、popup/{hover_intent,internal/pointer_scope}、foundation/focus/indicator | 私接 pointerRouter 改为按 view 注册的只读观察或绑定代次的捕获凭据；回调不得代替命中回放。释放时断开凭据，空闲无常驻指针表。 |
| 文本与 TapRegion 家族 | 替换 span 命中与复制；工具栏、下拉、菜单、选区、编辑、KeepFocus 的区域组改成自有命中集合，支持内外点击与焦点保留。当前普通 TapRegion 不等于主动报名，但过滤路径后不能继续依赖其运行。 |

最终检查既要有纯序列测试，也要有真实变换树和外来识别器负控。仅把 [dispatcher_test_host.dart](../../../packages/core_widgets/test/src/cores/div/support/dispatcher_test_host.dart#L85) 的 close/sweep 删掉、保留会自行结算的测试壳，不能证明独立性。
