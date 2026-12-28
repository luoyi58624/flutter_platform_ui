<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 滚动位置与控制器

```dart
import 'package:core_widgets/cores.dart';
```

业务代码通常只需要 [ScrollDriver](#scrolldriver)。[试试定位和监听](./#position)。挂载后读位置，首帧布局后再读范围。

## ScrollDriver {#scrolldriver}

由业务持有的单轴控制器。每个轴使用独立实例，宿主释放时自动解绑。

继承 `ChangeNotifier` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ScrollDriver 的完整长签名与默认参数
```dart
ScrollDriver({
  double initialPixels = 0,
  bool keepOffset = true,
  ValueChanged<ScrollHostPosition>? onAttach,
  ValueChanged<ScrollHostPosition>? onDetach,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ScrollDriver(…)` | 创建 `ScrollDriver`。 |
| `final double initialPixels` | 第一次布局的偏移，单位为逻辑像素。超出实际内容时会被修正。 |
| `final bool keepOffset` | 是否通过 PageStorage 保存停下时的位置。同一路由内的多个列表请设置不同的 PageStorageKey。 |
| `final ValueChanged<ScrollHostPosition>? onAttach` | 视口接入时调用。此时不一定有尺寸，等 hasDimensions 为 true 再读范围。 |
| `final ValueChanged<ScrollHostPosition>? onDetach` | 视口卸载或更换控制器时调用，可在这里移除位置监听。 |
| `Iterable<ScrollHostPosition> get positions` | 已挂载的位置。共用控制器时，各视口的输入与范围仍然独立。 |
| `bool get attached` | 当前是否接入了至少一个视口。 |
| `ScrollHostPosition get position` | 当前挂载的位置。换绑过渡期间以新视口为准。 |
| `double get offset` | 最近接入视口的当前偏移。读取前先检查 attached。 |
| `bool jumpTo(double pixels)` | 未绑定时不安排延迟跳转，避免下一页错误继承命令。 |
| `Future<void> animateTo(double pixels, {required Duration duration, Curve curve = Curves.easeOut})` | 由新的命令、按下或卸载打断时也会完成。 |
| `void stop()` | 停止所有已接入视口的运动，保持当前位置。 |

## ScrollHostPosition {#scrollhostposition}

视口负责提交范围，拖动、惯性、滚轮和显式命令共用同一像素出口。

继承 `ChangeNotifier` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ScrollHostPosition 的完整长签名与默认参数
```dart
Future<void> ensureVisible(
  RenderObject target, {
  double? alignment = 0,
  Duration duration = .zero,
  Curve curve = Curves.ease,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `final BuildContext context` | 创建该位置的滚动宿主，不是某个列表项的上下文。 |
| `final TickerProvider vsync` | **内部协作** · 供惯性、刷新和滚轮动画使用的宿主时钟。 |
| `AxisDirection axisDirection` | 偏移增大时沿内容前进的方向，已考虑 reverse 和阅读方向。 |
| `int? semanticChildCount` | **内部协作** · 读屏使用的业务项总数，不包含纯装饰节点。未知时为 null。 |
| `bool allowImplicitScrolling` | **内部协作** · 后代请求显示自己时是否允许视口自动移动。分页默认为 false。 |
| `double Function(double pixels, double velocity)? snap` | **内部协作** · 松手后用当前偏移和速度计算目标偏移。未指定时自由滑行。 |
| `final ValueNotifier<bool> isScrollingNotifier` | 从停止到运动、从运动到停止时通知。拖动接续惯性时仍为 true。 |
| `final ValueNotifier<int> dimensions` | 布局完成后通知尺寸或可滚动范围变化。值是修订号，不是像素数。 |
| `double velocity` | 惯性或平滑滚轮在当前帧的速度，单位为逻辑像素每秒，正值表示偏移增加。 |
| `ScrollDriver get driver` | 当前绑定的外部或内置控制器。 |
| `Axis get axis` | 本位置对应的水平轴或垂直轴。 |
| `double get devicePixelRatio` | 所在视图的设备像素比，用于计算物理像素的容差。 |
| `bool get reversed` | 主轴方向是否朝上或朝左。 |
| `ScrollPhysics get physics` | 当前轴实际采用的物理实现。先取组件的 physics，再取 Components.scrollPhysics。 |
| `bool get alive` | 位置未释放且宿主仍然挂载，异步回调中可据此判断是否还能发命令。 |
| `bool get hasDimensions` | 是否已经完成第一次可用的视口测量。 |
| `double get viewportDimension` | 主轴可视长度，单位为逻辑像素。 |
| `double get minScrollExtent` | 最小可达偏移。使用中心区段时可以为负。 |
| `double get maxScrollExtent` | 最大可达偏移。它不包含当前视口已能显示的部分。 |
| `double get pixels` | 沿本轴的当前偏移，回弹时可能暂时超出范围。 |
| `double get extentBefore` | 到起点还可滚动的距离，最小为零。 |
| `double get extentAfter` | 到终点还可滚动的距离，最小为零。 |
| `bool get outOfRange` | 是否越过任一边界。 |
| `bool get atEdge` | 是否已经到达或越过起点或终点。 |
| `bool get acceptsInput` | 是否能接收用户输入。除内容尺寸外，还考虑锁定、刷新和嵌套协作。 |
| `ScrollMotion get motion` | 当前控制本轴的动作。 |
| `bool get isDirectDrag` | 当前是否由手指或允许的指针直接拖动，不包括惯性。 |
| `void correctBy(double delta)` | 仅在布局过程中修正锚点，不发起新的输入或驱动动画。 |
| `bool applyDimensions({required double viewport, required double max, double min = 0})` | 一次提交可见长度与偏移范围。返回 false 表示位置被修正，虚拟窗口需要重新定位。 |
| `double setPixels(double target, {bool bounce = false})` | **内部协作** · 写入当帧偏移并返回未移动的余量。bounce 为 true 时允许越界，不会启动新动画。 |
| `int begin(ScrollMotion motion, {VoidCallback? onStop, bool keepChain = false})` | **内部协作** · 所有打断都使先前的 tick 和输入凭证失效；结束回调可能立即发起新命令。 |
| `void stop()` | 中止本轴的运动，完成尚未结束的动画请求。 |
| `void jumpTo(double value)` | 立即定位，自动停下正在进行的动作。非有限值或已卸载时忽略。 |
| `Future<void> animateTo(double value, {required Duration duration, required Curve curve})` | 先将目标限制在可滚动范围内，再按 duration 和 curve 定位。时长为零时立即移动，被打断也会完成 Future。 |
| `ensureVisible(…)` | 沿本轴显露后代 target。alignment 为 0 时对齐起点，1 对齐末端，传 null 只移动使目标可见的最短距离。 |
| `void addEdgeParticipant(NestedScrollParent parent)` | 登记一个边界协作方，下一次拖动开始时生效。 它排在协作链最外侧：折叠头等其他协作方都走不动了才轮到它消费越界位移， 反向移动时它最先回收。 |
| `void removeEdgeParticipant(NestedScrollParent parent)` | 注销边界协作方；进行中的手势不再回调它。 |
| `bool handlePointerSignal(PointerSignalEvent event, [PointerEventDetails? signal])` | 在当前 EventEngin 派发中消费滚轮增量。若没有可用增量则返回 false。 |
| `void pointerScroll(double delta)` | 按逻辑像素立即移动，正值使偏移增大。不做滚轮事件的选轴或加速处理。 |
| `void cancelPointerScroll()` | **内部协作** · 取消仍在平滑执行的滚轮位移，不影响其他运动。 |
| `void dispose()` | 释放本实例持有的资源。 |
