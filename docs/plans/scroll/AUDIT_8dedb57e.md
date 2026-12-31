# Scroll 独立复审｜8dedb57e

**结论：上轮限定的 R1–R8 行为修复通过，整份 [API_REVIEW.md](API_REVIEW.md) 尚未完成。** 接手会话当时得到的范围是先处理八项行为问题，新增破坏性 API 另行确认；后来还按要求恢复了随内容滚动的 padding。这些待确认项不是上轮擅自漏做。本文不批准新增破坏性修改。

日期：2026-12-30。基线 `8dedb57e8f84c929b0f480b06e7a113a6f03c565`，在 [三构造计划](VIEWPORT.md) 实施**之前**。使用代码路径和符号定位；行号均指这个提交，不指以后改写的工作树。

## 1. 范围与证据

- 在交接前核对 `packages/core_widgets` 与基线无差异，隔离复制其 lib、test 和测试资源。未修改被测库、仓库测试或断言。复用本机 Flutter 3.50.3 / Dart 3.14.3；前端编译器启用断言编译分发入口，各文件以独立无头 flutter_tester 进程运行原 main。按测试框架末行及失败断言判定，不按进程退出码推定通过。
- 本次不是全仓重跑。[FINISH.md](FINISH.md) 的 5356 通过、2 项既有失败（IDE 字体、WinLabels）、164 个预览、47 项基准为**交付方历史记录**，不能算成本次独立数据。以下分组有重叠，不把 120 项、9 个对照探针与扩展反例相加计算覆盖率。
- 复测路径简写：`C = packages/core_widgets/lib/src`，`S = C/cores/scroll`，`T = packages/core_widgets/test/src/cores/scroll`。

| 本次原样运行的仓库文件 | 通过 | 执行耗时（不含独立编译） |
| --- | ---: | ---: |
| [index_regression_test.dart](../../../packages/core_widgets/test/src/cores/scroll/index_regression_test.dart) | 16 | 0.98 s |
| [axis_window_test.dart](../../../packages/core_widgets/test/src/cores/scroll/axis_window_test.dart) | 8 | 0.85 s |
| [padding_test.dart](../../../packages/core_widgets/test/src/cores/scroll/padding_test.dart) | 8 | 0.76 s |
| [page_view_test.dart](../../../packages/core_widgets/test/src/widgets/page_view_test.dart) | 56 | 1.98 s |
| [state_test.dart](../../../packages/core_widgets/test/src/cores/scroll/state_test.dart) | 9 | 1.04 s |
| [axes_test.dart](../../../packages/core_widgets/test/src/cores/scroll/axes_test.dart) | 10 | 0.96 s |
| [virtual/segments_test.dart](../../../packages/core_widgets/test/src/cores/scroll/virtual/segments_test.dart) | 7 | 1.06 s |
| [virtual/geometry_test.dart](../../../packages/core_widgets/test/src/cores/scroll/virtual/geometry_test.dart) | 6 | 0.85 s |
| **合计** | **120/120** | 各组均在 10 秒内 |

### 独立复跑最初的九个探针：9/9

| 项目 | 旧结果 → 本轮实测 |
| --- | --- |
| 对照 | 明确纵向拖动 (0,80)，自由拖动 (40,80)，仍正确 |
| R1 混排尾行 | 0 → 360；整页 max=900，行顶相对窗口为 0 |
| R2 嵌套锁轴 | 横向内层到尾 600，纵向父 X 从误移 70 → 保持 0 |
| R3 等价重建 | 偏移 X / maxX 从丢失 → 保持 250 / 500；Y=1800 |
| R4 行定位后恢复 | 卸载重挂从 80 → 1200 |
| R5 真实通知 | 定位 1200，偏移监听 1 次、旧 Observer 由 0 → 1 次，未变的范围 0 次。**不是 SDK 通知验收** |
| R6 固定留白 | 内宽 280，X=160 → 170；目标右边由外框 300 → 290 |
| R7 同值命令 | 行请求 true、偏移 1200 → false、偏移 0 |
| R8 翻页中途换宽 | 500ms 动画的 200ms 时换宽，页码 1 → 2，最终 1200px |

## 2. 对照旧计划逐项验收

| 阶段 | 判断 | 当前证据 |
| --- | --- | --- |
| P0 基线 | 行为对照完成 | 8 个旧失败场景均有提交测试和本次独立复测，正常场景未退化 |
| P1 Select | 未迁移，另行确认 | `C/base_widgets/forms/select/panel.dart:71` 仍传 adjust，`S/position.dart:292` 仍在提交尺寸时回调 |
| P2 状态与校正 | 部分完成 | 行请求互斥、终点通知与存储有修复；`S/state.dart:25` 的 correctBy 还是带 @internal 的类成员，只有主轴 dimensions 和同步 dimensionsOf，未提供稳定按轴尺寸订阅。另见 E4、E5、E7、E8 |
| P3 官方通知 | 未迁移，另行确认 | `S/index.dart:7` 仍导出 ScrollObserver，`S/state.dart:309,412` 仍依赖并隔断旧观察者。增量上报已修不等于切换 SDK |
| P4 刷新 | 未迁移，另行确认 | `S/state.dart:225–228` 仍是 refresh / closeRefresh，`S/refresh/refresher.dart:60–84` 仍有 show / close、_motion 与实例互斥绑定 |
| P5 缓存 | 未下沉，另行确认 | `S/scroll.dart:105`、`S/virtual/viewport.dart:483` 仍是全局预算。树行的共享宽度去重不等于缓存迁移 |
| P6 交叉行为 | 原定场景通过 | R2/R6/R8 与扩展的设备和吸附边界不是同一条件，不能据此保证所有场景正确 |
| P7 交付 | 上轮有阶段证据，全计划未验收 | 旧接口未变，三构造尚未开始；全仓两项旧失败与新扩展场景分开计 |

基线目前 `Scroll` 有 28 个具名参数（含 key）；恢复 padding 后，未来只删 adjust 和 scrollCacheExtent 会剩 26 个，不再使用旧计划中的 25。`6a93139b` 在 `VirtualList` 上新增可覆写的 `@internal sharedCrossExtent`，由树的 `_TreeRows` 覆写，属于包内约定而非语言级私有。后续复核公开 API 时也检查扩展、基类成员和回调，不能只查 export。

## 3. 新增扩展用例：同一基线独立执行两遍，结果一致

以下不是原 R1–R8 重复失败。E1–E7 是可观察的不一致，E8 是建议的原子发布规则，不把它写成旧 API 明确承诺。这里记录的用例处在临时测试夹具，未向正常测试目录提交红测。复现时使用 `EventEngin.root`、LTR、居中紧约束 300×500、无滚动条、普通 Scroll 使用 clamp；分页使用默认物理。每例独立挂载。

### E1 / E2：吸附阶段换宽，旧像素目标覆盖新页坐标（优先）

- **E1 程序翻页**：5 页，宽 300，从第 0 页线性 animateToPage(2)，时长 500ms。依次 pump()、pump(500ms)，**不要等 settle**，立即 pumpWidget 将宽改为 600，再 pumpAndSettle。到期 (页码 2, 600px, 活动中) → 改宽 (2,1200px,活动中) → 最终 **(1,600px)**。应保持 (2,1200px)。原 R8 是 200ms 时改宽，两者都要保留。
- **E2 手指松开**：同一分页配置，向左 drag 225，pump() 再 pump(30ms)，宽度 300→600。换宽前后比例均约 0.776，但最终 **(0.5,300px)**，应停在 (1,600px)。
- 查 [PageView](../../../packages/core_widgets/lib/src/widgets/page_view.dart) 的 `_animate`、布局期间端点换算和 `S/position.dart:382` 的 `_settle(0)`；[physics/motion.dart](../../../packages/core_widgets/lib/src/cores/scroll/physics/motion.dart) 9–24、57–68 的吸附弹簧保留旧目标，旧像素仍在合法范围内就不会按新几何更新。建议由分页层保留逻辑目标页直到真正停稳，改宽后使旧运动失效或重算坐标，不在通用内核引入页码。补手势接管、共享视口、未变宽对照。

### E3：列表末尾追加一条窄行，已测横向范围丢失

- Vertical + overflowX，100 行高 40，第一行宽 800，其余 300。滚到 (250,1800)，确认第 0 行已离窗。调用 `notifyItemsInserted(100,1)`，按相同序列尾部添加 1 行，itemCount 改为 101。稳定后 **(X,maxX) 从 (250,500) 变为 (0,0)**，Y 仍 1800；首行未删，应保留。
- 查 [virtual/internal/render.dart](../../../packages/core_widgets/lib/src/cores/scroll/virtual/internal/render.dart) 369–383，增删和 count 重置均清空 _lazyCross。建议保留未受影响条目的测量；删除或缩短真实峰值仍要能回收。补尾增、头插、删除峰值和同数量重排，不预建离窗行。

### E4 / E5：恢复路径的两个缺口

- **E4 系统恢复**：RootRestorationScope + 相同 restorationId，内容 3000×3000，两个方向都允许，纵向主轴保存 (188,302)。用 Builder 在 restartAndRestore 重新创建时改为横向主轴，确认产生新 State。实测 **(302,188)**，坐标互换；双轴应仍为 (188,302)。不是 PageStorage 场景。
- **E5 静止收缩**：同一 PageStorageBucket / PageStorageKey，内容高 2000 时 jumpTo(1000)，稳定后缩至 600，偏移被夹为 100；卸载，再以原高 2000 重挂。实测 **恢复为 1000 而非 100**。不同于已修的主动行跳转保存。
- 查 [state.dart](../../../packages/core_widgets/lib/src/cores/scroll/state.dart) 280–289、311–345、420–435：PageStorage 的双轴写物理 XY，系统恢复仍按主副轴读写；被动夹断在帧尾更新公开值，不一定触发保存。建议统一映射并在稳定后去重保存，兼顾旧序列化值、keepOffset=false、首次恢复和卸载时序。

### E6：接力跳过了轴限制，但未核对父级允许的设备

- 横向父 Scroll 的 dragDevices 只有 stylus，子横向 Scroll 只允许 touch。子宽 300、内容宽 900，父还有 800 宽后续内容。子先滚到尾 600；手指在子内连续向左 20、70，cancel 后稳定。子仍 600，**只允许笔的父层却移动到 90**，应为 0。
- 查 [position.dart](../../../packages/core_widgets/lib/src/cores/scroll/position.dart) 415–429 和 `internal/input.dart:58,197–200`。接力查找还需按本次设备核对候选，不能只检查轴和行程。加更外层允许触摸、笔输入和正常滚轮对照。

### E7 / E8：状态一致性

- **E7 同步重入**：offsetListenable 记录每一笔，第一次收到 1200 时立即 jumpTo(40)。外部 jumpTo(1200)。Listenable 实测 [1200,40]，祖先 onScroll **[40,40]**。`state.dart:255–265` 在 _move 触发重入后又读了新位置。应明确让过期事件失效或按提交快照交付，至少不能把同一终点重复报告两次。以后切 SDK 通知也要保留重入测试。
- **E8 产品规则待确认**：纵向 + overflowX，从零立即 scrollTo(x:100,y:200)，二维监听先收到 **(0,200)** 再收到 **(100,200)**。`state.dart:75–87,415–418` 分两轴同步发布。若采纳旧计划的原子语义，应只收到后者；不要借此把互相独立的拖动与动画全部延迟一帧。

## 4. 向实施会话交接

将 E1–E8 作为 [VIEWPORT.md 的 V6](VIEWPORT.md) 基线与回归参照，先区分是否由本轮改动引入。先处理会让用户看错页、错位置、丢范围的缺口；通知和恢复语义需明确后再冻结。不能用改预期、增加无意义 pump 或取消交互来隐藏问题，也不能把这些现象当作三构造引入的回归。涉及之前另行确认的接口变更，仍单列汇报。
