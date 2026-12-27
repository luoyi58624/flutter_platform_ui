# EventEngin 的按需能力与输入合同

[总计划](PLAN.md) · [成本和官方手势对照](budget.md)

## 1. 每个功能一处实现

目录相对 `packages/core_widgets/lib/`。`src/events/` 只放不可变配置及其生成文件，与 `src/styles/` 对齐。声明回调不需要创建引擎；实现按能力拆分，入口负责组装。

```text
event.dart                   配置入口
src/events/
  event.dart                 Event、EventConfig、键盘策略与回调签名
  event.g.dart               通用配置的 copy/merge
  base/table.dart            TableEvent、TableSelectionChange
  base/table.g.dart          表格配置的 copy/merge
  base/tree.dart             TreeEvent
cores.dart                   内核入口，导出 EventEngin 和回调详情
src/cores/div/event/
  index.dart                 引擎公开类型
  engin.dart                 宿主登记、更新、派发、取消与释放
  details.dart               类型化详情、认领和位移消费
  shape.dart                 监听位图与缓存
  pointer/                   原始输入、view 边界、命中路径与指针序列
  relay/                     独占、失权、接力与多指认领
  tap/                       按压反馈、点击、连击、长按
  drag/                      起拖、轴向、采样与收尾
  multi/                     焦点、缩放与旋转
  keyboard/                  按键、重复与键盘激活
  drag_pointer_lock.dart     拖动期间的指针锁
  browser_context_menu*.dart 平台菜单适配
```

`StopPropagation` 是 Div 的组件适配，放在 `src/cores/div/`。引擎不依赖组件业务配置，也不处理滚动物理。

## 2. 接住现有 55 个回调，不为未用功能买单

基线：[声明](../../../packages/core_widgets/lib/src/events/event.dart)和[五组位图](../../../packages/core_widgets/lib/src/cores/div/event/shape.dart)。保留已对外表达的意图，不要求逐字复刻旧内部类。

| 回调组 | 数量 | 何时才创建状态 | 不得发生 |
|---|---:|---|---|
| Pointer：Enter/Hover/Exit、Down/Move/Up/Cancel、PanZoom 三相、Signal | 11 | 实际 Down 才有按下序列；Enter/Exit 仅真实边界变化。Signal 为单笔；只监听 hover 不申请点击 | 仅 hover、键盘、焦点订阅不能误判成触摸手势。只有 cursor 也要能被追踪 |
| Tap：主键 Down/Up/Tap、Double/Triple 的 Down/完成、4 种其他键各三相、LongPress、TapCancel | 21 | 匹配按键才开候选；双三击才留历史；有长按才有截止队列；纯样式只留反馈 | 单击不等待竞技场或未声明的双击；无拖动不采样速度 |
| Drag：DragDown、自由/水平/垂直各 Start/Update/End/Cancel | 13 | 设备和按键通过且有有效组才建候选；连续轨迹用一根指针共享的定长样本 | 只有 DragDown 不得开拖动机；自由和轴向组互斥，不为 x/y 重建两份采样 |
| Scale：Start/Update/End/Cancel、RotationUpdate | 5 | 首指只保留必要位置和资格；第二个合格触点才分配多指集合。单指平移和 PanZoom 允许独立识别 | 两指不能创建两份缩放组；未声明旋转且不读角度时不做额外角度计算 |
| KeyDown/Repeat/Up、Focus/Blur | 5 | 主焦点输入；有激活键才记配对，有重复监听才分配节流表 | 不为只读按键注册 pointer，不让祖先重复激活 |
| **合计** | **55** | 只在相应输入实际发生时启用 | 不能以删回调达成体积或性能目标 |

**声明期**把能力编成少量整数掩码，沿用适合 Web 的分组方式。区分“接收 raw、需自身命中、需 hover 注解、需视觉反馈、需持续跟踪”，禁止一个 `isNotEmpty` 决定全部。默认配置逐字段合并：实例 → 全局 → 内建。显式 false、0、空设备集不是缺省。

**运行期**按需分配，不为所有宿主建立通用 Map、计时器、候选对象或空列表。单目标序列可内联第一个成员，第二个才扩展；仅当存在相应订阅时才构造对外详情。业务可保存详情，派发结束不可回收重写已经暴露的对象；认领、消费等操作必须核对活跃代次。无事件、无交互样式、无输入需求的普通盒子不建立 EventEngin。保留当前纯 hover 样式无需完整手势对象的快路径。

## 3. 一个输入的顺序

```text
Down / PanZoomStart
  → 从真实命中记录编成内到外的成员表
  → raw / 焦点默认动作 → DragDown 协商 → 按键与反馈 → 多指资格
Move
  → 逐个有效成员：自身 raw → 状态更新 → 认领/消费 → 后继资格
Up
  → raw 配对 → 交棒或结束 → 点击资格与稀疏甩动结算 → 多指收尾 → 关闭
Cancel / Removed / 永久离树
  → 失效标记 → 各自取消 → 释放锁、历史与引用
```

1. **身份**：view + pointer + Down 原始对象/代次；设备用于 Removed、hover 和轮锁。变换副本归同一原始事件。路径按命中顺序冻结，不能由最内层沿父节点补造 raw。成员表记录每项的宿主、变换、版本、已交付位和按阶段资格。只有键盘/焦点沿当前祖先查找。
2. **避免重复扫描**：旧 ownership.dart 在祖先 raw 到来时先找内层，再缓存并查找待交付记录。新桥已经拿到整条真实命中表，按阶段游标投递，事先记录“之前是否有可能独占的参与者”，不在每个 Move 进行 `hosts.indexOf/take.any/indexWhere/removeAt` 的嵌套扫描。需要保持旧 raw 顺序时先交付无需等待的前缀，再在处理每个被延后的成员前交其自身 raw。更新通过代次/标志跳过失效项，不在遍历中删数组中段。
3. **更新**：同形新闭包立即替换引用，不能依赖 Event 的形状相等判断整次跳过。已发出的阶段不重新发。结构变化只取消受影响能力，新能力从下个合法阶段加入，不补造 Down、不复活被截断参与者。回调可同步禁用、重挂、嵌入新输入或 dispose；返回后重验 route、成员和配置版本。
4. **异常**：业务回调边界记录失败、报告原始错误并保证必要取消；finally 完成当前信号应答和清理。不要只依赖最外层捕错，因为底层逐目标调用可能已截获异常。一个失效宿主不得阻断其他触点释放。
5. **观察和捕获**：焦点指示、弹层外部点击等按 view 注册只读观察，返回可释放订阅；不加入命中成员、不能阻止或再次派发。选区手柄等若需捕获，只有显式认领成功的宿主才能持有绑定当前序列代次的凭据；移出边界仍可跟踪，但不影响实时 hover。Up、Cancel、失权、离树均撤销，不添加第二条全局 Move 路由。

## 4. 接力不是竞技场

没有投票、竞价、团队、先报名或未来胜负回调。普通点击可以冒泡；连续输入默认按声明与余额协作；只有明确独占才缩小整条资格。以下四种行为互相独立。

| 操作 | 作用范围 | 例子 |
|---|---|---|
| `stopPropagation()` | 当前相位及依赖它的后继 | 阻止本次外层 Update，不让 Up 补回这次移动 |
| `preventDefault()` / `preserveFocus()` | 阻止默认行为 / 保留当前焦点 | 不等于停止冒泡，不扣位移；焦点保留在 raw Down 提出 |
| `consumeDelta` / `consumePrimaryDelta` / `consumeAllDelta` | 当前输入账，返回实际消费量 | 子控件到边界，把未用余量留给外层 |
| `bool eagerGesture({bool cancelSelfTap = false, bool allowScaleUpgrade = false})` | 当前指针或活跃缩放组 | 选区句柄、滑块等在实际副作用前独占。失败不得写业务状态 |

### 位移和三种交接

拟定详情方法：`Offset consumeDelta(Offset requested)`、`double consumePrimaryDelta(Axis axis, double requested)`、`Offset consumeAllDelta()`。返回本次真正扣掉的量，以便业务按返回值更新，不用再次推算。只有当前同步派发中的相应移动详情可写入账本；过期调用返回零，调试模式额外报告。对外保留本成员自己的只读快照，不让后续成员消费改写已经交付的详情。

- **同一笔接力**：全局逻辑坐标按 x/y 独立记账，`remainingDelta`、`remainingLocalDelta` 只读。消费必须有限、同向、不过量，局部余额使用相同变换由全局余额推导。例如三层都监听自由拖动 `onDragUpdate`：输入 (12,−40)，内层消费 (8,0)，中层请求 (0,−60) 实际得到 (0,−40)，外层只见 (4,0)。每轴满足原量 = 累计消费 + 未消费，误差 ≤1e−6。禁止内外分别根据原始 delta 再扣一次。
- **轴向不是自由拖动**：同一指针一旦公开某轴 DragStart，其余轴向监听者只有同轴才能参与；方向变化或 Up 时甩动补偿都不能补启动另一轴。自由拖动仍按自身资格判断。保留[锁轴回归](../../../packages/core_widgets/test/src/cores/div/event/drag_gesture_contract_test.dart)。
- **起手择主**：有行程才由控件在首个副作用前认领，零消费不夺权。普通协作不必 eager。祖先查询 `hasAncestorDragConsumer` 只看这条路径中仍合格的同轴参与者，可用后缀位图/有效计数，不能重走 Render 树。位移已经交给独占驱动后，失权成员不能靠剩余量重新获得资格。引擎不决定滚动容器的接力政策。
- **驱动指切换**：主指离开，另一合格同宿主触点可接手；保持同一逻辑拖动，重设局部基准和速度采样，不重复 Start、不产生位移尖峰。没有可接手触点才 End 或 Cancel。显式禁止交棒者、被截断者、已取消者不能被选中。多指升级与交棒分别测试。
- **[回调重入](../../../packages/core_widgets/test/src/cores/div/event/dispatch_reentrancy_test.dart)**：每笔 Move 先推进该指针的物理位置，再交付逐层更新。同一指针在拖动更新期间再次送入移动或抬手，要等当笔的父子消费和观察者通知完成，再按送入顺序处理，不等下一帧。两笔各移动 10，子级每笔消费 4，父级应分别得到 6 和 6；抬手再移动 1，双方累计偏移均为 21。父层在 x=20 时累计了 10，x=30 被子级截断，子级同步派发 x=32 的 Up，父层结束累计只能是 12，不能是 22。轻扫补发的起手方向也按本层未被截断的可见位移判断。
- **编号复用**：同号 Down 取代未清理路线时，先把仍在进行的拖动交给其他合格触点，否则取消。旧回调不能向新一轮认领、推迟起拖或释放反馈。取消时再次按下的，已生效的新路线不能再被外层那次按下覆盖。

### 同步认领事务

先验证所有相关触点均属于原序列、宿主仍存活且未失权；任一不合格则全部保持原样。成功先写完 owner、淘汰名单和允许升级的 scale 集合，再调用 loser 的取消回调。返回前复核 owner，若被回调移除则返回 false 且不复活 loser。重复认领幂等。

- raw Down 即认领：尚未收到 Down 的外层不再收到 Down，也不能单独收到 Cancel。TapDown 才认领：已收到 raw Down 的外层各收一次 raw Cancel。owner 退出后不移交给已取消者。
- cancelSelfTap 取消最终点击及相应连击，不吞本应配对的释放；allowScaleUpgrade 仅保留缩放资格。双指升级先对两条路径全量预检，再原子提交。已被外部保存的旧 details、hover、signal、键盘和超时点击不能认领新触点。
- 截断区别：raw Down 排除外层整轮；Move 仅该笔；漏收 raw Up 者单独取消。TapDown 截当前按键家族，不截其他原始输入。DragStart 可撤销已经启动的外层拖动；Drag/Scale 的 End 被挡时外层必须收到 Cancel。Scale 与 Rotation 的 Update 分开截断。取消通知不互相截断。

## 5. 各能力的专项边界

**点击与长按**：配对按压、激活资格、暂时出界三件事分开。主键默认移出取消、移回可恢复；显式 tapCancelDistance 永久失去本轮资格，其他键缺省 10 逻辑像素。按键组合变化、多键和 Web 右键菜单单独测。TapUp 不等于 Tap。保留反馈 0/100 ms、连击 300 ms、长按 500 ms 默认值；同一路线长按只设最近一个截止计时器，截止相同内层先调。仅当前节点的单击可等业务连击窗口，延迟完成不重新冒泡。删除等官方胜出的 pendingUp，不删业务双击等待。

**点击边界重入**：检查移动或抬手位置时，宿主可能同步禁用或退出。判断结果只对仍然持有这次点击的宿主生效，不能重复通知取消，也不影响仍有资格的祖先。触摸反馈的最短可见时长仍从按下计算；在途宿主随路线结清，抬手后继续显示的才单独登记，过期释放。

**拖拽**：用累计位移判意图，平局横向优先；区分按设备的轴向/自由阈值，保留 `setDragStartDistance`。默认 Start 基线为零，阈值之外才有有效 Update；主动拖动取消冲突点击，被动拖动允许 Tap。单根指针维护有界采样，短序列允许 Up 甩动补偿，但不追回截断或已消费位移。速度用自有值类型表示 px/s，采样基于事件时间戳，覆盖同时间戳、稀疏、零速、限幅与取消。

**多指与触控板**：每个合格宿主使用自己的局部坐标，在同一坐标系求焦点、平均半径与首对方向。触点加入、移除或替换时保留累计比例和角度并重设基准；初始跨度为零不能除零；角度跨 ±π 取最短差。2→3→2→1→0 不跳变，正常 End 在最后一指离开。PanZoom 不触发 Tap；position + pan、单次 panDelta、累计 scale 与 rotation 不混用，禁止 SDK 与引擎重复识别。

**鼠标与滚轮**：按 (view, device, 输入轴) 记轮锁，支持修饰键换轴、触控板连续小步和惯性取消。先查有效接收者，再按本次命中内到外探测；默认连续输入停顿满 500 ms、移出区域、解绑/禁用时解除，499/500 ms 各测一次。锁内撞边仍可截留，区分实际消费 0 和禁止外传。仅需要锁的接收者登记，普通 `onPointerSignal` 不自动霸占。部分消费的余量先供同域后继使用；只要已有有效消费、明确阻止或接管，就不能把整笔再交给平台。原始 respond 权限留在桥内，业务只拿事实；每笔信号最终应答一次。hover 不复用 Down 路径；静止时布局改变、按住移动、设备拔出均更新真实边界，样式状态不依赖业务回调是否冒泡。

**键盘、焦点和语义**：主焦点仅转发一次，保留外部节点既有处理器，按当前 Render 祖先派发。Enter 首次 Down 激活、Space 对应 Up 激活，保留 numpad、重复节流默认 100 ms、失焦取消和 preventDefault。Focus/Blur 保留来源与指针落点。语义点击/长按直接发相应动作，指针可为空，不额外合成 Down/Up。IME composing、候选词、输入连接和文本编辑仍归编辑器，不在每个 Render 创建 TextInputClient。

## 6. 生命周期不能靠 GC 猜测

| 时点 | 必须发生 |
|---|---|
| 临时 detach | 暂停交付，保留本轮真实身份和计时截止；同 view 帧内重挂重新核对边界，不能把新祖先加入旧 Down 路径。期间若发生物理终态，标记结清，不补点或复活。 |
| disabled、永久退出、跨 view、dispose | 先使资格失效，再结清 raw/手势、反馈、长按、延迟点击、按键、捕获、轮锁、焦点监听、设备索引。重复调用不重复 Cancel。无活动宿主不扫描整棵子树。 |
| 系统 Cancel / Removed / 路由遮挡 | 按 pointer 或 view/device 定位受影响序列；Removed 不假设 SDK 清了持有路径。必要时用底层取消清缓存并以代次忽略第二次终态；不全局 reset，不干扰另一个 view。 |
| 最后一个成员离开 | 立即释放可释放的路径、采样和输入引用，不等下一个 Move。合法延迟任务只留最少数据；任务结束或配置撤销后归零。 |

每个见过 raw Down 的成员只收一份 raw Up 或 Cancel。已 Start 的手势只以 End 或 Cancel 之一结束。**成员生命周期按真实身份，不按列表下标或复用后的 Render 地址推断**；回收槽换业务记录前必须先 cancel 并切换代次。
