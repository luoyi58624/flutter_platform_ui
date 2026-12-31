# core_widgets：手势与滚动协议独立计划

> 后续单轴滚动重构请按 [Scroll 双视口与混排执行计划](../scroll/PLAN.md) 执行。下文保留旧版设计基线，不再作为单轴构造、视口数量和控制方式的实施依据。

**结论：现在的 Event 自己识别手势，仍由 Flutter 参与裁决；现在的 Scroll 自己做了大量布局，仍是 Flutter 的滚动宿主和 Sliver 协议。两条依赖要一起拆。** 不提供兼容开关、官方控制器适配器或 Sliver 过渡入口。

这是实施前的设计与验收合同，不是已发布的 API。调查、对照实验基线为 `ef141ce`。下文用 **现状**、**实测**、**拟议** 区分证据和目标。

| 读者想确认 | 去哪里看 |
|---|---|
| 哪些路径仍耦合？7、8 月哪些实现值得拿回来？ | [源码、Git 时间线与实测](evidence.md) · [可复现探针](probes.md) |
| 怎么不等竞技场也能正确处理点击、拖拽、缩放、滚轮？ | [事件输入与认领](event.md) |
| 用户怎么写？子类怎么扩展？谁决定位置和惯性？ | [公开 API、宿主与 mixin](scroll.md) |
| 不用 Sliver 如何混排、回收、定位、稳定锚点？ | [RenderBox 与虚拟段协议](virtual.md) |
| 怎样才算真的切干净、没有回退？ | [迁移清单、性能预算与验收](acceptance.md) |

## 1. 决策与取舍

1. **判断是否独立，看改变外部裁决会不会改变结果。** 裸宿主上的同一次点击，正常是 Down → Up → Tap；官方先抢变成 Down → Cancel；只投原始输入则要等补结算才有 Tap。目标是自有路径三次都得到第一种结果，且正常输入不报名、不等胜负、不事后撤销业务动作。
2. **保留 Flutter 作为运行和绘制基础，不以其组件行为为合同。** 允许 Widget / Element、RenderBox、约束、命中记录、原始 PointerEvent、绘制、帧时钟、焦点与语义等底层能力。自有视图树不解析、不驱动官方识别器、ScrollView、Scrollable、ScrollPosition、ViewportOffset、RenderViewport 或 Sliver。不承诺混用时替官方父子组件保留手势、接力、通知、定位或 KeepAlive。也不改 SDK、不劫持其他独立 view。核心入口以后按白名单导出基础类型，不能靠 `hide SliverList` 假装已隔离。
3. **一个输入序列，一次选主，一份位移账。** Event 管谁有资格；滚动宿主管谁消耗、消耗多少；布局只提交几何。先无副作用探测，再同步认领，再更新位置。普通同轴祖先选层和显式嵌套协作是两种机制。
4. **一个宿主，三种内容。** 保留 `Scroll.single` 和 `Scroll(children:)` 的尺寸及常驻快路径；`Scroll.virtual(segments: ...)` 取代 `Scroll.sliver`。段是配置值，不是 Widget，不能塞进官方视口；只在叶子构建 RenderBox 子树。所有模式共用输入、位置、运动、效果、可见性与通知，不令常驻列表支付虚拟索引成本。
5. **子类可组装全部滚动能力。** 公开可继承的 `Scroll`、`ScrollState<W>`、分能力 mixin 和类型化安装槽。默认组合只是一种预设。分页、双轴和第三方自定义行为必须走同一扩展面，而不是在基类里检查子类名称。后代观察 mixin 不能替代宿主 mixin。
6. **虚拟化既约束挂载也约束元数据。** 实测十万项双类型 recycler 首屏建 12 个槽却读了 100,012 次类型，父级等价重建再读 100,024 次。要去掉全量类型向量、逐项预分配和首测全表重建，而不只换构造名。

### 使用侧的变化（拟议）

```dart
// 页面 State 持有并负责释放 driver 和 rows；段 key 与业务身份稳定。
final driver = ScrollDriver();
final rows = VirtualController();

Scroll.virtual(
  controller: driver,
  cache: const VirtualCache.pixels(250),
  segments: [
    VirtualBox(child: header),
    VirtualList.recycler(
      key: const ValueKey('messages'),
      controller: rows,
      itemCount: messages.length,
      itemType: (i) => messages[i].kind,
      itemBuilder: (context, index) => MessageSlot(messages, index),
    ),
    VirtualGrid.builder(
      crossAxisCount: 3, aspectRatio: 1,
      itemCount: photos.length, itemBuilder: buildPhoto,
    ),
  ],
);

// 定位用段内业务序号，和段前是否有页头、分隔符无关。
final shown = await rows.jumpToIndex(8500, alignment: .5);
```

## 2. 目标架构和依赖方向

下列是目标目录。`event.dart` 只导出事件配置，`cores.dart` 导出引擎及回调详情；引擎实施顺序以 [EventEngin 专项计划](../event-engin/PLAN.md)为准。

```text
packages/core_widgets/lib/src/
  events/                 Event、TableEvent、TreeEvent 等事件配置
  foundation/viewport/    只读可见性、坐标变换、显露目标、选择项身份（不 import 业务）
  cores/div/event/            输入桥、指针序列、认领与接力、tap/drag/scale、键盘
  cores/scroll/
    index.dart            仅 show 公开 API；内部 helper 不经聚合口反向导入
    host/                 Scroll、ScrollState、能力安装、Scope、快照、生命周期
    protocol/             输入来源、计划、消费收据、范围、命令、终态
    motion/               单轴模型、时钟、阻尼/弹簧、动画、平滑轮、吸附
    features/             输入、嵌套、恢复、键盘、语义、可见性、双轴等 mixin
    box/                  单子与常驻多子布局，复用现有测量和可见区搜索
    virtual/              spec、plan、index、layout、mount、render、anchor、controller
    refresh/ scrollbar/   保留视觉与配置；按协议读写，不另建手势或位置
  widgets/page_view.dart  自有分页预设和 PageDriver
  cores/editable/ selection/   通过 viewport 能力定位，不识别具体 Render 类
  base_widgets/           表格、树、表单、菜单、导航等消费者
```

依赖：原始桥 → 基础命中接口；EventEngin → Event 配置与原始输入；滚动输入 mixin → EventEngin + 滚动协议；运动与几何 → 值对象，不反查 BuildContext；视口实现 → 几何 + 子项来源；编辑/选区 → 只读视口接口 + 命令。Event 不导入 Scroll，Scroll 不导入具体编辑器、选区或品牌包。平台策略由 Components 注入；刷新/条的业务视觉只能提交命令或消费计划。用窄接口切断现有选择观察者与具体 Sliver 的互相认识。

## 3. 实施顺序与行数预算

口径为每阶段**新增或实质改写后的手写 Dart 物理行**（含注释和空行），同一职责只计一次。不是净增量、不是 git 的增删之和。纯删除、机械移动、生成器产物、文档不计。按[现存行数](evidence.md)与下列拆分估算；新运动模型、语义、回收和业务联动不确定性最高。测试列含迁移、负控、探针和基准，不要求改写所有旧断言。

| 阶段 | 前置 | 生产 | 测试/基准 | 可独立审核的结果，未通过不进入切换 |
|---|---|---:|---:|---|
| P0 冻结合同 | — | 0 | 450–700 | 固定同一数据集、指针轨迹与计数器；负控能在旧版检出竞技场等待、全表类型读取和公开泄漏 |
| P1 输入桥与 Event | P0 | 800–1,200 | 1,100–1,600 | 每 view 原始桥、同步所有权、阶段去重、速度与阈值；无裁决回放与真实树对照同序 |
| P2 非滚动旁路 | P1 | 700–1,100 | 750–1,150 | 富文本、预览、TouchAction、浮层、滑块、全局观察、外部点击；未命中和取消可证明不漏不重 |
| P3 位置与扩展协议 | P0 | 1,250–1,750 | 900–1,400 | driver、快照、命令、运动、能力安装；假时钟验证打断和解绑；包外子类无需 src 导入 |
| P4 普通滚动全链 | P1+P3 | 1,450–2,100 | 1,200–1,750 | single / children、嵌套/轮、刷新与条、键盘/恢复/语义；空白区可拖、滚动不重排 |
| P5 虚拟几何 | P0+P3 | 1,650–2,300 | 1,150–1,800 | 段计划、稀疏索引、三种布局与增删；随机小表对照、百万固定项、类型读上限 |
| P6 虚拟视口 | P4+P5 | 1,400–2,000 | 1,250–1,850 | RenderBox/Element、三种生命周期、显露与选区边界、同帧锚定；四向远跳不扫前缀 |
| P7 真实消费者 | P2+P6 | 1,900–2,800 | 1,400–2,200 | 双轴、分页、Table/Tree、Editable/Selection、表单菜单、导航、平台预设、示例全部迁移 |
| P8 一次切换 | P7 | 400–700 | 650–1,050 | 绑定与出口切换，删除旧协议、适配器和反向依赖；跨包分析、全量回归与性能验收 |
| **合计** | | **9,550–13,950** | **8,850–13,500** | **18,400–27,450 行**，不代表仓库净增长 |

**估算依据**：P1 以现有路线/认领 688 行为核心，改 tap/drag/scale 的裁决分支而非重写三台识别机。P3–4 以根部 1,199、内部 1,270、盒 557、嵌套 256、刷新与条 1,769 行为参照，保留绘制和样式，把 SDK 代管的运动和系统行为补回来。P5–6 对照现有 Sliver 3,119 行，移除协议壳，保留算法，新增段组合与稀疏索引。P2/P7/P8 另计旁路和跨包迁移。每阶段完成以逐文件 diff 排除机械迁移后更新剩余区间，超过上限 20% 时先审查重复内核、额外兼容层和测试夹具。

## 4. 切换策略与复核轮次

- **先证伪**：P0 的旧行为测试在旧基线上通过；将预期改成新合同时，至少能稳定暴露三个旧问题。已做的[基线、输入和 mixin 小样](probes.md)只覆盖其中一部分，不能冒充 P0 全部完成。
- **并行验证**：P1/2 和 P3/5 可独立开发，P4 汇流。新内核仅由内部测试树安装；旧产品树仍使用整套旧逻辑，不允许同一指针进入两套派发、不写新旧互译层。若同名冲突，以内部不同库加前缀隔离，不公开 V2、临时 bool 或 typedef。
- **综合验证**：P6 先跑静态与虚拟混排，再强制接入表格、编辑器和分页这三个压力调用方。P7 在集成分支迁移所有入口。P8 把入口、基类、绑定、测试壳和删除项一起发布为 breaking change。失效时退回上一完整集成点，不启用兼容回退。
- **每轮重复四查**：签名/导出与禁用依赖 → 手势与滚动时序 → 几何、身份和资源 → 同负载计数与时间。记录提交、SDK、数据、命令、失败轨迹；修改后重跑受影响轮，最终跑[完整矩阵](acceptance.md)。仓库已有其他会话时，用固定提交隔离验证，切换前重扫真实 HEAD 和未提交调用方。
- **最先决定的代价**：应用需在首个 binding 之前安装自有输入实现；官方组件不能混用来“补一块”。如果真实应用启动、Web 应答或多 view 隔离证不成，停在 P1 修边界；不能改成继续参加官方竞技场。如果稀疏测量不收敛，停在 P5/6 修几何，不静默退回全量布局。
