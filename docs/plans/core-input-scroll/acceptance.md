# 迁移与验收：怎样证明已经独立

[总计划与行数](README.md) · [历史与当前实测](evidence.md) · [事件](event.md) · [宿主](scroll.md) · [虚拟](virtual.md)

这是**未来实施的发布门槛**。只有[实测记录](evidence.md)列出的基线和小样已运行；本页其余数值均为预算或从旧断言提取的最低要求，不是新实现跑分。

## 1. 迁移台账

在基线根目录执行以下只读查询。首条按行统计，人工排除 `scroll.dart`、`two_axis_scroll.dart` 的两条构造声明，复查没有同一行重复调用；它不含只写 `Sliver*` 或只读位置的间接依赖。

```powershell
git grep -n -E '\b(Scroll|TwoAxisScroll)\.sliver\(' ef141ce -- '*.dart'
git grep -n -E 'gestureArena|GestureArena|GestureRecognizer|pointerRouter|pointerSignalResolver|\.recognizer\b|TapRegion' ef141ce -- 'packages/core_widgets/lib/*.dart'
git grep -n -E 'Scrollable|Scroll(View|Position|Controller|Physics|Activity|Notification|Metrics|Behavior|Context)|Viewport|Sliver|PageController|ScrollbarPainter' ef141ce -- 'packages/core_widgets/lib/*.dart'
```

| 直接构造调用范围 | 文件 / 调用 | 切换动作 |
|---|---:|---|
| core_widgets/lib | 6 / 7 | 下表首四组，含 Editable 两条分支 |
| core_widgets/test | 23 / 46 | 改为新宿主测试，官方互操作预期改成明确负控 |
| 根 test | 9 / 15 | 跨段选区、层级、虚拟挂载、文本解析与滚动条 |
| material2_ui/test | 1 / 1 | 验 Components 预设与本地覆盖，不再读 Flutter ScrollConfiguration |
| benchmarks/test | 2 / 2 | builder_performance、get_var/virtual_mount 改成独立树对照 |
| example/lib | 2 / 2 | pages/selection、examples/win/apps/desktop 迁移段和 padding；另查 home、refresh 的展示文案与 policy |
| **合计** | **43 / 73** | 每次切换以实际 HEAD 及工作树重扫，不将 73 当完整改动范围 |

下表路径相对 `packages/core_widgets/lib/src`。计入“直接”不代表只改这一行；同一功能的公开字段、测试壳和 README 一起迁移。

| 调用方 | 实施动作 | 必测行为 |
|---|---|---|
| 直接：cores/editable/state.dart:1244,1254 | softWrap → Scroll.virtual，非折行 → TwoAxisScroll.virtual，行段改 VirtualList.recycler；替换 EditableContentPadding / RenderSliverEdgeInsetsPadding，`rendering/line.dart:910` 查活跃槽；替换通知、ScrollableDetails、RenderViewport 语义 tag | 远行定位再显露 caret、IME 矩形、宽度变化、折行切换、placeholder、不会对停放行发事件 |
| 直接：base_widgets/data/tree/tree.dart:279 | SliverFixedExtentList + delegate → 双轴定高段；换横纵 driver | 展开/收起、宽树、滚动条范围、键盘选择保持锚点 |
| 直接：base_widgets/forms/{picker/column.dart:148,select/panel.dart:26} | 定长 builder 换自有段，替换持有的 controller 和 position | 初始项对齐、边界选择、焦点显露、短弹层正确收缩 |
| 直接：cores/{floating_toolbar/index.dart:219,menu/shared/panel.dart:98} | 纯常驻工具项走 Scroll(children:) 或 eager 段；菜单用 VirtualBox + 自有段 padding | 最大尺寸、横向工具栏、空列表、内外点击和焦点不丢 |
| widgets/page_view.dart、cores/touch_action.dart、base_widgets/data/preview.dart、forms/slider | 移除 Drag/SliverFillViewport/官方识别器；分页、滑选、缩放、边缘滚动按 Event 资格驱动 | 同轴多层起手、第二指、重挂、零消费、缩放升级、拖动与翻页冲突 |
| cores/selection/{core,box,docs} | auto_scroll 去掉 ScrollPosition/Controller 兜底与 resolver；registry 的 RenderNaturalSliver/SliverSelectionObserver、resolver 的 RenderViewportBase 换只读成员接口；IME/文档后端不识别 ScrollbarPainter | 跨段拖选、手柄、自动滚动、跳选与反向、卸载再挂、条上点击、无重复聚合 |
| base_widgets/data/table/viewport.dart:1035 等 | 双轴 port 替代 ViewportOffset 与 ScrollPosition 强转，移除通知兜底 | 行列各自窗口、固定列、表头与合计行、滚动条只覆盖数据区 |
| forms/input、overlays/drawer、navigation/tabs、overlays/menu_bar | 输入框及品牌透传字段改 driver；抽屉用有方向的自有协作协议；菜单/Tab 用自有 reveal | 单行横向、多行纵向、反向关闭、焦点逐层显露 |
| navigation/{scaffold,layout/app_bar}、cores/component、material2_ui | 自有观察域与 policy 取代 ScrollNotificationObserver/Scrollable.maybeOf/ScrollConfiguration，保留样式和平台注入 | 最近域、嵌套深度、滚过阴影、平台切换不重启刷新 |
| div/text、foundation/focus、popup/menu、工具栏、选区区域组 | [事件旁路清单](event.md)，替代 span 识别器、全局 router、TapRegion，不靠官方外部点击维持焦点 | 子字形、占位 Widget、鼠标悬停覆盖、ESC、平台取消、触摸转键盘、语义激活 |

更新 `cores/div/event/README.md`、`cores/scroll/README.md`、`widgets/page_view.md`、Editable/Tree 说明、包入口和示例。历史研究保留基线标记，不把旧结论误写成当前建议。根/核心/M2 的 test/support 与 benchmarks/support 都要检查 MountedSliver、旧控制器和启动壳。

## 2. 边界验收（P0 建立，P8 必须归零）

1. **源码与依赖**。按解析后的符号来源查所有生产 Dart、part、生成文件、show/hide、typedef、继承与泛型，而不是只查类名字符串。禁用 Flutter GestureArena、GestureRecognizer 家族、GestureDetector、官方 Drag、signal resolver、外接 pointerRouter、滚动宿主/视口/Sliver、Controller、Position、Physics、Activity、Context、Metrics、Notification、Behavior、ScrollbarPainter、KeepAlive 滚动链；不可把官方类型改个别名藏到 foundation。仅允许原始输入桥和底层 Widget/RenderBox、约束、绘制、焦点、语义、时钟等基础能力。禁用直接和间接恢复的行为，包括 TextSpan 代报名。测试的历史基线与独立官方对照单列白名单。
2. **出口**。用独立小应用分别 import `cores.dart`、`widgets.dart`、`base_widgets.dart`、`style.dart` 和 `material2_ui.dart`；校验各自 show 集合、静态签名和扩展点可命名性。正例：只经公开入口装载空底座混入、自定义段和自定义运动律。负例：`Scroll.sliver`、`TwoAxisScroll.sliver`、`SliverList`、`ScrollHostPosition` 不可见；显式引入 Flutter 后也不能传官方 controller/physics，不能互塞段和 Sliver；故意传 `VirtualBox(child: 官方Sliver)` 须在非盒接入时报错。负例由独立 analyzer fixture 验预期诊断，不把不可编译文件加入常规源码。
3. **真实树**。检查 Widget/RenderObject 树没有 Scrollable、TwoDimensionalScrollable、RenderViewport、RenderSliver、官方识别器等偷偷安装的节点。相同输入在无 arena、外部先赢、晚裁决三条路径下自有回调逐项相同；另有非 Core 对照证明外部探针确实有效。鼠标移入、移出、按住移动、静止重命中、平台默认滚动应答计数、路由中断、第二 view 正在拖动分别验证。不能只 grep 或只测裸状态机。
4. **资源**。记录 route、捕获凭据、pending input、timer、ticker、observer、端口、parked slot、未完成 Future 数。100 次挂载→拖动/远跳→重挂→移除，结束后归测试前基线；旧设备或旧代次不得触发新组件。刷新中的业务 Future 可继续执行，但不能持有已卸载宿主或二次回调。无活动时不保留最后一笔输入。
5. **迁移完成**。生产和普通示例中旧调用为 0；所有公开示例编译、无 `src/` 私有导入、无分支选择旧引擎；不以删除失败测试、加 ignore 或只测新 happy path 代替预期重写。所有基线测量和故障用例带版本记录。

## 3. 性能目标

### 3.1 可在无头回归中断言的工作量

| 场景 | 门槛与依据 |
|---|---|
| 仅 raw、仅 Tap、纯样式 | 自有 tap/drag/scale 参与对象分别 0/0/0、1/0/0、0/0/0；无关键盘、双击、速度样本按需分配。50 子节点空闲禁用访问 0，单一活动分支保持原 3 个访问。[allocation_test](../../../packages/core_widgets/test/src/cores/div/event/allocation_test.dart) |
| Event 深链 | 深度 1/10/100，各 1/2/5 指；稳定单指 Move 每宿主 raw ≤1、同一派生相位 ≤1，外部 arena 注册 0。按 10→100 层计，路线检查计数增长 ≤12 倍；无每层全链 contains/indexOf 扫描或逐 Move 复制整条候选表。 |
| 常驻 | 1,000 项内容与约束不变滚动 32 帧：新增业务 build、child.layout、挂卸载均 0；绘制和命中只访问相交项及必要固定层。虚拟缓存内不跨窗口边界的平移也要 0 新建、0 新测。 |
| 标准列表/网格 | 按[现有基准](evidence.md)的 400×600、72、250、12+32 帧，32 帧内业务构建/布局 List 各 ≤24，双列 Grid 各 ≤46；独立官方对照 +2 仍需满足。新增自然对自然、固定对固定，禁止调整负载求通过。 |
| 旧按需窗口 | [modes_test](../../../packages/core_widgets/test/src/cores/scroll/sliver/internal/modes_test.dart#L181)：该夹具首建 <30，builder jumpTo(10000) 后累计 <70，eager 为 1,000。按用例口径，不推广到任意高度。 |
| 类型表、固定段、远跳 | 重放双类型[探针 B](probes.md)，1,000/10 万/100 万首屏和等价重建分别 ≤32 次 typeOf，首屏业务槽 ≤12；缓存未换窗时 0 次 typeOf。百万固定项逐项几何槽 0；自然段首窗不分配 N 长表，记录首次及每次远跳新增块数与索引扫描数。固定尺寸跳至 90% 不访问中间项，N 增大 100 倍时固定段首窗业务计数不变。 |
| 自然段、瀑布流、复用 | 128 行块、72 高样本、同一 400×600 窗口，首窗实测块 ≤2，90% 远跳新增块 ≤3，分别记已测行与估值误差。[Masonry 原夹具](../../../packages/core_widgets/test/src/cores/scroll/sliver/masonry_boundaries_test.dart#L187)远跳新增索引 ≤80、构建 ≤160；[Recycler 原夹具](../../../packages/core_widgets/test/src/cores/scroll/sliver/list_recycler_test.dart#L443)存活 ≤活动容量+4。通用约束为闲槽 ≤配置总上限，显式保活单列。 |
| 稳定性 | 正常数据可见空洞、重叠、错误命中、反向回跳、同帧重复位移提交均 0；范围未夹断时稳定锚视觉误差 ≤1 物理像素；相同约束、子项未脏情况下同一帧同盒重复实测 0；一般负载补算 ≤2 次，退化样本单独报告。 |
| 选区与双轴 | [perf_guard_test](../../../packages/benchmarks/test/src/cores/selection/docs/perf_guard_test.dart)跳选访问 1–31、相邻 1–3，纯滚动新增文本聚合/范围通知 0。1,000×1,000 定长表，主体活跃格 ≤缓存行数×缓存列数，加固定行列并扣重；只滚 x 时 y 窗口不重建。 |

### 3.2 时间、内存和测量方法

- **同机 A/B**：A 固定旧提交，B 待验提交，独立进程，固定 SDK、设备、构建模式、DPR、字体、负载、缓存、输入轨迹。交替 AB/BA 至少 5 对，先预热再测；记录每轮 median/p95/p99 及最慢帧，比较各轮相同分位值的中位数。C 为完全独立的官方对照树，仅基准使用。不能把旧壳的官方段称作官方整树。p99 至少 1,000 个有效样本；32 帧冒烟只报告 median/p95 和计数。
- **事件**：分开测 Down+Up、稳定 Move、首个拖动、双指升级、取消、滚轮；空回调与真实业务两档。拟定 profile 空回调 10 层单指 Move p95 ≤100 µs，100 层 ≤500 µs；对同一 A 版本每一档 median 和 p95 回退 ≤10%，若 A 原本更快则双限取严。启动、布局和外部回调耗时另表。跟踪 bytes/input、GC 和无消费者开销。
- **虚拟**：1 千、10 万、100 万，定高/自然文本/双类型/网格/瀑布流，正反、横纵、首屏、相邻滚动、fling、拖条、90% 远跳、resize、上方插删。分别测首个完成布局、mount/measure、paint、命中与整帧。相同负载 steady 与 jump 的 UI p95 回退 ≤10%；十万项等价重建禁止 N 次读类型，即使墙钟更快也不放行。
- **设备帧**：P0 记录固定 60 Hz 与 120 Hz 参考设备型号、电源、温控和实际刷新率；使用同负载 profile 数据，预热 120 帧，分段采集累计 ≥1,000 帧。UI 与 raster 分开看，60/120 Hz 各自 p95 ≤12/6 ms、p99 ≤16.67/8.33 ms，单项超刷新周期帧占比 ≤1%。另报输入到呈现延迟和连续超预算帧。无对应设备或授权则标未验证，不能用 debug `pump` 时间替代。
- **内存**：固定段 N 从 1 万变 100 万，同一首窗、扣除业务数据和字体缓存，额外保留的内核元数据增长 ≤64 KiB；自然段记录已访问块/冷块、峰值和 GC 后保留，不能将真实已测历史藏在“槽少”里。空闲 100 次循环后存活实例回基线，若 GC 后内核保留量增长 >5% 且 >256 KiB，查真实引用路径。不以一次 process RSS 判泄漏。
- **回归处理**：每条数据带 `commit/sdk/mode/device/scenario/order/N/frames`、测量起止、原始样本及计数，留在 `packages/benchmarks` 对应目录。高波动、样本不足、吞帧或缺设备不算达标；先查 GC、编译缓存和输入等价性，再同条件重测。不可事后调宽阈值掩盖退化。

## 4. 多轮验证与发布顺序

| 轮 | 入口及新增断言 | 通过后才能继续 |
|---|---|---|
| A 事件 | `packages/core_widgets/test/src/cores/div/event/` 的 allocation、ownership_lifecycle、callback_order_contract、propagation_contract、dispatch_reentrancy、drag_velocity、scale_two_finger、scale_scroll；补主副键、长按、变换、迟到 Up、.start/.down、重入换绑、2→3→1 指、PanZoom、禁用与热重挂 | 手动壳不再 close/sweep；外部负控仍有效；已见 Down 终态守恒 |
| B 滚动 | `test/src/cores/scroll/` 下 box、nested、internal/wheel_handoff、smooth_pointer_scroll、viewport_decorator、refresh、scrollbar、semantics、parameters；再跑 page_view、page_view_pointer、page_view_reparent、page_view_semantics、touch_action | 四向、RTL、轮锁 499/500 ms、修饰键、嵌套反拖、零速释放、刷新取消、条拖、键盘/恢复与语义不依赖官方 |
| C 虚拟 | 迁移当前 sliver/ 与 internal/ 用例。小 N 固定种子随机插删/重排/改宽，List/Grid 与朴素全排对比，Masonry 验列内顺序和覆盖；0/1 项、全零、极高、跨段、间距边界、center、短收缩、反向尾贴和远跳取消 | 有界填充、同帧锚、焦点与选区、parked 不命中，通过复杂度计数 |
| D 真实业务 | 根 `test/src/cores/selection/` 的 nested_layer_matrix、virtual_mounted_selection 等，Editable、桌面预览、抽屉、表格、树、弹层与跨包 M2、普通应用和无头测试两种启动 | 切换内容类型、控制器和预设时无陈旧引用、无业务状态串行；API 负例命中指定错误 |
| E 发布 | 全部入口导出合同、根与各包静态分析、各包和根测试、独立对照基准、资源和设备报告 | 禁用清单归零；所有未迁移例子与测试已清点；无未经解释的失败，无遗留开关 |

**执行纪律。** 先在对应包目录逐文件 `flutter test --no-pub --concurrency=1 <file>`，不需要资源时可加 `--no-test-assets`，每个子集上限 10 秒，编译缓存另预热，不能以多次超时累计成一次“通过”。超时记录进程身份、命令和停点，确认归属再结束并检查残留；并行编译冲突用专属隔离副本。基础组件实施完成后，先确认各包依赖，再在根、core_widgets、material2_ui、benchmarks 逐目录 `dart analyze` 与 `flutter test --no-pub --concurrency=1`，example 分析并运行实际存在的测试。设备采样和长基准需另行安排，未经授权不启动前台应用。每轮失败记录最小轨迹、修复、重测与未验证项，不能只汇报绿灯数量。
