# EventEngin 事件引擎

## 读取点击位置

点击绿色区域的不同角落，对比局部坐标。定位浮层时改用 `globalPosition`。

<flutter-preview name="eventHost" expanded>

::: code-group

```dart [Position]
HookBuilder(
  builder: (_) {
    final label = useState('Tap here');
    return Div(
      event: .new(
        onTap: (e) {
          final x = e.localX.round();
          final y = e.localY.round();
          label.value = 'x  $x    y  $y';
        },
      ),
      child: label.value,
    );
  },
)
```

<<< @/../lib/examples/host.dart#demo [Coordinates]

<<< @/../lib/examples/host.dart#host [RenderBox]

<<< @/../lib/examples/host.dart [Full example]

:::

</flutter-preview>

## 给 Div 添加点击事件 {#两种接入方式}

```dart
import 'package:core_widgets/cores.dart' show Div;

Div(
  event: .new(onTap: (e) => openAt(e.globalPosition)),
  child: 'Open menu',
)
```

## 自定义 RenderBox

把命中测试和挂载、卸载、释放交给同一个引擎实例。

<<< @/../lib/examples/host.dart#host

## 独立应用入口

`EventEngin.root` 会独占视图的指针输入。还需要 Flutter 的 `Listener` 或 `GestureDetector` 时，保留原入口，用 `Div` 接入。

<<< @/../lib/examples/host.dart#entry

```sh
flutter run -t lib/examples/host.dart
```

[指针浮层](../core_widgets/popup#pointer) · [点击与键盘](./input) · [拖动和缩放](./relay)
