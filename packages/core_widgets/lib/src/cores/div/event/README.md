# EventEngin

[event.dart](../../../../event.dart) 只提供配置：`Event`、`TableEvent`、`TreeEvent` 和相关配置类型。
[cores.dart](../../../../cores.dart) 提供 `EventEngin`、回调详情、`Div` 与 `StopPropagation`。
引擎不加入、不等待 Flutter 手势竞技场。

## 入口

普通 Div 直接传 `event: Event(onTap: ...)`。自定义 RenderBox 无须套 Div 或转发 handleEvent。
在创建任何 binding 之前初始化，登记要接管的 view：

```dart
void main() {
  EventEngin.ensureInitialized();
  runApp(EventEngin.root(child: const MyApp()));
}
```

`root` 是 **view 级别**的输入边界，不是某个 Widget 的手势开关。
同一 view 只挂一个根，原始指针不再派发给官方 Listener、GestureDetector 或 pointerRouter。
不要给仍依赖这些输入的应用整体套根。未登记的 view 保持默认 Flutter 派发；已有 Div、Image 和文档选区通过
[InputPath](pointer/path.dart) 将一条命中路径交付一次，不参加官方胜负裁决。

```dart
class RenderCard extends RenderProxyBox {
  RenderCard(Event value) {
    input = EventEngin(this, value);
  }

  late final EventEngin input;
  set event(Event value) => input.event = value;

  @override
  bool hitTestSelf(Offset position) => input.hitTestSelf(position);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    input.attach();
  }

  @override
  void detach() {
    input.detach();
    super.detach();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }
}
```

实际几何仍由宿主提供。透明监听必须留下命中记录同时允许后方继续命中；纯焦点、键盘声明不挡空白。
[独立输入测试](../../../../../test/src/cores/div/event/engin_binding_test.dart) 覆盖 RenderBox、RenderProxyBox、命中矩阵、同形替换和失效。
`event` 按对象身份更新，不能依据声明等值跳过新闭包。禁用、取消和销毁同步清理；同帧离树重挂暂存序列。

更新声明可能同步触发取消回调。回调重新指定原声明时，保留它供下一次输入使用，但当前手势仍按原回调结清；指定另一份声明时，不把旧手势的取消转交给新回调。永久 `dispose` 期间不接受重新绑定。见[独立引擎重入测试](../../../../../test/src/cores/div/event/dispatch_reentrancy_test.dart)与[组件测试](../../../../../test/src/cores/div/element/inputs_test.dart)。

## 一次拖动，两种接力

```dart
Event(
  onHorizontalDragUpdate: (e) {
    final requested = availableSwipe(e.remainingPrimaryDelta(Axis.horizontal));
    final used = e.consumePrimaryDelta(Axis.horizontal, requested);
    if (used != 0) applySwipe(used);
  },
);
```

- **同一笔输入**：消费返回本层实际扣除量，各轴独立、有限、同向、不过量。剩余位移只读；上层没有用掉的另一轴不会因中间层锁轴丢失。回调退出后旧详情不能再扣量。
- **换指**：驱动指退出时，只在仍合格的同宿主触点间切换。保持轴、DragStart 和累计偏移，重设位置与测速基线，最后一指退出时才结束。
- **独占**：滑块、选区等需要独占时先检查 `if (!e.eagerGesture(cancelSelfTap: true)) return;`，再执行业务副作用。普通协作不必认领。多指升级先预检所有触点、提交资格，再执行取消；被取消者不会复活。
- **鼠标拖动**：自由和轴向 Drag 起拖时自动锁住光标并暂停途经元素的悬停，只监听 Update 也生效。独占本身不加锁。自行处理原始指针的手柄在抓住时调用 `e.lockMouseDrag()`，路线结束自动释放，Esc 提前结束则调用返回的释放函数。拖放用 `EventEngin.hitTestDragTarget` 查落点，不用短暂解锁；滚轮仍可滚动拖选中的正文。
- **传播**：raw Down 截断整轮外层输入。Move 截断只影响当前笔，不会在 Up 补回。TapDown、DragStart、Scale 和 Rotation 按各自阶段传播。TapUp 只代表配对释放，不保证 Tap 成立。

## 组件观察

组件需要知道命中链以外的输入时，内部用 `EventEngin.observe` 订阅所在视图，也可指定一根指针。返回的注销函数可重复调用；组件结束交互或销毁时必须注销。按指针的回调先于全局观察，均在本次命中处理后执行。回调中新登记的观察者从下一笔开始，注销立即生效。普通点击、拖动和接力无需订阅。

独立根只从 binding 投递，命中查询不触发观察。选区只对尚未消费的整笔滚轮做回退；消费、拒绝默认和平台应答不重复。未接管的视图仍从应用原有入口接收外部指针，独立根不会调用 SDK 的 `route` 或手势竞技场。

## 模块

| 文件 | 职责 |
| --- | --- |
| [声明](../../../events/event.dart)、[详情](details.dart)、[能力位](shape.dart) | 55 个回调；实例配置逐字段回退到 Event.defaultConfig 与内建值 |
| [宿主](engin.dart)、[原始输入](pointer/input.dart)、[序列](pointer/route.dart) | 盒子身份、实际命中顺序、移动、终态与速度 |
| [指针观察](pointer/observer.dart) | 命中外按下、菜单间隙、滑块额外触点、选区拖动和滚轮回退 |
| [认领](relay/ownership.dart)、[拖拽](drag/drag.dart) | 同步失权、按轴消费、短促甩动、驱动指交接 |
| [点击](tap/tap.dart) | 主键、侧键、连击与长按；只推迟声明过的连击窗口，不等官方确认 |
| [多指](multi/scale.dart) | 局部几何、首对方向、跨 ±π 与 PanZoom；触点变化时重设基线 |
| [键盘](keyboard/keyboard.dart) | 焦点冒泡、物理键配对、重复限流和键盘激活 |
| [滚动位置](../../scroll/position.dart) | 滚动物理与轮锁。独立根按 view、设备和轴隔离，最终平台应答由 binding 负责 |

触摸拖动的测速缓冲只在第一次真实移动时分配。换指会重新建立速度基线；按住未动或只有合成移动不采样。业务可以保留每次回调收到的详情，宿主之间不会复用同一个可写对象。

功能验证见 [事件合同](../../../../../test/src/cores/div/event/)，性能验证见 [基准包](../../../../../../benchmarks/test/src/cores/div/event/README.md)。
历史 Event 基线和 EventEngin 的实测不可混为一轮，debug/JIT 数字不代表 profile 或设备帧耗时。
