# 自有滚动宿主、公开 API 与能力 mixin

[总计划](README.md) · [Event](event.md) · [虚拟段协议](virtual.md) · [迁移和验收](acceptance.md)

下文为拟议 Dart 接口。示例省略页面和业务对象；不表示当前版本已经可以编译这些调用。命名沿用本仓无 El 前缀的惯例，控制器刻意不用 Flutter 同名类型。

## 1. 业务 API

```dart
// 由页面持有；传入的控制器由创建者 dispose，未传则宿主自建、自销毁。
final y = ScrollDriver(initialPixels: 0, keepOffset: true);
final x = ScrollDriver();
final rows = VirtualController();

Scroll.single(
  controller: y,
  padding: const EdgeInsets.all(12),
  child: form,
);

Scroll(
  children: cards, spacing: 8,
  scrollbar: const Scrollbar(alwaysVisible: true),
  refresher: const Refresher(), onRefresh: reload,
);

Scroll.virtual(
  controller: y, scrollDirection: Axis.vertical, reverse: false,
  policy: const ScrollPolicy(physics: .bounce, smoothWheel: .platform),
  cache: const VirtualCache.pixels(250),
  segments: [
    VirtualBox(child: summary),
    VirtualList.separated(
      controller: rows, itemCount: records.length,
      itemBuilder: buildRecord, separatorBuilder: buildDivider,
    ),
    VirtualMasonry.builder(
      crossAxisCount: 3, spacing: 6,
      itemCount: photos.length, itemBuilder: buildPhoto,
    ),
  ],
  onVisibleRangeChanged: onRanges,
);

TwoAxisScroll.virtual(
  horizontalController: x, verticalController: y,
  contentWidth: (available) => maxLineWidth.clamp(available, double.infinity).toDouble(),
  widthListenable: measuredWidth, segments: [lines],
);

// 编辑器需要的显露分两步：先挂载目标行，再根据真实光标矩形微调。
if (await rows.jumpToIndex(line, alignment: .5)) {
  await y.reveal(caretBox, rect: caretRect);
}
```

示例里的容器是替代场景，并非同时挂同一个 y。常用代码从 `package:core_widgets/cores.dart` 导入；`PageView`、`PageDriver` 通过 `widgets.dart`。自定义段或能力也只能依赖公开口。

| 公开面 | 拟议合同 |
|---|---|
| `Scroll`、`Scroll.single` | 前者必填 `List<Widget> children`，有界撑满、无界按内容，padding、spacing、按项重绘边界和语义序号；后者 `Widget? child`，主轴放开后受父约束收缩，空 child 取最小尺寸，保留固有尺寸与 dry layout。 |
| `Scroll.virtual` | 必填 `List<VirtualSegment> segments`，不收 `List<Widget> slivers`；支持 cache、shrinkWrap、centerKey、anchor、paintOrder、pinToEnd、onVisibleRangeChanged。三种构造共用方向、反向、controller、policy、clip、命中、条、刷新、恢复、语义、装饰。 |
| `ScrollPolicy` | 纯值；physics 为自有 clamp / bounce / locked 或自定义 `MotionLaw`，短内容是否允许拖动独立配置；dragDevices、起拖基准、修饰键、smoothWheel、keyboardDismiss、overscroll 策略按字段覆盖。显式 → 最近 Components 预设 → 平台内建。空集、false、0 有效。 |
| `ScrollDriver` | `bool get attached`、`ScrollSnapshot? get snapshot`、`Listenable get changes`、`bool jumpTo(double)`、`Future<ScrollResult> animateTo(double, {required Duration duration, Curve? curve})`、`Future<ScrollResult> reveal(RenderBox, {Rect? rect, double? alignment})`、`void stop()`、`dispose()`。不返回可写 position；无订阅时不逐帧创建公开对象。 |
| `ScrollSnapshot` | 不可变的 hostId / axisDirection / pixels / min / max / viewport / content / overscroll / velocity / activity / source / revision。坐标统一为逻辑像素，速度 px/s；估算内容范围另带 `estimated`。运动与测量修正分开标记。 |
| `ScrollScope` | `maybeOf(context, {Axis? axis})` 找最近自有宿主的只读句柄，身份变更才触发依赖；`ScrollScope.reveal` 沿真实视口由内到外显露并重算矩形。主控制器用显式 `PrimaryScrollScope`，不查 Flutter PrimaryScrollController。 |
| `VirtualController` | 每段一份，可用于 builder / separated / recycler；`Future<bool> jumpToIndex(int, {double alignment = 0})`、`cancelJump()`、`notifyItemsInserted/Removed(index, count)`、`invalidate(start, count)`。按段内业务序号而非槽位或全局序号。 |
| `TwoAxisScroll` | 保留唯一视口的 `viewportBuilder(context, VerticalPort, HorizontalPort)` 形状（两者实际类型均为 `ScrollAxisPort`），支持 `viewportPlacesScrollbars`；`.virtual` 纵向分段、横向平移，共用一次几何提交。 |
| `PageView` | children / builder 改用分页定长段，`PageDriver(initialPage, viewportFraction, keepPage)`、`page`、`jumpToPage`、`animateToPage`、`nextPage/previousPage`，保留 padEnds、pageSnapping、allowImplicitScrolling、onPageChanged。不是官方 PageController 的子类。 |
| 刷新、条、通知 | 保留 `RefreshController.show/close`、Refresher、RefreshSnapshot、Scrollbar、NoScrollbar 以及 Components 注入；自有 `ScrollDecoration` 替换 ScrollableDetails，`ScrollObserver` 在最近边界接收来源明确的 start / update / metrics / end，不伪装 ScrollNotification。 |

**控制权与跨帧规则**

- 每宿主每轴只有一个可写模型；外部 driver 是命令端口，不拥有 ticker。一个 driver 同时只连一轴一宿主，重复挂接在 release 也报错。原多位置同步需求改用显式 `ScrollGroup` / `PageGroup` 管多个独立 driver，按事务号去回声，输入和贴边判断永远只查本地。旧 `positions.single` 调用方必须迁移。
- 模型在宿主上存活，换 controller、装饰、预设或条不丢 offset、焦点、当前刷新任务。旧 driver 断开，未决命令返回 detached；新 driver 读取当前快照，不用 initial 覆写。初次挂载优先级为恢复记录 → 保存的位置 → initial，首个有效范围后钳制。明确主轴/反向变化时按逻辑锚点重算；宿主换 view 取消旧输入。
- 分页、双轴保留各自外观 API，内部委托给继承 Scroll 的宿主；分页宿主 `super.virtual` 安装页尺寸段，双轴宿主用 virtual 或受保护的 `Scroll.custom` 挂矩阵策略。PageDriver 组合轴 driver。分页 builder 首版明确要求有限 itemCount、非空结果，原先靠 null 判断尾部的调用方改显式分页追加；保留按 key 反查重排，改用本包 `findIndexByKey`，不借官方 delegate。
- 未挂载或未有有效几何时 jumpTo 返回 false，异步命令返回 detached / notReady；已挂载但待首次布局的索引定位允许排至首帧。不可用数值、负数长度、越界 alignment 立即报参数错误。新输入/命令打断旧任务，完成值 completed / interrupted / detached / notReady 一次且仅一次；定位在最终几何提交后返回，取消、删除、空段为 false。布局回调内不重入 build，不在返回的 Future 内偷偷再跳一次。
- `ScrollDriver.changes` 只通知发生变化的轴；metrics 变更与用户位移分开。输入同步更新内部位置；布局期只处理边界和修正，外部通知在安全阶段合并，每轴同一 revision 至多一次；start / end 不合并丢失。监听中发新命令进入下一事务。

## 2. 真正由子类装配，而不只是让后代监听

**基本单位是宿主 State 子类。** `ScrollState<W extends Scroll>` 是可继承、可构造的 `State<W>`，只负责身份、每轴模型、输入批次、阶段顺序、资源作用域及基本渲染接线。它不能硬编码“如果是分页就……”。`DefaultScrollState<W>` 是官方外的本包默认能力组合；普通 Scroll 使用它。第三方既可扩展默认组，也可从空底座挑选 mixin。下列为类型草图：

```dart
// 在宿主生命周期中安装能力，不在 build 和 tick 里重复挂监听。
mixin LoadAhead<W extends Scroll> on ScrollState<W> {
  bool _armed = true;

  @override
  void install(ScrollFeatures features) {
    super.install(features);
    features.observe(
      id: 'chat.loadAhead',
      onUpdate: (s) {
        final distance = s.max - s.pixels;
        if (distance > 320) _armed = true;
        if (!_armed || distance > 160) return;
        _armed = false;
        requestNextPage();
      },
    );
  }

  void requestNextPage();
}

class ChatScroll extends Scroll {
  const ChatScroll({super.key, required super.segments, required this.load})
      : super.virtual();

  final VoidCallback load;

  @override
  ScrollState<ChatScroll> createState() => _ChatState();
}

class _ChatState extends DefaultScrollState<ChatScroll>
    with LoadAhead<ChatScroll> {
  @override
  void requestNextPage() => widget.load();
}

// 完全自选能力的只读面板：有显露、键盘和语义，不安装触摸、惯性、刷新、条。
class KeyboardPanelState extends ScrollState<Scroll>
    with BoxContent<Scroll>, RevealFeature<Scroll>,
         KeyboardFeature<Scroll>, SemanticsFeature<Scroll> {}
```

`Scroll.createState()` 的基类返回类型须为 `ScrollState<Scroll>` 或 `State<Scroll>`，不能写成 DefaultScrollState 使空底座子类无法覆写。预设本身非 final/sealed；各 mixin 约束公开的 `ScrollState<W>`，不得要求外部无法命名的私有类型。虚拟构造为可被 super 调用的生成式构造，不用 factory 把子类堵死。

### 能力注册合同

`@protected @mustCallSuper void install(ScrollFeatures features)` 在初始化时运行一次。每个 mixin 只声明自己负责的能力；宿主封存后按阶段编译成紧凑调用表。只在注册/配置变化时解依赖，热路径不按字符串查 map。宿主保留生命周期模板，扩展不必覆写 build、dispose 或抢写 pixels。

| 可混入能力（建议命名） | 注入阶段 / 公开槽 | 责任边界 |
|---|---|---|
| BoxContent、VirtualContent、MatrixContent | `content(kind, factory)` | 选一种布局策略处理当前内容；共享视口，不重复建滚动容器。 |
| DragFeature、WheelFeature、PanZoomFeature | `input(source, handler)` | 规范化并只读探测，不能直接推 pixels。滑块、选区、键盘也有独立来源。 |
| NestedFeature、RefreshFeature、EdgeFeature | `participate(id, phase, priority, participant)` | pre/post、末端拉伸与反向收回；plan 与 commit 分离。 |
| InertiaFeature、SmoothWheelFeature、PagingFeature | `motion(kind, law)`、`settle(id, target)` | 选择衰减、弹簧或目标吸附；共享宿主时钟，一个轴不能同时有两个驱动。 |
| AnchorFeature、PinEndFeature、RevealFeature | `correct(id, priority, rule)` | 提议目标与修正；由布局事务统一选一份结果。 |
| ScrollbarFeature、RefreshFeature、PinnedFeature | `decorate(id, layer, builder)`、`project(id, geometry)` | 内容前/后装饰、固定头、钉位与裁剪；命中、语义必须使用相同投影。 |
| KeyboardFeature、RestorationFeature、SemanticsFeature | `command`、`restore`、`semantics` | 键盘焦点、保存/恢复、无障碍动作走统一命令端口。 |
| ObserverFeature、SelectionFeature、TwoAxisFeature | `observe`、`visibility`、`axes` | 只订阅所需快照、维护可见身份；双轴共用一批次、一帧。 |

- 单席位（每轴每来源驱动、当前内容的工厂、同类运动律）重复安装必须显式 `replace`，多席位按固定 phase → priority → 注册序，释放逆序。缺失必需能力、重复 id、互斥组合在挂载时报出宿主名和冲突能力，不以最后一个 mixin 静默覆盖。默认组允许 `remove(id)` 后重验依赖。内建能力和自定义能力使用相同注册入口。
- `ScrollFeatures` 提供 attach / configChanged / viewChanged / detach / dispose 钩子与 `onDispose` 资源登记；可覆写配置变化，不重复安装。使用当前 widget 读取值，不能闭包永久捕获旧配置。运行中关闭能力先结束活动再拆除，回调重入时延后到事务结束，失效 token 不再调用。
- 同 key 的 Scroll 在 single / children / virtual 间切换可能复用同一 State。默认组按 kind 注册三种工厂，非当前内容只留工厂，不建索引；切换时原子撤下旧映射、定位请求与端口，再挂新内容并按新边界校正。不是在 initState 捕获第一种内容。
- 后代另用 `ScrollObserverMixin<W> on State<W>` 只订阅最近祖先；在依赖改变/重挂/销毁时解绑再绑定。默认仅更新本地不可变快照，不每帧 setState。它不是动量、布局或输入的扩展入口。
- **包外验收**：空底座拼出只读视口、默认组加分页吸附、替换一条运动律及加一层固定装饰，四例皆只 import 公开入口。同样能力至少在 single、常驻、虚拟三种宿主各跑一次；禁用后回调、ticker、包装层与分配计数归零。用另一实现替换内建能力时不需修改 Scroll 本体。

## 3. 位置、运动与位移协议

```text
输入事实 → 归一化 → 选轴/选层 → plan（无副作用）→ 认领
        → commit(pre → body → post → edge) → 收据
        → 一轴一驱动 → 布局约束与锚定 → 绘制/命中/语义 → 对外快照
```

| 类型 | 核心字段 / 方法 |
|---|---|
| `ScrollInput` | session、sequence、source、axis、delta、velocity、time；source 区分 drag、panZoom、wheel、fling、thumb、key、semantics、selection、program、correction。 |
| `ScrollParticipant` | `plan(ScrollOffer) → ScrollTake` 只读，含可消耗量、版本与提交所需的小型凭据；`commit(ScrollTake)` 只提交已承诺的量；另有 start / preFling / cancel / end。替代旧能在探测时改状态的回调。 |
| `ScrollReceipt` | input、pre、body、post、edge、rest，另记实际 pixels 变化和来源。弹性系数使实际可视移动不一定等于消费输入，二者不可混算。 |
| `ScrollAxisPort` | 提供只读当前像素和变更监听；仅在宿主授予的布局事务中 `report(viewport, min, max, correction)`，无外部 setPixels。 |
| `MotionLaw` | 只读边界/速度/时间，生成下一帧目标和终止条件。默认 clamp、bounce 与分页吸附由本包实现，可用基础数学、时间、通用弹簧原语，不继承 ScrollPhysics 或 ScrollActivity。 |

**坐标与算例。** 内核一律用沿 axisDirection 的 pixels 增量，增大表示向后面的内容前进。令 `s = +1` 对应 down/right，`-1` 对应 up/left。屏幕手指位移 d → `-s*d`，滚轮在修饰键换轴后 w → `s*w`。速度同向换算。回写到 Event 时逆变换，不把 inner 的 reverse 再套给 outer。反向轴协作者先转换到驱动轴坐标，屏幕方向固定的抽屉显式读取方向。旧 nested/chain.dart 把 touch/fling 和 pointerScroll 放在两套符号里，迁移必须逐个改实现与测试。

- 竖向正向手指上移 80，子控件已用 10，滚动仅收到 +70。外层折叠头 pre 20，本体余程 35，post 10，末端不弹 → rest 5。Event 账为 10 + 65 + 5 = 80；绝不把 5 再交给已经落选的普通 Scroll。反向同样动作得到 −70，pre/body/post/rest 各自取反，禁止逆号或放大。
- 总守恒 `input = pre + body + post + edge + rest`，容差 1e−6 逻辑像素；非有限值报错并隔离，反号按 0，超量钳到可用量。pre 外→内，post 内→外，preFling 内→外返回**剩余**速度，只有真实释放才发 preFling，零速也逐一通知，取消不当正常松手。模型版本变更在 commit 前整体重算一次，再失效就取消，禁止重放已执行副作用。协作方 commit 只写内部状态，全部提交后统一发外部通知。
- **先选主，再分账。** 同轴在第一次有效累计意图上从内向外找可动驱动，跳过锁定者。整链贴边只允许最外可处理越界者或有真实协作行程者；全零则不认领。选定后途中碰边、反拖、惯性不改普通祖先归属。显式 `NestedScroll` 仍是作用域声明，参与者按轴过滤、失活跳过。刷新作为最外特殊参与者，最后吃余量、最先收回。分页吸附只作用于已选分页轴，不再把吸附位移过链。
- **滚轮**按 (view, device, 输入轴) 锁接收者；停顿达到 500 ms、移出有效区域、卸载或失效才重选，连续锁内撞边本格被截留但实际移动为 0。初始贴边先查 pre 的可行程；Shift 换轴，连续小步触控板直滚，配置支持的平台大步走平滑目标。先从原始笔扣一次 pre，剩余量预留给平滑器，后续帧不得再扣 pre。平滑轮分两账：`输入 = pre + 即时应用 + 预留 + rest`，`预留 = 各帧实际应用之和 + 打断/触边丢弃 + 待应用`，不把两账相加。锁内撞边的 rest 标记 blocked，不伪报消费。反向输入用未完成目标判断。PanZoom、wheel 和系统惯性取消分别测试。
- **双轴**对同一物理输入先合并可消费向量，一次提交所有权，两轴各出收据；鼠标滚轮按输入轴路由；主轴锁和允许斜向平移由策略显式决定。不要先独占 x 导致 y 的合法消费者被取消。

### 活动状态与系统行为

| 状态 | 进入 / 离开 |
|---|---|
| idle → held → dragging | Down 可暂停正在运行的动力并记快照；这不是认领，不发滚动 start，不改业务值。未拖动松开按策略恢复或停稳；认领后首次非零提交才 start。 |
| dragging → ballistic / settling | 松手对剩余速度构造自有衰减，逐 tick 按时间差求本笔 delta，显式协作链可继续处理惯性；触边后 clamp 停止或弹簧回合法范围。新输入打断旧 ticker，不能遗留第二个写者。 |
| driven / smooth / thumb | animateTo、平滑轮和滑块各自有来源，互相打断，jumpTo 直接提交。拖条冻结拖动基准，内容变更按比例重新映射，不触发刷新、接力。 |
| 任意 → 取消/结束 | cancel 钩子先于唯一 end；手势结束与整组运动停稳分开通知。越界取消只回弹，不触发刷新或点击。时间从帧时钟读取，不用固定 16 ms 积分；测试用假时钟覆盖 60/120 Hz、长帧和减弱动画。 |

键盘行/页/Home/End、焦点显露、键盘收起、恢复、语义滚动和选择自动滚动都发显式来源的命令，不模拟指针。语义节点维护方向、min/max、可见首项与总业务数；固定装饰排除在正文滚动域外，禁止复用 RenderViewport 的专用 tag。条的命中与绘制共用几何，透明留白可抓取；刷新保留移动正文/悬浮两种策略和每平台阈值、同任务重复 show 返回同 Future、close 不取消业务请求；未提供 onRefresh 不安装。按新符号，只有触摸拖动的负向 post 可以拉出，正向 pre 先回收拉距；只在真实释放且仍 armed 时触发，越阈再回退、轮、惯性和 Cancel 均不触发。反向刷新沿用当前明确禁止的约束，不静默改成尾部加载。
