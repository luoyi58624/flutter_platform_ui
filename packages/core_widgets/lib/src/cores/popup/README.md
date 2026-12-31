# Popup

从 `package:core_widgets/cores.dart` 导入 `Popup`、`PopupState`、`PopupTransition`、`PopupPlacement`、`PopupGeometry`、`PopupTrigger`、`PopupDismiss`、`HoverIntent`、`LongPressIntent`。仅使用浮层不需要安装 Base 或品牌包。

## 统一内容与操作入口

```dart
Popup(child: target, builder: buildContent);
Popup.pointer(child: target, builder: buildContent);
```

两种构造都用 `builder` 构建内容，可选的 `popupBuilder: (context, child) => Div(child: child)` 只负责包裹外壳。组件没有默认外观，不读取菜单模型，也不接管条目动作。

只有面板内容和过渡可以通过 `Popup.of(context)` 获取所属的 PopupState；`maybeOf` 在面板外返回 null。触发器通过 `GlobalKey<PopupState>` 操作自己的弹窗。嵌套时，内层触发器仍属于外层面板。

- `open()`：元素模式打开时跟随触发器。退场期间保留最后一次布局的锚点和方位配置，即使列表立即重排也不跟着跳行；重开时继续当前动画并恢复跟随。
- `open(position: globalPosition)`：指针模式必须提供全局坐标；换坐标时旧内容固定原处退场，新内容从头进入。
- `close(immediate: false)`：关闭子弹窗，再播放本层退场；immediate 为 true 时直接销毁面板。
- `toggle(position: ...)`：打开时需要满足所属模式的坐标要求，关闭时无需坐标。
- `isOpen`：退场开始即为 false，不代表内容已经完成移除。

嵌套时，`Popup.of(context).close()` 只关闭最近一层及其子层。原先调用 `MenuScope` 的 `close` 关闭整组的代码，改为给根弹窗设置 `GlobalKey<PopupState>`，再调用 `rootKey.currentState?.close()`。只需要关闭回调时，也可以在根面板的 `builder` 中取得 `Popup.of(context).close` 并传给后代。

## 系统返回

两种构造都提供 `preventBack`，默认 `false`。启用后，弹窗打开期间，系统返回或 `Navigator.maybePop` 优先关闭当前路由最后打开且启用拦截的弹窗。每次只处理一层，退场不继续拦截。指针换坐标不会多占一层。

需要手动控制时，给 `Popup` 传入 `key: popupKey` 和 `triggers: const {}`，通过 `GlobalKey<PopupState>` 的 `currentState` 调用 `open()`、`close()` 或 `toggle()`。

## 过渡与定位结果

两种构造默认无动画。通过 `transition` 指定过渡，时长由过渡管理。关闭立即停止交互，面板保留到退场完成。

```dart
Popup(transition: const .expand(), child: target, builder: buildContent);
Popup.pointer(transition: const .slide(), child: target, builder: buildContent);
```

- `.slide()`：从靠近目标的一侧滑入，方向随实际定位翻转。
- `.connected()`：从锚点按两轴尺寸比例平移、缩放并淡入，内容延后出现。进退场基准为 225ms / 125ms，大面板按占屏比例延长；减少动态效果时只做淡入淡出。
- `.expand()`：只沿实际展开方向缩放，交叉轴不变；居中或指针模式按纵向展开。

`Popup.of(context)` 返回 State，可直接读取活动面板的 `position`、`geometry` 和 `animation`，不订阅定位变化。连续右键时，退场面板需通过 `Popup.watch(context)` 读取自身数据。

自定义过渡继承 `PopupTransition`，实现 `build(context, animation, child)`。需要分层时覆写 `buildContent(context, animation, child)`。从外到内依次为 `build → popupBuilder → buildContent → builder`。省略外壳时，内容过渡作用于整个 `builder` 结果。两层过渡共用当前面板的动画，不会逐帧重建两个业务 builder。

面板后代用 `Popup.watch(context)?.animation` 读取本面板的动画，可直接交给 `FadeTransition` 等组件。指针更换位置时，新旧面板共享 State，但各自拥有独立的动画。

`Popup.watch(context)?.geometry` 在面板或 `PopupTransition.build` 中订阅最终定位。首次测量或作用域外返回 null。指针面板以零尺寸矩形为目标，按翻转结果确定动画原点。不要用结果反向改变本次面板尺寸。直接读取 `geometry.anchorRect` 和 `geometry.panelRect` 即可获取边界。

- `anchorRect` 和 `panelRect` 使用根 Overlay 坐标，包含偏移和边界避让的结果。
- `direction` 为翻转后实际采用的主轴方向，居中和 `positionBuilder` 自定义定位没有固定展开边，返回 null。
- `PopupGeometry` 是按值比较的不可变类，不再是 record。`targetOrigin` 是目标矩形内的对齐点；`arrowTarget` 是目标中心在面板边缘的局部落点，无方向时取面板中心。
- `origin` 是目标对齐点投影到面板后的局部 Alignment，可直接传给 `ScaleTransition.alignment`。外侧定位按照实际展开边取点，例如 `.leftStart`、`.left`、`.leftEnd` 分别取目标左上角、左边中点、左下角；翻转、镜像后随实际方位变化。覆盖、居中和自定义定位仍投影目标中心。箭头指向不受动画原点影响。

## 自动触发

两种构造都支持 `triggers`，可组合 `pointerDown`、`click`、`rightClick`、`longPress`、`hover`。元素模式默认手动打开，指针模式默认点击打开。

两种构造共用 `hoverIntent` 和 `longPressIntent`。只配置行为不会启用触发器。长按默认响应手指和触控笔。在同一台 Windows 触屏电脑上，鼠标可悬停显示提示，按住再松开仍可点击按钮，手指则可长按显示提示。

```dart
Popup(
  triggers: const {.hover, .longPress},
  hoverIntent: const HoverIntent(openDelay: Duration(milliseconds: 500)),
  longPressIntent: const LongPressIntent(
    showDuration: Duration(seconds: 3),
    haptics: true,
  ),
  dismissOn: const {.outsidePress, .escape},
  placement: .top,
  offset: const Offset(0, 8),
  builder: buildContent,
  child: target,
);
```

### 悬停 HoverIntent

| 参数 | 默认值 | 作用 |
| --- | --- | --- |
| `devices` | `null` | 接受 Flutter 派发的所有悬停设备，也可限制为 `{.mouse}` |
| `openDelay`、`closeDelay` | 150、100 毫秒 | 等待打开和离开后等待关闭的时间 |
| `moveTolerance` | `null` | 等待期间相对起点移动超过指定距离就重新计时，默认可自由移动 |
| `enterable` | `true` | 移入面板取消离开倒计时。设为 false 仍能点击面板 |
| `closeOnExit` | `true` | 离开后自动关闭。关闭此项时，提前离开仍取消待打开任务 |
| `closeOnPress` | `false` | 按下触发元素时关闭由悬停打开的弹窗 |
| `showDuration` | `null` | 悬停成功打开后的最长显示时长 |
| `safePolygon` | `true` | 跨过目标到面板的间隙时延长关闭等待，指针模式只检测面板 |
| `safePolygonPadding` | 0 | 计算安全区域前向外扩展的逻辑像素数 |

### 长按 LongPressIntent

| 参数 | 默认值 | 作用 |
| --- | --- | --- |
| `devices` | `{.touch, .stylus}` | 在参与手势竞争前筛选设备，空集合禁用长按 |
| `openDelay` | `null` | 长按识别时间，沿用 Event 全局配置，默认 500 毫秒 |
| `cancelDistance` | `null` | 识别前允许偏离按下点的距离，沿用 Event 长按容差，默认 `kTouchSlop` |
| `haptics` | `false` | 手指或触控笔长按成功打开时提供轻触感 |
| `showDuration` | `null` | 本次长按打开后的显示时长，默认不计时 |
| `startTimerOnRelease` | `false` | 等触发的指针松开再计时，搭配 `Duration.zero` 实现松手即关，指针取消时立即关闭 |
| `keepOpenOnHover` | `true` | 移入面板或支持悬停的触发元素时取消自动关闭 |
| `keepOpenOnPress` | `true` | 按下面板时取消自动关闭 |

两种 `showDuration` 只作用于各自触发的打开。主动关闭、更换触发配置或卸载时清理对应的计时器和指针监听。

## 元素模式

默认构造根据 child 的布局位置展示并跟随元素，不接管焦点。`placement` 使用 `PopupPlacement` 指定首选方位，默认 `.bottom` 在目标下方居中。上下展开时 Start / End 对应左边和右边，左右展开时对应顶边和底边。所有方位都按物理边对齐。

`overlapTarget` 默认关闭。开启时保留十二方位的交叉轴对齐和主轴翻转，从目标内部开始展开。例如 `.bottomEnd` 让面板右上角对齐目标右上角。

`.center` 以目标中心为基准，按屏幕坐标应用偏移，越界时平移回安全区域，不翻转，不受 `overlapTarget` 影响。

`offset` 的主轴分量跟随展开方向，交叉轴分量按屏幕坐标偏移。例如 `Offset(0, 8)` 让上方弹窗上移 8，翻转到下方时下移 8。`matchMinWidth` 让面板至少与目标同宽，`crossOffset` 沿目标边缘额外偏移。自定义定位时，`positionBuilder` 接收按 `offset` 平移后的目标矩形。

`dismissOn` 默认为空，可选择以下额外关闭条件。

- `outsidePress` 在面板外按下时关闭，触发元素也属于面板外。
- `escape` 在目标或面板持有焦点时响应 Escape，子控件可以否决。悬停或长按自动打开的元素面板无需先取得焦点；一次只关闭当前最上层的提示，不接管带修饰键的快捷键。手动和点击打开不扩展焦点范围。

目标滚动或窗口改变时同帧重新定位，内容不因此重建；父级主动重建或内容改变时刷新内容。仅内容尺寸变化时，优先沿用当前展开方向，放不下时再比较对侧。目标移动、键盘或窗口改变、定位参数变更时重新按首选方向判断。沿边对齐可镜像。两侧不足时保留可用视口容纳的尺寸并平移，只有面板大于整个视口才限制尺寸。目标滚出视口时保留相对落点，继续跟随并裁剪。

可用视口扣除安全区和键盘遮挡后，再扣除 `viewportPadding`（元素模式默认四边各 8，指针模式默认 0）。`positionBuilder` 在面板测量后执行，优先于覆盖和默认方位策略，结果仍受视口限制；不应更新状态或反向改变本次面板尺寸。

使用 OverlayPortal.overlayChildLayoutBuilder；目标与根 Overlay 之间不能经过 CompositedTransformFollower。

## 指针模式

pointer 构造不测量或跟随 child，hover 延迟结束时使用指针最新坐标。用 `Popup.watch(context)?.position` 读取本面板触发时的全局坐标，退场中的旧面板仍保留自己的坐标。

使用普通 OverlayPortal 和独立的点定位布局：优先右下，水平方向和垂直方向分别避让，最终钳进扣除安全区及键盘遮挡后的可用视口。只按内容取宽，不匹配触发区域。

`Popup.pointer` 和 `ContextMenu` 默认紧贴指针。`offset` 的两个分量独立跟随展开方向，正值向外，负值反向。例如 `Offset(6, 0)` 在向左展开时左移 6，向右展开时右移 6，垂直位置不变。`viewportPadding` 单独控制菜单与可用视口四边的最小间距。

事件复用 Div / Event，遵守 preventDefault，接管后停止传播。打开事件不会把自身关闭。

同一时刻只保留一组活动的指针弹窗。共享最近一个指针祖先的弹窗互斥，即使中间隔着普通元素弹窗，打开新分支也只收起旧的指针分支，不关闭中间的元素弹窗。

整组共用一次外部事件监听。在任意一层面板内按下、使用滚轮或触控板滚动均保持打开；在外部执行上述操作则关闭根层。Esc 关闭当前指针弹窗。

关闭时立即停止交互，焦点高亮随面板一起退场。面板移除时，只有焦点仍在面板内才归还给原控件；退场期间已聚焦的其他控件不会被打断。

元素模式不创建指针模式的焦点域或全局关闭路由。两种模式都在首次需要悬停时创建状态机。同一 key 切换构造时先销毁旧模式的面板及资源。

## 公共辅助能力

- hover_intent.dart：HoverIntent 与独立的悬停意图状态机。
- long_press_intent.dart 提供 LongPressIntent，长按识别由 Event 负责。
- transition/：PopupTransition 与各个内置实现。嵌套面板的自定义过渡可实现 `PopupExitFollower`，在祖先关闭时跟随其退场进度淡出。

参见[弹窗测试](../../../../test/src/cores/popup/)。带箭头的 `PopupBubble` 和提示服务的 `OverlayTransition` 由 [基础组件入口](../../base_widgets/README.md) 提供。
