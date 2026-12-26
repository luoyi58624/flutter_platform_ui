# 虚拟视口：用段、盒和几何事务替换 Sliver

[总计划](README.md) · [宿主与 driver](scroll.md) · [实测问题](evidence.md) · [验收](acceptance.md)

## 1. 声明是数据，不是第二套 RenderSliver

```dart
Scroll.virtual(
  centerKey: const ValueKey('after'),
  anchor: .4,
  segments: [
    VirtualList.builder(
      key: const ValueKey('before'), itemCount: past.length,
      itemBuilder: buildPast, estimatedExtent: 64,
    ),
    VirtualList.builder(
      key: const ValueKey('after'), itemCount: future.length,
      itemBuilder: buildFuture, estimatedExtent: 64,
    ),
    VirtualBox(child: footer),
  ],
);
```

- `VirtualSegment` 是不可变配置，含稳定 key、padding、布局规格与子项来源。**不继承 Widget、RenderObjectWidget 或 RenderObject**。不读 SliverChildDelegate，不接受“普通 Widget 猜一猜是不是 Sliver”，不提供 fromSliver。业务叶子仍用 Widget 构建 RenderBox；收到非盒渲染子项要在接入点报告段 key 和 index，禁止自动包装。
- `VirtualBox(child: ...)` 对应单个常驻盒；`VirtualPinned(child: ...)` 支持段头吸顶、下一头推走，视觉投影不改变文档顺序。内边距是段字段，固定装饰由 viewportDecorator 或宿主装饰槽提供。eager 与只建窗口的声明必须显式区分。
- `VirtualList`、`VirtualGrid`、`VirtualMasonry` 各提供 `children` 默认构造、`.builder` 和 `.recycler`；List 另有 `.separated`，末项后无分隔符，语义与定位只计业务项。separated 用 `max(0, 2N-1)` 个物理槽，业务 i 对应 2i，后继分隔 2i+1；即使正文固定、只要分隔符自然测量也走稀疏索引。保留 addRepaintBoundaries、addSemanticIndexes；保活改为自有声明。List 支持自然、`itemExtent` 固定、`estimatedExtent` 估算、spacing、stretch、交叉轴居中。固定值和估值不能混称。
- Grid/Masonry 沿用 crossAxisCount / itemWidth / minCrossAxisExtent / maxCrossAxisExtent 四选一，双向 spacing 可分设。Grid 自然行高取同行最大值，或 mainAxisExtent / aspectRatio 定长。Masonry 仅自然尺寸，多列独立，不为复用 Grid 强加行高。参数必须有限、间距非负、列数和固定尺寸为正，横向与 RTL 同样适用。
- `VirtualCache.pixels(250)` 默认前后各 250 逻辑像素，可选 `.viewport(factor)`；仅控制预布局，不能让缓存项参与实际点击。半开区间 `[start, end)`、逻辑像素，只有输出到绘制层时才按 DPR 对齐，前缀和不逐项四舍五入。
- 第三方扩展用 `VirtualSegment.custom(layout: VirtualLayoutSpec, items: VirtualItems)`，布局只拿下述尺寸与索引接口。自定义吸附、条、刷新属于宿主 mixin，不得要求第三方再实现一个滚动容器。

## 2. 公开布局协议和内部边界

```text
Scroll.virtual → SegmentPlan → 每段一个 VirtualLayout
                         ↘ 统一的虚拟 RenderBox + 对应 RenderObjectElement
                            ↕ 布局回调中按需申请、布局和释放盒子
                       VirtualItems → eager | builder | recycler
```

一个虚拟宿主只产生一个内容视口，而不是每段一个自带位置的子视口。段不持有运动时钟；布局算法不拿 BuildContext、Element 或 controller。

| 对象 | 输入 → 输出 / 约束 |
|---|---|
| `VirtualLayoutSpec.create()` | 不可变规格 → 仅属于该段本次挂载的布局实例。换不等规格、轴向、有效宽度或布局版本时失效，不能跨宿主共享实测。 |
| `VirtualConstraints` | direction、crossDirection、crossExtent、viewportExtent、段内 paint / cache 半开区间、DPR、revision。坐标在段内，不暴露 SliverConstraints。 |
| `VirtualLayout.sync(count, constraints, changes)` | 处理追加、删除、失效与配置变化；返回新的估算范围，不调用 itemBuilder。 |
| `window(start, end)`、`unitOf(index)` | 返回相交的升序区间集、测量单元。List 为单项，Grid 为完整行，Masonry 允许非连续索引。不得用 [最小,最大] 强行补齐稀疏区域。 |
| `constraintsFor(index)`、`measure(index, size)` | 给出 BoxConstraints；外层布局 RenderBox 后提交实测，报告哪些几何受影响。不允许布局算法直接挂载子树。 |
| `boundsOf(index)`、`anchorAt(offset)`、`extent` | 段内未投影矩形、可锚定业务项和段总主轴范围。支持未测项估算，必须能区别真实/估算；仅修改几何无需二次 child.layout。 |
| `VirtualItems` | 公开 eager / builder / recycler 配置，支持 itemCount、业务 key 映射、结构类型、按需保活、revision 与局部变更。对内 ChildSource 的 begin → prepare → layoutChild → end，以及 parked 集不暴露。 |
| 内部 `ViewportFrame` | 原子提交 viewportRect、contentBounds、合法像素、补偿、当前窗口、条目矩形、绘制层序与裁剪。只读能力对外提供 `isActive`、`rectOf`、`visibleRanges`、`reveal`；滚动无需为所有条目复制快照。 |

新协议不是把原字段机械改名：没有逐个 Sliver 传递 remainingPaintExtent，没有子节点写 scrollOffsetCorrection 后让父视口从头重跑的协议。布局统一解算、按单元测量、提交一次几何。

## 3. 索引和成本模型

设 S 段、N 业务项、W 窗口内项、Δ 新进出项、C 列、P 已分配测量块、B 每块容量（首版试 128）。下列复杂度是设计目标，必须以计数器证明；不含业务 builder 自身任意开销。

1. **段目录**：保存每段计数、语义前缀、总长度、间距和稳定身份。段总长用前缀树，查询/单段修正 O(log S)，初建与完整段表替换允许 O(S)。按 key + 布局种类生成差量；无 key 只对同位置同种类复用，重排要求 key。先定位首段，再遍历真正相交的段。常驻资格按区间登记、只在结构变化时增删；每 tick 禁止扫描全部 eager 条目或所有段。
2. **定长 List/Grid**：令行高 h、行间距 g、行数 R。空段正文长 0，否则 `R*h + (R-1)*g`；行 r 起点 `r*(h+g)`，反查 floor 后核对间距及边界；固定格行数 `ceil(N/C)`。每段几何 O(1) 参数（要求间距/分隔也已知），不建 N 长度的尺寸、类型、Key 或 Widget 表。固定项照常在盒约束下布局，不能拿“零逐项索引”冒充“零 child.layout”。
3. **自然尺寸**：不用 `List.filled(N)`。一棵按行数和长度聚合的平衡顺序树，初始一个未测 run；在访问处拆出 ≤ B 行的实测块，块内维护已知数/已知和及小型前缀树，相邻未测 run 合并。节点长度 = 已知和 + 未知数 × 段估值；gap 参与下降比较而不是外层二分重复 prefix。查询/更新 O(log(P+1) + log B)，块分裂另付 O(B)；按连续窗口走游标。局部插删切开边界并复用未变子树；不能把后面每项序号加一。全量换序或宽度变化可废弃已测块，费用随已建结构而非未访问 N 增长。
4. **估值和类型解耦**：先以显式 estimatedExtent 或段默认正值估计，首个有效实测可更新段级基值，不跨段污染。只有将进窗口/需验证的槽才调用 itemType，逐批缓存；同类型样本只改善已打开块的估值，不为得知远处类型扫描未建项。零尺寸是当前项真实值，不让整个未知 run 估成 0。类型变化使对应槽失效；无局部 patch 的数据换代重验当前窗口，不能默认闭包相等表示数据相同。
5. **Masonry**：延用 [当前双向片段思路](../../../packages/core_widgets/lib/src/cores/scroll/sliver/masonry.dart#L270)。每列维护已知有序矩形和局部前沿，向后选最短列，向前从已有列头补。远跳由分段估值播种局部岛，按列相交区间取并集，连接时保持已显示卡片的列和锚；缓存触顶不重排，实际到头再归齐。变高只推同列后继，变列数重建受影响几何。不承诺未知前缀下与从零全量最短列排布完全同构；验收是无重叠、无漏项、已见区稳定、远跳不遍历前缀。若每列存 K 个有序片段，逐列二分再全局排序，窗口查询预算 O(C·log(K+1) + W·log(W+1))，变高传播最坏需扫该列已存后继，不能套用 List 界限。冷岛初始上限 16 个/段，超额保留范围汇总和受保护锚，其余按最近访问淘汰，分别测命中率与重测成本。
6. **空间上限**：固定段元数据 O(S)，自然段 O(S + P·B)，另有在树槽、保活、回收池和列片段。全程遍历自然高度后测量数据最坏仍可 O(N)，不能宣称恒定内存。首版按已访问块计量，预算超限压缩冷块为长度汇总，保留关键锚、段总量和可重测身份；淘汰不引发当帧跳变。未访问区不逐项预存。零高连续项或极小项可能使几何相交项趋近 N，单独测退化，不用普通 W 门槛掩盖。

## 4. 帧内事务

1. **快照**：保存前帧首个稳定实测业务项 (segmentKey, itemKey/index, 轴向局部相对位置)、尾部贴靠状态、待处理 patch、旧几何的版本。先把插删同步给 selection/焦点/定位身份，再应用段 diff。删除锚项时优先后继，末尾才选前驱；空段找下一段，空表归合法原点。
2. **计划**：解方向、padding、可用宽度、列与估算范围。当前 viewport 内、前后 cache、常驻、pinned、显式保活、选择锚/焦点和 reveal 目标分别求区间再并集。**选择两端不能把中间十万行一起挂载**。保活可停放而不进入 paint 集。
3. **测量**：在允许的 RenderObject 布局回调与受控 BuildScope 内先腾出离窗槽，再按缺失单元请求 RenderBox，先测 reveal 目标或估值样本，再填剩余可见区。Grid 整行按序提交，完整行才发布新行高。父级等价重建保留实测和槽，标脏子项先测，纯位移不更新业务项。
4. **同帧修正**：在统一逻辑主轴上令目标锚起点为 a，坐标原点偏置为 o，位置为 p，锚相对视口距离 `r = a - o - p`；以捕获值 a₀、o₀、p₀ 为基线、提交前未补偿位置为 pLive，`p' = clamp(pLive + (a' - o') - (a₀ - o₀))`。相当于 r 还要扣除捕获后发生的输入/惯性。p₀=100、惯性 +12、上方插入 +20 应得 132 而非 120；补算始终对同一基线求差，远跳弃旧锚。若 a 已经从反向逻辑起点量起，不要再翻一次；若存储的是物理正向起点 x，则反向用 `a = total - x - itemExtent`。比如前方 +20、o 不变，p 同帧 +20；中心段之前插入若 a、o 同增 20，p 不变。修正后重定位盒、更新绘制投影和运动起算点，不 post-frame jump、不重放 pre/post、不合成用户滚动。
5. **优先级**：有效显式定位 > 滑块/持有输入基准 > 越界/刷新间隙的物理约束 > 显式 pinToEnd 且原来在尾部 > 稳定业务锚 > 普通范围钳制。用户新输入先取消旧定位；轴向拉伸只改变投影，不把拉距当行高。默认不追尾。追加、prepend、reverse、缩放和 fling 都要跑。
6. **收敛**：重算实际可见窗口，只补这轮新增或约束变化的单元；每轮必须减少未测项或缩小误差。普通场景目标首算 + 至多 2 次补算；不足时优先填真实可见区，放弃预取，记录 underflow、补算数、未覆盖范围。连续零高等极端场景设分批扫描上限，保留已验证画面并续帧推进，不提交带错误命中/语义的假完整帧；正常负载任何可见空洞、无限循环或每帧全量重测均不通过。
7. **提交**：只在最终框架内发布新范围、像素、选择映射、实际可见集合和装饰几何。只有窗口越过预布局边界、数据变化或子项标脏才重新布局；缓存内平移只标 paint 和必要 semantics。即使跳过 layout，也要按最新 pixels 刷新投影、pinned、实际可见区、命中、语义与可见性订阅。单连续窗口平移对槽表只做 O(Δ) 变更；多段、重排和远跳允许按受影响 W 重算。外部可见性监听为空时不排回调，有订阅时只在范围变化通知。

## 5. 生命周期与身份

| 模式 | 离开窗口 | 重新进入 / 风险 |
|---|---|---|
| eager | 全部保持挂载，正文不变不重复 layout | 只 paint/hit/语义真实可见项；适合短文档和小弹窗。 |
| builder / separated | 默认卸载；`VirtualKeepAlive` 显式申请时停放，宿主追踪释放 | 业务 key + `findIndexByKey` 保持重排身份；取消保活立即可回收。不依赖 AutomaticKeepAlive、SliverChildBuilderDelegate。 |
| recycler | 同类型空闲池，默认所有类型合计 32 个，0 仍允许本次同帧回收换绑 | 保留 Element/State/RenderBox，业务通过稳定 `ValueListenable<int>` 读活索引，父级刷新同索引也通知；不可按记录 Key 强行复用异构子树。 |

- 先注销旧输入资格、选择、焦点、语义与异步身份，再改绑定并通知。旧 pointer 不能点中新行，换绑后旧异步返回要按业务 ID 与代次丢弃；平台文本输入会话先结束或将正在编辑的项显式固定。parked 禁止命中、焦点、绘制、遍历语义与 ticker；内部脏布局按独立边界维护。
- `jumpToIndex` 先走段前缀再找目标单元，不构建经过区域。alignment 0/0.5/1 对应始/中/末，受最终 min/max 约束。新定位打断旧定位，段移除、目标被删、controller 换绑、视口退出时完成 false。增删通知必须与同批 itemCount 一致，不一致诊断并失效受影响索引，不猜业务身份。
- 选择区通过稳定项 ID + 片段内偏移存档；显露查激活表，未挂载先走定位；条目交换和重挂在发布前修正注册。文本聚合与屏幕投影分离；需要跨未挂载区的数据由文档数据源提供，缺数据时显式报告能力限制，不为取文本强制挂全表。

## 6. 边界行为

- 有界虚拟主轴直接充满。有限上界下 shrinkWrap：从起点按需验证实际内容，若已足够填满上界立即停止为“求高”继续构建；确实短时测完并收缩。固定段可直接算，普通滚动后不重扫已证实下界。无界且需估算的大段拒绝并指出需给上界，不能自动 eager；内容全部常驻时可走真实尺寸。centerKey + shrinkWrap 明确互斥。
- `centerKey` 必须唯一命中段，anchor ∈ [0,1]；以该段起边为零、零点落在视口 anchor 比例处。设前方总长 L、后方 R、视口 V，范围 `[min(0, anchor*V-L), max(0, R-(1-anchor)*V)]`。若 a 从全内容首端量起，`o = L - anchor*V`。前段向负方向展开，段内 index 0 靠中心，对该段尾 E、向前增长的局部 u 和项长 h，先转成 `a = E - u - h` 再算补偿；屏幕反向投影另算。换 center 或宽度先校验 key，再重算相对锚。
- 所有视口的 paint、hitTest、applyPaintTransform、showOnScreen、语义、选区和 IME 使用同一投影：内容坐标 → 轴反转/RTL → 像素与拉伸偏移 → pinned/固定层 → 裁剪。paintOrder 控制层序，命中逆序，选择与语义业务序不随层序倒转。缓存区和停放区不截获点击。对零尺寸、透传、部分裁剪与动态装饰写逆变换测试。
- 双轴虚拟：纵向布局用有效内容宽度，横向只平移；新最长行触发宽度变更才重新测量。表格是自定义二维内容策略，独立计算行列窗口并只挂交集及固定行列，横纵端口同一批次上报，固定头与合计行不计入正文条轨。不用两个滚动树互套，也不把整行上千列都构建出来。
