# Windows Profile：从原生 Listener 到手势识别

[应用入口](profile.dart) · [共享轨迹](trace.dart) · [回调校验](targets.dart) · [每批原始数据](profile.csv.gz) · [复算工具](profile_report.dart) · [采样版本范围](README.md)

**以原生 Listener 为基准。** 同步派发 p50，左为 Listener、右为引擎原始回调。触摸 Down + Up 为 1.677 → 1.591 µs，鼠标每笔重新添加设备为 3.184 → 3.706 µs、常驻设备为 1.956 → 1.813 µs，悬停为 1.734 → 1.866 µs。原始 Move 单层为 0.532 → 0.255 µs，10 层全部监听为 0.906 → 0.901 µs，100 层全部监听为 5.381 → 7.077 µs，100 层仅叶子监听为 3.258 → 0.262 µs。最后两项树深相同，但实际回调数不同。

**手势对照：23/23 项通过。** 以下 p50 左为 GestureDetector、右为引擎手势。单击全程为 5.353 → 2.856 µs，带阶段回调的单击为 5.678 → 3.091 µs，鼠标每笔重新添加设备为 7.439 → 4.581 µs、常驻设备为 5.231 → 2.498 µs，横拖和双指缩放稳定更新分别为 1.299 → 0.552 µs 和 2.227 → 0.783 µs。23 个指标不是 23 种独立手势。

**嵌套、取消和多指。** 10 层嵌套、只触发叶子单击的全程耗时为 29.708 → 13.908 µs，越界取消为 6.903 → 3.450 µs，双指平移每笔更新为 2.448 → 0.869 µs。已消费滚轮按 Listener → 引擎原始回调单列：0.799 → 0.619 µs，不计手势胜场。

**原始输入。** 100 层全部监听的 Move 和悬停的 p50 分别为 Listener 的 1.315 和 1.076 倍。100 层仅叶子监听则为 0.080 倍。引擎没有复用移动详情，也没有合并业务回调。

**不要跨轮推断加速。** 上一版 `0bff859` 中，原生 Listener 的触摸 Down + Up 为 1.184 µs，本轮为 1.677 µs。两轮的基准本身有明显变化。下面只比较同轮配对的两侧；十层原始点击的净堆增量减少 22.5%，并不意味着耗时同比下降。

**范围。** 短路径复用已有宿主名单，第 17 个宿主或跨坐标系才建立索引。按下时退出的宿主不能因重复命中重新加入；点击与长按按各指的初始命中矩阵解析坐标。引擎接管已登记 view 的派发，不进入手势竞技场，保留 Flutter 输入队列、真实命中与鼠标跟踪。这里是没有活动观察者的默认路径，按[预设门槛](../../../../../../../docs/plans/event-engin/budget.md)独立判定。[Chrome JS](WEB.md)另计；此处为 `e117f4f` 的吞吐数据，[逐笔延迟](LATENCY.md)另用后续版本测量；另见[延后建表前后的分配采样](ALLOCATION.md)。

## 相对 Listener 的同步耗时

四列使用相同的输入和计时段，单位是 µs，取批均值的 p50。`sync` 是每条轨迹的同步投递；`update` 是稳定期每笔更新。最后一列是耗时倍数，越接近 1 表示带识别的成本越接近原生输入。Listener 本身不认手势，不能把列之间的差直接当作竞技场开销。长按依赖计时器，只在下方按全程与官方手势比较。

| 轨迹 | Listener | 引擎原始 | GestureDetector | 引擎手势 | 引擎手势 / Listener |
|---|---:|---:|---:|---:|---:|
| tap.sync | 1.677 | 1.591 | 4.880 | 2.559 | 1.53× |
| tapPhases.sync | 1.750 | 1.613 | 5.178 | 2.789 | 1.59× |
| mouseTap.sync | 3.184 | 3.706 | 6.897 | 4.314 | 1.35× |
| mouseConnected.sync | 1.956 | 1.813 | 4.805 | 2.300 | 1.18× |
| secondary.sync | 3.316 | 3.481 | 6.455 | 3.947 | 1.19× |
| tap10.sync | 2.809 | 5.959 | 29.111 | 13.341 | 4.75× |
| tapExit.sync | 2.992 | 2.488 | 6.377 | 3.106 | 1.04× |
| doubleTap.sync | 3.575 | 3.047 | 13.650 | 6.453 | 1.81× |
| horizontal.update | 0.493 | 0.241 | 1.299 | 0.552 | 1.12× |
| vertical.update | 0.529 | 0.243 | 1.330 | 0.527 | 1.00× |
| tapDrag.update | 0.542 | 0.251 | 1.507 | 0.605 | 1.12× |
| pan.update | 0.537 | 0.244 | 1.338 | 0.532 | 0.99× |
| pinch.update | 0.548 | 0.381 | 2.227 | 0.783 | 1.43× |
| rotation.update | 0.513 | 0.376 | 2.268 | 0.796 | 1.55× |
| twoPan.update | 0.536 | 0.387 | 2.448 | 0.869 | 1.62× |

## 新增场景的行为校验

- **tap10**：真实命中 10 层。手势组逐层挂 GestureDetector 或 Event，仅叶子业务执行一次；引擎在叶子确认 Tap 时停止冒泡，不在 Down 提前独占。原始组 10 层都必须收到 Down 和 Up。
- **tapExit**：在 120 × 120 的盒子里从 (100,100) 按下，推进 8 ms 后移到 (140,100) 再抬手。引擎显式使用 `kTouchSlop` 取消距离，两边只比较 TapDown → TapCancel，不允许 Tap；不是物理 PointerCancel，也不是引擎默认的移回恢复。
- **twoPan**：和 pinch 一样先张开至 140，再交替移动两指各 32 次，每笔移动 2 px、焦点前进 1 px，校验每笔位移与总和。Flutter 起步额外的一次更新单列核对次数，只比较稳定的 64 笔。
- **wheelConsumed**：每笔 20 px，官方由 PointerSignalResolver 认领后拒绝平台默认动作，引擎使用 consumeAllDelta。检查 64 次回调、累计 1,280 px 和拒绝平台默认动作的应答。与被动 wheel 分列。
- **mouseTap / mouseConnected**：前者每笔添加和移除设备，后者在预热首笔连接、整场结束才移除。设备状态会影响鼠标跟踪，不能把两场差值解释成竞技场成本。

## 复核范围

- Windows 10 x64 19044，Ryzen 7 5800H，平衡电源计划，Flutter 3.50.3 (`493b58a7`)，引擎 `95122026`，Dart 3.14.3，Windows Profile，Impeller/OpenGLES，隐藏窗口。使用 Flutter 标准 Windows runner，未替换示例应用入口。
- 29 条轨迹 × 原始/手势两种声明 × Flutter/EventEngin 两侧 × 20 个独立进程对 × 200 批 = **464,000 批**。各进程每场景挂一次树，先预热 20 批。短交互每批 32 条，连续交互每批 4 条、每条 64 次稳定更新。逐条核对次数、位移、角度、缩放、延迟补发和适用的终态与平台答复。预热不入表，不裁掉慢批。
- 相同控件、输入和校验逻辑也供 [Debug 测试](dispatch_test.dart) 使用。Profile 采用真实 WidgetsFlutterBinding 或 EventEngin.ensureInitialized + root，从 handlePointerEvent 开始，真实命中、派发、识别。TestPointer 只用于构造输入；FakeAsync 仅在回放期间控制计时器和微任务，两边均关闭计时器栈采集。Stopwatch 计真实经过时间。这是**合成输入吞吐**，不是硬件延迟、帧时间或真实计时器抖动。
- 归档每行以 µs 记录：`start` 为首段（部分拖动含越阈首移），`end` 为终段，`sync` 为同步投递各段之和，`update` 为每笔稳定更新，`full` 包含虚拟间隔推进和末尾微任务排空，`settled` 还包括非常驻鼠标的移除和推进 600 ms 排空反馈/连击窗口。挂树、验证、创建输入不计时。物理等待时间不算收益。
- Listener 列按同种原始输入对比，重复轨迹不计独立胜场。手势取 9 项点击、取消及长按全程、4 项拖动全程及其 4 项稳定更新、缩放、旋转和双指平移更新、3 项取消前更新。两指起止、拖动取消终态语义不同，不比较整段。原始信号、滚轮、悬停、接力不算官方手势胜场。
- 分位数按每侧合并的 4,000 个批均值计算。p50 取中间两项均值，p95、p99 用最近秩。比值为引擎/官方，越小越好。每次有放回抽取 20 个同编号的进程对，用相同的轮次组合重算双方分位数，固定种子 20261226 重复 5,000 次，给出双侧 95% 百分位区间的上界。判定使用未舍入值：比值依次 ≤0.90、≤0.95、≤1，且两个区间上界都 <1。
- 未校准机器后台负载、显示刷新率与 DPR；未覆盖真机触摸、Web、逐事件尾延迟和掉帧。堆采样在独立进程单独执行，不混入耗时。表中结论只针对这次 Windows 采样，不替代完整发布验收。

## 批均值分位数（µs）

| listener | 官方 p50/95/99 | 引擎 p50/95/99 | 比值 p50/95/99 | 95% CI 上界 p50/95 | 结论 |
|---|---:|---:|---:|---:|---|
| tap.sync | 1.677 / 2.953 / 4.781 | 1.591 / 2.469 / 4.822 | 0.949 / 0.836 / 1.008 | 1.295 / 0.904 | 诊断 |
| tapPhases.sync | 1.750 / 3.275 / 8.206 | 1.613 / 2.503 / 5.922 | 0.921 / 0.764 / 0.722 | 1.310 / 0.841 | 诊断 |
| mouseTap.sync | 3.184 / 5.569 / 14.269 | 3.706 / 6.366 / 15.003 | 1.164 / 1.143 / 1.051 | 1.490 / 1.252 | 诊断 |
| mouseConnected.sync | 1.956 / 3.431 / 8.050 | 1.813 / 2.806 / 4.016 | 0.927 / 0.818 / 0.499 | 1.258 / 0.883 | 诊断 |
| secondary.sync | 3.316 / 5.497 / 14.172 | 3.481 / 5.797 / 11.756 | 1.050 / 1.055 / 0.830 | 1.263 / 1.126 | 诊断 |
| tap10.sync | 2.809 / 5.303 / 10.150 | 5.959 / 8.625 / 13.684 | 2.121 / 1.626 / 1.348 | 2.878 / 1.752 | 诊断 |
| tapExit.sync | 2.992 / 5.459 / 12.531 | 2.488 / 3.944 / 5.538 | 0.831 / 0.722 / 0.442 | 1.147 / 0.826 | 诊断 |
| doubleTap.sync | 3.575 / 6.709 / 17.300 | 3.047 / 5.169 / 11.341 | 0.852 / 0.770 / 0.656 | 0.929 / 0.856 | 诊断 |
| longPress.sync | 1.922 / 3.091 / 5.381 | 1.628 / 2.513 / 3.100 | 0.847 / 0.813 / 0.576 | 0.894 / 0.863 | 诊断 |
| horizontal.update | 0.493 / 0.784 / 1.813 | 0.241 / 0.359 / 0.559 | 0.489 / 0.457 / 0.309 | 0.607 / 0.486 | 诊断 |
| vertical.update | 0.529 / 0.827 / 1.842 | 0.243 / 0.358 / 0.793 | 0.460 / 0.432 / 0.430 | 0.581 / 0.465 | 诊断 |
| tapDrag.update | 0.542 / 0.864 / 2.230 | 0.251 / 0.337 / 0.467 | 0.462 / 0.390 / 0.209 | 0.510 / 0.419 | 诊断 |
| pan.update | 0.537 / 0.940 / 2.113 | 0.244 / 0.348 / 0.786 | 0.454 / 0.370 / 0.372 | 0.492 / 0.430 | 诊断 |
| pinch.update | 0.548 / 1.031 / 2.080 | 0.381 / 0.548 / 1.544 | 0.696 / 0.531 / 0.742 | 0.859 / 0.656 | 诊断 |
| rotation.update | 0.513 / 0.789 / 1.683 | 0.376 / 0.532 / 0.739 | 0.733 / 0.674 / 0.439 | 0.850 / 0.739 | 诊断 |
| twoPan.update | 0.536 / 0.992 / 2.666 | 0.387 / 0.544 / 1.693 | 0.722 / 0.548 / 0.635 | 1.028 / 0.661 | 诊断 |
| horizontalCancel.update | 0.495 / 0.789 / 1.346 | 0.255 / 0.336 / 0.416 | 0.515 / 0.426 / 0.309 | 0.695 / 0.444 | 诊断 |
| verticalCancel.update | 0.518 / 0.814 / 1.696 | 0.254 / 0.342 / 0.483 | 0.491 / 0.420 / 0.285 | 0.648 / 0.440 | 诊断 |
| panCancel.update | 0.505 / 0.831 / 1.438 | 0.247 / 0.335 / 0.480 | 0.490 / 0.403 / 0.334 | 0.714 / 0.443 | 诊断 |
| cancel.sync | 1.523 / 2.953 / 5.113 | 1.472 / 2.375 / 4.156 | 0.966 / 0.804 / 0.813 | 1.160 / 0.857 | 诊断 |
| raw.update | 0.532 / 0.815 / 1.779 | 0.255 / 0.354 / 0.597 | 0.479 / 0.435 / 0.336 | 0.626 / 0.454 | 诊断 |
| raw10.update | 0.906 / 1.655 / 2.832 | 0.901 / 1.514 / 2.867 | 0.994 / 0.915 / 1.012 | 1.211 / 0.999 | 诊断 |
| raw100.update | 5.381 / 8.943 / 11.176 | 7.077 / 10.320 / 12.529 | 1.315 / 1.154 / 1.121 | 1.740 / 1.253 | 诊断 |
| rawLeaf10.update | 0.789 / 1.457 / 2.760 | 0.255 / 0.347 / 0.907 | 0.324 / 0.238 / 0.329 | 0.462 / 0.276 | 诊断 |
| rawLeaf100.update | 3.258 / 5.704 / 7.168 | 0.262 / 0.398 / 0.602 | 0.080 / 0.070 / 0.084 | 0.092 / 0.078 | 诊断 |
| panZoom.update | 0.581 / 0.991 / 2.081 | 0.336 / 0.472 / 0.740 | 0.579 / 0.476 / 0.356 | 0.660 / 0.559 | 诊断 |
| hover.update | 1.734 / 3.495 / 5.234 | 1.866 / 3.602 / 5.570 | 1.076 / 1.031 / 1.064 | 1.295 / 1.168 | 诊断 |
| wheel.update | 0.799 / 1.471 / 3.044 | 0.624 / 1.040 / 3.057 | 0.781 / 0.707 / 1.004 | 1.071 / 0.824 | 诊断 |
| wheelConsumed.update | 0.799 / 1.891 / 3.669 | 0.619 / 1.162 / 3.436 | 0.774 / 0.614 / 0.937 | 1.021 / 0.810 | 诊断 |

| gesture | 官方 p50/95/99 | 引擎 p50/95/99 | 比值 p50/95/99 | 95% CI 上界 p50/95 | 结论 |
|---|---:|---:|---:|---:|---|
| tap.full | 5.353 / 10.728 / 32.328 | 2.856 / 4.247 / 8.613 | 0.534 / 0.396 / 0.266 | 0.723 / 0.461 | 通过 |
| tapPhases.full | 5.678 / 10.400 / 36.403 | 3.091 / 4.809 / 12.997 | 0.544 / 0.462 / 0.357 | 0.746 / 0.523 | 通过 |
| mouseTap.full | 7.439 / 14.606 / 55.319 | 4.581 / 7.588 / 27.666 | 0.616 / 0.519 / 0.500 | 0.816 / 0.605 | 通过 |
| mouseConnected.full | 5.231 / 9.872 / 35.856 | 2.498 / 3.888 / 7.872 | 0.478 / 0.394 / 0.220 | 0.654 / 0.426 | 通过 |
| secondary.full | 7.006 / 13.991 / 61.466 | 4.203 / 7.238 / 40.953 | 0.600 / 0.517 / 0.666 | 0.732 / 0.560 | 通过 |
| tap10.full | 29.708 / 75.128 / 197.050 | 13.908 / 20.850 / 31.359 | 0.468 / 0.278 / 0.159 | 0.533 / 0.336 | 通过 |
| tapExit.full | 6.903 / 13.078 / 32.541 | 3.450 / 5.369 / 12.622 | 0.500 / 0.411 / 0.388 | 0.594 / 0.454 | 通过 |
| doubleTap.full | 14.584 / 26.019 / 77.500 | 7.197 / 12.141 / 23.075 | 0.493 / 0.467 / 0.298 | 0.691 / 0.507 | 通过 |
| longPress.full | 8.142 / 15.941 / 50.844 | 3.241 / 5.006 / 8.787 | 0.398 / 0.314 / 0.173 | 0.562 / 0.354 | 通过 |
| horizontal.full | 95.975 / 182.425 / 272.475 | 44.675 / 73.850 / 108.375 | 0.465 / 0.405 / 0.398 | 0.656 / 0.452 | 通过 |
| horizontal.update | 1.299 / 2.429 / 3.843 | 0.552 / 0.900 / 1.289 | 0.425 / 0.371 / 0.336 | 0.602 / 0.413 | 通过 |
| vertical.full | 97.888 / 186.600 / 286.425 | 42.500 / 69.650 / 94.850 | 0.434 / 0.373 / 0.331 | 0.496 / 0.412 | 通过 |
| vertical.update | 1.330 / 2.480 / 3.864 | 0.527 / 0.853 / 1.061 | 0.396 / 0.344 / 0.275 | 0.457 / 0.376 | 通过 |
| tapDrag.full | 112.913 / 234.925 / 332.675 | 49.100 / 80.075 / 129.150 | 0.435 / 0.341 / 0.388 | 0.486 / 0.387 | 通过 |
| tapDrag.update | 1.507 / 3.149 / 4.579 | 0.605 / 0.955 / 1.377 | 0.401 / 0.303 / 0.301 | 0.449 / 0.355 | 通过 |
| pan.full | 99.050 / 199.875 / 276.675 | 42.750 / 73.775 / 129.625 | 0.432 / 0.369 / 0.469 | 0.521 / 0.411 | 通过 |
| pan.update | 1.338 / 2.730 / 3.814 | 0.532 / 0.885 / 1.458 | 0.398 / 0.324 / 0.382 | 0.471 / 0.370 | 通过 |
| pinch.update | 2.227 / 4.655 / 8.052 | 0.783 / 1.530 / 2.521 | 0.351 / 0.329 / 0.313 | 0.430 / 0.365 | 通过 |
| rotation.update | 2.268 / 4.200 / 8.783 | 0.796 / 1.553 / 2.652 | 0.351 / 0.370 / 0.302 | 0.430 / 0.402 | 通过 |
| twoPan.update | 2.448 / 5.725 / 11.739 | 0.869 / 1.495 / 2.450 | 0.355 / 0.261 / 0.209 | 0.404 / 0.309 | 通过 |
| horizontalCancel.update | 1.238 / 2.386 / 3.990 | 0.563 / 0.902 / 1.470 | 0.455 / 0.378 / 0.368 | 0.650 / 0.423 | 通过 |
| verticalCancel.update | 1.281 / 2.388 / 3.969 | 0.577 / 0.877 / 1.189 | 0.451 / 0.367 / 0.300 | 0.634 / 0.413 | 通过 |
| panCancel.update | 1.263 / 2.274 / 3.729 | 0.573 / 0.875 / 1.152 | 0.454 / 0.385 / 0.309 | 0.638 / 0.410 | 通过 |

## 点击分段诊断（µs）

各阶段分别取批均值的 p50 / p95。start 和 end 是 Down（含命中）和 Up 的同步派发窗口，不是 onTapDown / onTapUp 回调本身。sync 是两段之和，full 还计入虚拟间隔推进和末尾微任务。settled 从同一个 Down 起累计到反馈结清，包括虚拟推进 600 ms；mouseTap 每笔 Add 在计时前、Remove 计入 settled，mouseConnected 仅在首次预热时 Add，在最后一批计时结束后 Remove。各段分位数不能相加。原始输入下 tap 和 tapPhases 业务相同，均不参与手势计分。

| 点击阶段 p50/95 | Listener | 引擎原始 | GestureDetector | 引擎手势 |
|---|---:|---:|---:|---:|
| tap.start | 1.012 / 1.709 | 1.078 / 1.678 | 3.095 / 6.100 | 1.478 / 2.266 |
| tap.end | 0.656 / 1.203 | 0.500 / 0.769 | 1.700 / 3.094 | 1.063 / 1.584 |
| tap.settled | 1.941 / 3.334 | 1.891 / 2.994 | 5.463 / 10.863 | 3.234 / 4.825 |
| tapPhases.start | 1.052 / 1.863 | 1.100 / 1.700 | 3.272 / 5.909 | 1.613 / 2.569 |
| tapPhases.end | 0.684 / 1.328 | 0.506 / 0.775 | 1.813 / 3.166 | 1.156 / 1.738 |
| tapPhases.settled | 2.025 / 3.650 | 1.916 / 3.028 | 5.800 / 10.650 | 3.478 / 5.406 |
| mouseTap.start | 2.300 / 4.034 | 2.944 / 5.141 | 4.859 / 9.375 | 3.011 / 5.041 |
| mouseTap.end | 0.856 / 1.406 | 0.738 / 1.153 | 1.945 / 3.269 | 1.284 / 2.072 |
| mouseTap.settled | 4.922 / 8.759 | 5.456 / 9.928 | 9.166 / 18.834 | 6.097 / 10.575 |
| mouseConnected.start | 1.166 / 2.000 | 1.206 / 1.847 | 3.066 / 5.753 | 1.281 / 2.006 |
| mouseConnected.end | 0.772 / 1.384 | 0.600 / 0.928 | 1.659 / 2.988 | 1.006 / 1.563 |
| mouseConnected.settled | 2.230 / 3.797 | 2.128 / 3.344 | 5.331 / 10.019 | 2.609 / 4.066 |
| secondary.start | 2.406 / 3.991 | 2.763 / 4.584 | 4.553 / 9.053 | 2.953 / 5.209 |
| secondary.end | 0.884 / 1.419 | 0.703 / 1.128 | 1.833 / 3.216 | 0.972 / 1.572 |
| secondary.settled | 5.133 / 8.534 | 5.119 / 8.625 | 8.639 / 17.828 | 5.684 / 10.266 |
| tap10.start | 1.770 / 3.259 | 4.141 / 6.025 | 20.527 / 49.400 | 7.342 / 11.428 |
| tap10.end | 1.003 / 1.916 | 1.780 / 2.556 | 8.128 / 12.363 | 5.936 / 8.213 |
| tap10.settled | 3.075 / 5.656 | 6.313 / 9.097 | 29.844 / 75.203 | 17.323 / 25.241 |

## 复算与重跑

在仓库根目录用 PowerShell 7，先复算已经归档的批数据（无需 Flutter 设备）：

```powershell
$bench = 'packages/benchmarks/test/src/cores/div/event'
dart "$bench/profile_report.dart" "$bench/profile.csv.gz"
```

重跑用独立空目录及本地已缓存的依赖，复制仓库自带的 Windows runner，不改主应用。以下在**新 PowerShell 会话**执行：

```powershell
$ErrorActionPreference = 'Stop'
$bench = 'packages/benchmarks/test/src/cores/div/event'
$temp = Join-Path 'D:\.temp' ('event_profile_' + [guid]::NewGuid().ToString('N'))
$win = Join-Path $temp 'app'
New-Item -ItemType Directory -Path "$win/lib" | Out-Null
$env:TEMP = $env:TMP = $temp
foreach ($f in git ls-files example/windows/) {
  $dest = Join-Path $win $f.Substring(8)
  New-Item -ItemType Directory -Path (Split-Path -Parent $dest) -Force | Out-Null
  Copy-Item -LiteralPath $f -Destination $dest
}
$cpp = "$win/windows/runner/flutter_window.cpp"
(Get-Content -LiteralPath $cpp -Raw).Replace('this->Show();', '// Hidden') | Set-Content -LiteralPath $cpp
foreach ($f in 'profile.dart','profile_run.dart','workload.dart','targets.dart','trace.dart') {
  Copy-Item -LiteralPath "$bench/$f" -Destination "$win/lib/$f"
}
$core = (Resolve-Path packages/core_widgets).Path.Replace('\','/')
$pub = (Get-Content packages/benchmarks/pubspec.yaml -Raw).Replace('dev_dependencies:', 'dependencies:')
$pub.Replace('path: ../core_widgets', "path: $core") + "`nflutter:`n  uses-material-design: true" |
  Set-Content -LiteralPath "$win/pubspec.yaml"
if (-not (Test-Path -LiteralPath packages/benchmarks/pubspec.lock)) {
  Push-Location packages/benchmarks
  try {
    flutter pub get --offline
    if ($LASTEXITCODE) { throw 'benchmarks pub get' }
  } finally { Pop-Location }
}
Copy-Item -LiteralPath packages/benchmarks/pubspec.lock -Destination $win
Push-Location $win
try {
  flutter pub get --offline
  if ($LASTEXITCODE) { throw 'pub get' }
  flutter build windows --profile --no-pub -t lib/profile.dart
  if ($LASTEXITCODE) { throw 'build' }
} finally { Pop-Location }

$app = "$win/build/windows/x64/runner/Profile"
$cases = 'tap,tapPhases,mouseTap,mouseConnected,secondary,doubleTap,longPress,cancel,raw,raw10,horizontal,vertical,tapDrag,pan,pinch,panZoom,hover,wheel,raw100,rawLeaf10,rawLeaf100,rotation,horizontalCancel,verticalCancel,panCancel,tap10,tapExit,twoPan,wheelConsumed'.Split(',')
$env:EVENT_WARMUP = '20'
$env:EVENT_BATCHES = '200'
foreach ($i in 0..19) {
  $order = @(0..28 | ForEach-Object { $cases[($_ + 7 * $i) % 29] })
  if ($i % 2) { [array]::Reverse($order) }
  $env:EVENT_CASES = $order -join ','
  $pair = if ($i % 2) { 'engine','flutter' } else { 'flutter','engine' }
  foreach ($base in 'listener','gesture') {
    $env:EVENT_BASELINE = $base
    foreach ($side in $pair) {
      $env:EVENT_MODE = $side
      $env:EVENT_OUTPUT = "$temp/run$i-$side-$base.csv"
      $p = Start-Process -FilePath "$app/example.exe" -WorkingDirectory $app -WindowStyle Hidden -PassThru -Wait
      if ($p.ExitCode) { throw "失败：$env:EVENT_OUTPUT" }
    }
  }
}
dart "$bench/profile_report.dart" "$temp/run" "$temp/samples.csv.gz"
```

每次使用新的输出文件，已存在时进程返回 73。复算 20 轮历史归档时，在文件名前加 `--v25`（25 场景，`8edec99`）或 `--legacy`（24 场景）。报告工具拒绝漏批、重复批、缺轮和不等的每批交互数。只跑少量场景时可直接设置 `EVENT_CASES`、`EVENT_BATCHES` 和 `EVENT_WARMUP` 查看单进程 CSV，不能拿短跑代替上面的完整报告。
