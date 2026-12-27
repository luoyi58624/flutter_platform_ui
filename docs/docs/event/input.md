# 输入与传播

`EventEngin` 处理输入，`Event` 声明要监听的回调，`EventConfig` 调整识别条件。事件声明从 `package:core_widgets/event.dart` 导入；引擎、`StopPropagation` 和详情类型从 `package:core_widgets/cores.dart` 导入。

## 哪一层收到点击

点左侧按钮，内外层各加一；点右侧按钮，只增加内层计数。点击浅色背景只会增加外层计数。两个按钮使用相同回调，差别是右侧包了 `StopPropagation`。

<flutter-preview name="eventPropagation">

<<< @/../lib/examples/event.dart#propagation

</flutter-preview>

`StopPropagation` 在主键 `onTapDown` 阶段截断点击，不会屏蔽整棵子树的拖拽、悬停和键盘。要在具体条件下拦截，直接操作详情：

```dart
Event(
  onTapDown: (e) {
    if (editing) e.stopPropagation();
  },
  onTap: (e) => openItem(),
);
```

| 意图 | 操作 | 生效范围 |
| --- | --- | --- |
| 外层连这根指针也不应登记 | `onPointerDown` 中 `e.stopPropagation()` | 阻断该指针后续外层序列 |
| 只拦截某种手势 | 在 `onTapDown` 或 `onDragDown` 中停止传播 | 只影响对应手势，不代替原始 Down 截断 |
| 忽略单笔移动 | 在移动回调中停止传播 | 本笔及相应更新；下一笔仍可继续 |
| 拒绝默认动作 | `e.preventDefault()` | 不等同于停止传播，例如取消按键默认激活 |
| 保留当前输入框焦点 | 指针按下时 `e.preserveFocus()` | 不阻止业务点击；用 `focusPreserved` 查询 |
| 独占仍有效的指针 | `e.eagerGesture(...)` | 返回 `true` 才能执行依赖独占的操作，见[认领](./relay#claim) |

与普通 Flutter 控件混用时，若控件已接管一次原生 `PointerDownEvent`，可调用 `StopPropagation.pointerDown(event)`。它等价于 `EventEngin.stopPointerDownPropagation(event)`，阻止尚未登记的外层宿主并保留焦点；已截断时返回 `false`。`EventEngin.preservesFocus(event)` 可以读取这次按下的焦点标志。

## 点击、连击和长按

`onPointerDown` 是原始按下，`onTapDown` 是点击候选。`onTapUp` 只表示候选收到了配对释放，**真正提交操作用 `onTap`**。例如移出范围、进入拖动或手势被认领，最终都可能没有点击。清理视觉反馈不要只依赖 `onTap`。

- **单击**：只声明 `onTap` 时不必等待双击窗口。`TapEventDetails.downEvent` 保留最初的指针按下；键盘激活改读 `keyEvent`，不要强制解包 `pointerEvent`。
- **连击**：`onDoubleTapDown`、`onTripleTapDown` 对应第 2、3 次按下；`onDoubleTap`、`onTripleTap` 表示确认。`tapCount` 在普通按下与抬起阶段为 0。`ignoreDoubleTapDelay: true` 只让本节点的单击不等待，后续连击仍可能到达，不适合互斥操作。
- **长按**：`onLongPress` 提供最初的按下位置。`longPressDevices` 可以只允许触摸，空集合禁用长按但保留单击。`longPressCancelDistance` 和 `tapCancelDistance` 是两道独立门槛。
- **其他鼠标键**：右键 `Secondary`、中键 `Tertiary`、前进键 `Forward`、后退键 `Back` 各有自己的 `TapDown`、`TapUp` 和 `Tap`，用 `globalPosition` 定位菜单。主键和其他键不要共用一次点击计数来猜测来源。

### 取消参数不是同一种类型

| 回调 | 实参 |
| --- | --- |
| `onPointerCancel` | 原始或合成的 `PointerCancelEvent` |
| `onTapCancel` | `PointerEvent?`；键盘取消时可能为 `null` |
| 自由/轴向拖拽取消、缩放取消 | `CancelEventHandler`，参数是导致取消的 `PointerEvent`，不是详情对象 |

## 局部配置与全局默认值

```dart
import 'package:core_widgets/event.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;

// 在应用入口统一设置。使用 copyWith 保留其他全局选项。
Event.defaultConfig = Event.defaultConfig.copyWith(
  delayTouchDown: const Duration(milliseconds: 60),
);

final actions = Event(
  config: const EventConfig(
    longPressDevices: {PointerDeviceKind.touch},
    longPressDelay: Duration(milliseconds: 420),
    keyboardActivation: .button,
  ),
  onTap: (e) => openItem(),
  onLongPress: (e) => showActions(e.globalPosition),
);
```

每个选项单独按 **实例非空值 → `Event.defaultConfig` → 内建默认值** 读取。局部声明长按时长不会重置全局按压延迟。`delayTouchDown`、`delayTouchUp` 调整视觉反馈，不是业务防抖。测试改动全局配置后应恢复原值。完整默认时间、距离和设备集合见 [EventConfig](./config#eventconfig)。

## 键盘与焦点 {#keyboard}

给 `Div` 传 `EventConfig(keyboardActivation: .button)` 并声明 `onTap`，就能复用指针和键盘的业务逻辑。仅声明原始按键回调不会自动产生可遍历的焦点节点。自定义 `RenderBox` 还需接入实际焦点节点，并把焦点和按键转发到引擎。

| 模式 | 何时激活 |
| --- | --- |
| `none` | 默认，仅派发原始按键 |
| `enter` | Enter 或小键盘 Enter 首次按下 |
| `space` | 空格按下后，在同一视图上松开 |
| `button` | 同时支持上述两种激活 |

`onKeyDown`、`onKeyRepeat`、`onKeyUp` 分开派发。`keyRepeatInterval` 只限制同一按键的重复通知，设 `Duration.zero` 可关闭限流；长按重复不额外点击。`logicalKey` 用于判断语义，`physicalKey` 用于配对，`character` 可能为空。要接管 Enter，可在按键冒泡中调用 `preventDefault()`，避免同一次按键同时触发默认点击。

`onFocus` 和 `onBlur` 的 `focusReason` 表示变化来源。`hasFocus` 包括后代，`hasPrimaryFocus` 只表示自身主焦点。`requestFocus()`、`unfocus()`、`nextFocus()`、`previousFocus()` 要在同步回调中调用；焦点实际变化由 Flutter 稍后提交。节点不存在时请求不会凭空创建一个节点。

## 参考

[完整回调与配置](./config) 按签名列出每个监听入口；[事件详情](./details) 列出每类回调可以读写的成员。
