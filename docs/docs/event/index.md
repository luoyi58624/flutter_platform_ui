# EventEngin 事件引擎

`EventEngin` 让 `RenderBox` 能响应点击、拖动和缩放。**用 `Div` 时只需传入 `event`，引擎已经接好了。**

## 点到了哪里？

点绿色方块的左上角，再点右下角。`localX` 是点击处离左边的距离，`localY` 是离上边的距离。

<flutter-preview name="eventHost">

::: code-group

```dart [读取位置]
Event(
  onTap: (e) {
    final x = e.localX.round();
    final y = e.localY.round();
    setState(() => label = 'x  $x    y  $y');
  },
)
```

<<< @/../lib/examples/host.dart#demo [显示坐标]

<<< @/../lib/examples/host.dart#host [自定义 RenderBox]

<<< @/../lib/examples/host.dart [完整示例]

:::

</flutter-preview>

画标记时用 `localPosition`，原点是方块左上角。要在页面上弹出菜单，用 `globalPosition`，原点是当前视图的左上角。

## 给 Div 添加点击事件 {#两种接入方式}

```dart
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart' show Event;

Div(
  event: Event(onTap: (e) => openAt(e.globalPosition)),
  child: '打开菜单',
)
```

已有 Flutter 应用不用改 `main`。接下来可以试试[双击和长按](./input)、[阻止外层一起响应](./input#bubble)或[拖动和缩放](./relay)。

## 给自己的 RenderBox 添加点击事件

上面的绿色方块是一个自定义 `RenderBox`。让它响应点击只需要做三件事：

1. 创建时调用一次 `EventEngin(this, event)`。更新回调时直接给 `input.event` 赋值。
2. 让方块能被点到。示例用 `input.hitTestSelf(position)`，空白处也可以点击。
3. 在 `attach`、`detach` 和 `dispose` 中通知引擎，让它知道方块何时离开页面。

<<< @/../lib/examples/host.dart#host

完整示例可以在 `docs/` 下单独运行：

```sh
flutter run -t lib/examples/host.dart
```

## 什么时候需要 EventEngin.root？

如果整张 Flutter 视图的指针输入都交给引擎，先初始化，再用 `EventEngin.root` 包住应用。独立运行上面的示例时，用的就是这个入口。

<<< @/../lib/examples/host.dart#entry

::: warning 页面还在用 Listener 或 GestureDetector？
保留原来的应用入口。`EventEngin.root` 会接管整个视图的指针输入，包括子组件以外的区域。Flutter 的 `Listener`、`GestureDetector` 和 `pointerRouter` 将收不到这个视图的原始指针事件。
:::

网页预览已有 Flutter 入口，所以在自定义方块外放了一个 `Div`。它把命中结果交给引擎，真正处理点击的仍是 `RenderInputBox`。引擎不参加 Flutter 的手势竞技场，外层 `GestureDetector` 不会自动取消内层的点击。

::: details 自定义 RenderBox 的常见问题

**为什么初始化报错？** `EventEngin.ensureInitialized()` 必须早于 `runApp`、`WidgetsFlutterBinding.ensureInitialized()` 以及会初始化 Flutter 的插件。每个视图只能注册一个根。

**为什么透明区域点不到？** `deferToChild` 要求先点中子组件。`translucent` 需要在范围内加入自己的 `BoxHitTestEntry`，同时允许点到后方内容。直接从 `hitTestSelf` 返回 `false` 不会留下这条记录。

**能不能暂时停用？** `input.cancel()` 只结束这一次操作；`input.disabled = true` 还会阻止下一次。关闭整块区域时，可调用 `EventEngin.cancelSubtree(root)`。

**为什么收不到鼠标移入或键盘事件？** 自定义组件还需要接入 Flutter 的鼠标跟踪和焦点系统，分别转发到 `handlePointerEnter`、`handlePointerExit`、`notifyKeyEvent` 和 `notifyFocusChanged`。用 `Div` 时这些工作已经做好。
:::

[EventEngin 方法](./engine) · [事件和配置](./config) · [回调参数](./details)
