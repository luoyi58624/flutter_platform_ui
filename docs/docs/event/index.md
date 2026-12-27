# EventEngin 事件引擎

`EventEngin` 把一个 `RenderBox` 和一份 `Event` 声明绑定起来。盒子负责几何命中，引擎负责把命中的指针序列变成点击、拖拽、缩放等回调。它不注册 Flutter 手势识别器，也不等待手势竞技场裁决。

| 要做的事 | 从这里开始 |
| --- | --- |
| 给现有 `Div` 加交互 | 传 `event: Event(...)`。`Div` 已负责绑定和释放，不要再创建第二个引擎。 |
| 给自己的 `RenderBox` 加输入 | 见下方完整示例；独立应用要先安装输入根。 |
| 处理冒泡、激活键、长按或鼠标键 | [输入与传播](./input) |
| 做嵌套拖动、滚轮、多指缩放 | [位移接力与多指](./relay) |
| 查具体签名 | [EventEngin](./engine) · [Event 与 EventConfig](./config) · [回调详情](./details) |

## 先看一个真正的 RenderBox

在色块的不同位置点击。读数是相对于这个盒子左上角的逻辑像素，不是页面坐标。接收点击的是 `RenderInputBox`，其子组件只绘制背景和文字。

<flutter-preview name="eventHost">

::: code-group

<<< @/../lib/examples/host.dart#demo [使用]

<<< @/../lib/examples/host.dart#host [RenderBox]

<<< @/../lib/examples/host.dart#entry [独立入口]

:::

</flutter-preview>

网页预览已由 Flutter 启动，因此外层使用一个 `Div` 提供命中路径，不替换现有 binding。独立运行下面的完整文件时无需外层 `Div`。在仓库的 `docs/` 下执行 `flutter run -t lib/examples/host.dart` 即可单独体验。

## 两种接入方式

### 已有 Flutter 应用

```dart
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart' show Event;

Div(
  event: Event(onTap: (e) => openAt(e.globalPosition)),
  child: '打开',
);
```

无需更换应用入口。带输入能力的 `Div` 把 Flutter 收集到的实际命中路径交给引擎，同一条路径只投递一次。未接管的 view 仍执行 Flutter 原有派发；**双方不会替对方裁决胜负**。在外层再包一个 `GestureDetector`，不能指望它自动取消内部点击。

### 独立输入根

<<< @/../lib/examples/host.dart#entry

1. 在 `runApp`、`WidgetsFlutterBinding.ensureInitialized()` 和任何会创建 binding 的插件之前调用 `EventEngin.ensureInitialized()`。已有普通 binding 时再调用会抛出 `StateError`。
2. `EventEngin.root(child: ...)` 登记当前 Flutter view。每个 view 只能登记一次，其他 view 不受影响。用 `EventEngin.ownsView(View.of(context).viewId)` 检查。
3. 根离树时注销对应 view。仅创建 binding、没有登记 view，不会接管该 view。

::: warning 边界是整个 view，不是 child 的矩形
登记后该 view 的原始指针不再走官方 `Listener`、`GestureDetector` 和 `pointerRouter`。仍依赖这些入口的页面不要整体套根。安装根也不会自动把任意盒子变成事件宿主，盒子仍须绑定引擎并参与命中。
:::

## 绑定和释放

<<< @/../lib/examples/host.dart#host

- **绑定一次**：`EventEngin(this, event)` 建立宿主关联。重复绑定同一盒子会抛出 `StateError`。`EventEngin.of(render)` 只查这个渲染对象，不沿父链搜索；离树或释放后返回 `null`。
- **更新声明**：直接赋 `input.event = value`。声明的等值比较不区分同一位置上的新旧闭包，不能先用 `==` 拦截。只换闭包不打断正在进行的手势；改了回调集合后，无法继续的能力会退出。赋 `null` 会取消在途交互。
- **临时离树**：`super.attach(owner)` 后调用 `input.attach()`；先 `input.detach()` 再 `super.detach()`。同帧同 view 内重挂可以保留按压，帧尾仍离树或移至另一 view 时结清旧序列。
- **取消和禁用**：`input.cancel()` 结束当前输入和反馈，但允许新输入。`input.disabled = true` 还阻止下一轮。关闭整个区域前用 `EventEngin.cancelSubtree(root)`，有交互的后代先于父节点结束。
- **销毁**：`input.dispose()` 注销宿主，随后执行 `super.dispose()`；销毁后不能再挂接。

::: details 可直接运行的完整 Dart 文件
<<< @/../lib/examples/host.dart
:::

## 一笔指针如何派发

| 时机 | 引擎做什么 | 宿主应做什么 |
| --- | --- | --- |
| 仅执行命中测试 | 收集几何和矩阵，不触发回调 | 只回答是否命中，不在 `hitTest` 中做业务操作 |
| Down / PanZoomStart | 按实际命中顺序登记宿主和变换；先处理原始输入，再启动所需手势 | 在同步回调内决定是否停止传播、保留焦点或认领 |
| Move / PanZoomUpdate | 用指针编号找到既有路线，按登记的矩阵换算各层坐标，不逐帧回查祖先 | 读取局部坐标；需要接力时只消费能处理的位移 |
| Up / Cancel | 释放、换指或取消。单击若仍需等待连击窗口，确认回调可稍后到达 | 在完成与取消两条路径都清理临时状态 |
| Hover / Signal | 每笔按当前命中处理，不借用按下路线 | 滚轮按需消费；没有处理就留下余额 |
| 按键 / 焦点 | 从当前焦点宿主沿渲染祖先链派发 | 自定义宿主连接焦点系统，见[键盘与焦点](./input#keyboard) |

输入端只按需创建按压、连击、拖拽、缩放、键盘状态。只注册单击不需要建立旋转识别器；触摸测速在真实移动后才需要。不要为了“完整”给所有回调填空函数：是否声明回调会改变候选集合和时序。

## 自绘盒子的接入细节

`input.hitTestSelf(position)` 只回答自身是否阻挡后方。上例针对默认 `opaque`。`deferToChild` 依赖子节点命中；`translucent` 需要宿主在范围内追加自己的 `BoxHitTestEntry`，同时允许后方继续命中。只重写 `hitTestSelf` 并返回 `false` 不能留下透明命中记录。仅声明键盘、焦点不会占用空白区域。

| 需求 | 对接点 |
| --- | --- |
| 圆角、裁剪或特殊点击边界 | `hitBoundsContainsGlobal` 以全局点判断点击范围，不能替代首次几何命中 |
| 内容起点不同于布局盒 | `contentOrigin` 返回需从已变换的局部坐标扣除的偏移；特殊映射用 `localPositionResolver`，不要重复变换 |
| 绘制按压反馈 | 监听 `onTapChanged`，按需 `markNeedsPaint()`。`pressed` 表示指针按下，`pressVisible` 包含延迟释放的反馈及激活键 |
| 观察进行中的手势 | `pointerCount`、`dragging`、`scaling` 只读，查询不会创建手势 |
| 鼠标进入、离开 | 宿主接入 Flutter 鼠标跟踪后分别转发给 `handlePointerEnter` 和 `handlePointerExit`；`cursor` 需由宿主呈现 |
| 键盘和焦点 | 在焦点节点上转交 `notifyKeyEvent`、`notifyFocusChanged`，指针请求焦点时用 `rememberFocusPosition` 保存位置 |

完整签名、参数与返回类型见 [EventEngin API](./engine)。
