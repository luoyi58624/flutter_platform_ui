<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# EventEngin API

```dart
import 'package:core_widgets/cores.dart';
```

先看[如何让 RenderBox 响应点击](./)。每个 RenderBox 只创建一个引擎。更换回调时，给 `event` 重新赋值即可。

## EventEngin {#eventengin}

为任意 RenderBox 接入一次命中、同步派发的事件引擎。

::: details 展开 EventEngin 的完整长签名与默认参数
```dart
void notifyFocusChanged(
  bool focused, {
  FocusReason reason = .programmatic,
  Offset? globalPosition,
  Offset? localPosition,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `EventEngin(RenderBox _render, Event? event)` | 绑定盒子与声明，重复绑定同一盒子会报错。 |
| `ValueChanged<bool>? onTapChanged` | 向宿主同步按压样式。 |
| `Offset Function(RenderBox, Offset, PositionedEventDetails?)? localPositionResolver` | 特殊绘制宿主可调整事件的局部坐标。 |
| `bool Function(Offset global)? hitBoundsContainsGlobal` | 宿主的点击边界（圆角、裁剪与变换），默认使用布局盒。 |
| `Offset Function()? contentOrigin` | 命中矩阵已经处理绘制变换时，局部坐标还需扣除的内容原点。 |

### 当前声明与交互状态

| 声明 | 说明 |
| --- | --- |
| `Set<String> get debugRetainedStates` | **仅测试** · 当前仍保留的交互状态，仅用于检查按需分配与清理。 |
| `RenderBox get render` | 引擎所属的盒子。 |
| `static int get debugRetainingHostCount` | **仅测试** · 路线之外仍持有交互状态的宿主数量，仅用于检查登记与释放成对。 |
| `Event? get event` | 当前事件声明，闭包变化不影响进行中的手势。 |
| `bool get disabled` | 当前是否禁用；普通 RenderBox 宿主默认启用。 |
| `bool get pressed` | 当前指针是否仍然按下，不含释放后的视觉保持时间。 |
| `bool get dragging` | 当前是否处于拖动中。 |
| `bool get scaling` | 当前是否处于缩放中。 |
| `bool get pressVisible` | 当前是否显示按压反馈。滚动区内的触摸可先按下再显示，轻点时反馈可延续到松手后。 |
| `int get pointerCount` | 当前按在本节点上的指针数量。 |
| `set event(Event? value)` | 更新当前声明；传 null 取消在途输入。 |
| `set disabled(bool value)` | 禁用时取消当前交互，重新启用后接收新输入。 |

### 输入根与静态方法

| 声明 | 说明 |
| --- | --- |
| `static WidgetsBinding ensureInitialized()` | 在 runApp 或其他 binding 初始化之前调用。 |
| `static Widget root({required Widget child})` | 显式接管当前 view 的输入，其他 view 仍由其原有入口处理。 |
| `static HitTestResult hitTestDragTarget(PointerEvent event)` | 文件拖放等需要按当前指针查找实际落点。只返回几何，不派发事件或解除悬停锁。 |
| `static Drag bindMouseDrag(PointerDownEvent down, Drag drag)` | 为 Flutter 拖放识别器已接受的 `Drag` 保持鼠标光标，仍允许其更新 DragTarget。 返回值应直接交给识别器，结束或取消时自动释放；非鼠标输入原样返回。 |
| `static Offset interruptedVelocity(PointerEvent event)` | **内部协作** · 物理取消发生时供滚动活动结算，失权或程序触发的取消不携带速度。 |
| `static bool ownsView(int viewId)` | 判断当前视图的输入是否由独立事件根处理。 |
| `static VoidCallback observe(PointerRoute callback, {int? viewId, int? pointer})` | **内部协作** · 观察命中派发后的真实指针，不参与手势认领。返回可重复调用的注销函数。 省略 `viewId` 仅用于自行分桶的跨视图观察者；注册期间的当前输入不会补发。 |
| `static EventEngin? of(RenderObject render)` | 获取对应 RenderBox 的事件入口。 |
| `static void cancelSubtree(RenderObject root)` | 结清关闭或禁用的子树里的事件。 空闲宿主的结清没有任何效果，这里只下钻到持有活动输入的分支，仍按子先于父的顺序结清。 |
| `static bool preservesFocus(PointerDownEvent input)` | 读取按下路径上对焦点默认动作的保留标记。 |
| `static bool stopPointerDownPropagation(PointerDownEvent input)` | Flutter 控件接管按压时，阻止后续 Event 宿主登记手势并保留当前焦点。 已有节点停止传播时返回 false。 |
| `static void debugReset()` | **仅测试** · 测试结束后清理残留指针。 |

### 宿主生命周期与输入转发

| 声明 | 说明 |
| --- | --- |
| `void attach()` | 同一帧内允许重新挂接，已销毁的宿主不能复用。 |
| `void detach()` | 同一视图内换父保留按压。帧尾仍未重挂或移到另一视图时，结清旧输入。 |
| `bool hitTestSelf(Offset position)` | 仅回答自身是否挡住后方；纯键盘和焦点声明不会占用空白命中。 |
| `void handlePointerEnter(PointerEnterEvent event)` | 交付鼠标进入事件。 |
| `void handlePointerExit(PointerExitEvent event)` | MouseTracker 按命中顺序报告离开，可直接由内向外派发。 |
| `void rememberFocusPosition(Offset global, Offset local)` | 保存指针请求焦点时的坐标。 |
| `notifyFocusChanged(…)` | 沿当前渲染祖先链派发焦点变化。 |
| `KeyEventDetails? notifyKeyEvent(KeyEvent event)` | 转发键盘事件与激活键的按压状态。 |
| `void cancel()` | 结束宿主跟踪的输入和反馈。 |
| `void dispose()` | 释放宿主注册。 |
