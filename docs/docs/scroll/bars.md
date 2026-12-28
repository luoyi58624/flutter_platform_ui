<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 滚动条

```dart
import 'package:core_widgets/cores.dart';
```

这里配置拖动条的外观和行为。控制内容位置用 [ScrollDriver](./driver)，隐藏滚动条用 `const NoScrollbar()`。

## Scrollbar {#scrollbar}

滚动容器的悬浮滚动条，不额外占用布局空间。 鼠标按下轨道立即定位并可继续拖动。手指或触控笔长按滑块后才开始拖动。 将同一份配置传给多个 Scroll 也不会共享状态。每个方向使用宿主已有的滚动位置， 无可滚动范围时不绘制、不拦截输入。默认按平台选择样式，传入 `NoScrollbar` 可关闭。

::: details 展开 Scrollbar 的完整长签名与默认参数
```dart
const Scrollbar({
  bool alwaysVisible = false,
  bool interactive = true,
  Color? thumbColor,
  Color? hoverColor,
  Color? trackHoverThumbColor,
  Color? dragColor,
  Color? trackColor,
  double thickness = 6,
  double? activeThickness,
  double radius = 4,
  OutlinedBorder? thumbShape,
  double minThumbLength = 18,
  double mainAxisMargin = 0,
  double crossAxisMargin = 0,
  Duration fadeDelay = const .new(milliseconds: 600),
  Duration fadeDuration = const .new(milliseconds: 200),
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Scrollbar(…)` | 创建 `Scrollbar`。 |
| `final bool alwaysVisible` | 有滚动范围时是否常驻；否则仅在滚动、悬停和拖动时出现。 |
| `final bool interactive` | 是否允许鼠标直接操作和触摸长按拖动。关闭时只显示进度，不拦截正文。 |
| `final Color? thumbColor` | 常态滑块颜色。 |
| `final Color? hoverColor` | 悬停颜色，未指定时沿用显式指定的 `thumbColor`。 |
| `final Color? trackHoverThumbColor` | 鼠标位于轨道空白处时的滑块颜色。未指定时沿用常态颜色。 |
| `final Color? dragColor` | 拖动颜色，优先于悬停颜色。 |
| `final Color? trackColor` | 轨道底色，默认透明。 |
| `final double thickness` | 常态滑块厚度。 |
| `final double? activeThickness` | 悬停和按住时的厚度，默认与 `thickness` 相同。 |
| `final double radius` | 滑块圆角半径。 |
| `final OutlinedBorder? thumbShape` | 指定时替代 `radius` 绘制滑块，沿用同一轨道、拖动和矩形命中范围。 只绘制滑块本身；例如紧凑的桌面轨道可向内留出物理像素，而不丢失边缘拖动。 |
| `final double minThumbLength` | 滑块最短长度，短视口下自动收缩，保留拖动行程。 |
| `final double mainAxisMargin` | 滑块距轨道两端的距离。 |
| `final double crossAxisMargin` | 滑块距视口外沿的距离。 |
| `final Duration fadeDelay` | 滚动停止或指针离开后保留的时间。 |
| `final Duration fadeDuration` | 淡入和淡出各自的时长。 |
| `Curve get fadeCurve` | 滑块显隐曲线，平台样式可按需覆写。 |
| `Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging})` | 根据子树主题及交互状态决定滑块颜色。 |
| `Widget build(BuildContext context, Widget child, ScrollDriver controller, AxisDirection direction)` | 按 `direction` 读取 `controller` 的位置来装饰 `child`，不要另建滚动位置。 |

## ScrollbarBuilder {#scrollbarbuilder}

在滚动宿主的环境中选择滚动条实现。

`typedef ScrollbarBuilder = Scrollbar Function(BuildContext context)`

## NoScrollbar {#noscrollbar}

关闭单个容器的滚动条，不影响子树中其他滚动容器。

继承 `Scrollbar` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const NoScrollbar()` | 创建 `NoScrollbar`。 |
| `Widget build(BuildContext context, Widget child, ScrollDriver controller, AxisDirection direction)` | 由 Flutter 构建作用域及其子树。 |

## ThemedScrollbar {#themedscrollbar}

跟随子树明暗主题的悬浮滚动条。显式设置的颜色优先于各状态的主题色。

继承 `Scrollbar` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ThemedScrollbar 的完整长签名与默认参数
```dart
const ThemedScrollbar({
  bool alwaysVisible = false,
  bool interactive = true,
  Color? thumbColor,
  Color? hoverColor,
  Color? dragColor,
  Color? trackColor,
  double thickness = 6,
  double? activeThickness,
  double radius = 4,
  double minThumbLength = 18,
  double mainAxisMargin = 0,
  double crossAxisMargin = 0,
  Duration fadeDelay = const .new(milliseconds: 600),
  Duration fadeDuration = const .new(milliseconds: 200),
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ThemedScrollbar(…)` | 创建 `ThemedScrollbar`。 |
| `Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging})` | 按照主题、悬停和拖动状态选择滑块颜色。 |

## AndroidScrollbar {#androidscrollbar}

Android / Fuchsia 的窄边滚动条，触摸时长按滑块后可拖动。

继承 `ThemedScrollbar` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 AndroidScrollbar 的完整长签名与默认参数
```dart
const AndroidScrollbar({
  bool alwaysVisible = false,
  bool interactive = true,
  double thickness = 4,
  double? activeThickness,
  double radius = 0,
  double minThumbLength = 18,
  double mainAxisMargin = 0,
  double crossAxisMargin = 0,
  Duration fadeDelay = const .new(milliseconds: 600),
  Duration fadeDuration = const .new(milliseconds: 200),
  Color? thumbColor,
  Color? hoverColor,
  Color? dragColor,
  Color? trackColor,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `AndroidScrollbar(…)` | 创建 `AndroidScrollbar`。 |

## IosScrollbar {#iosscrollbar}

iOS 悬浮条，手指长按滑块后加宽并开始拖动。

继承 `ThemedScrollbar` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 IosScrollbar 的完整长签名与默认参数
```dart
const IosScrollbar({
  bool alwaysVisible = false,
  bool interactive = true,
  double thickness = 3,
  double? activeThickness,
  double radius = 4,
  double minThumbLength = 36,
  double mainAxisMargin = 3,
  double crossAxisMargin = 3,
  Duration fadeDelay = const Duration(milliseconds: 1200),
  Duration fadeDuration = const .new(milliseconds: 200),
  Color? thumbColor,
  Color? hoverColor,
  Color? dragColor,
  Color? trackColor,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `IosScrollbar(…)` | 创建 `IosScrollbar`。 |

## DesktopScrollbar {#desktopscrollbar}

桌面悬浮条。6 像素滑块居中放在 10 像素轨道中，鼠标按下轨道可直接定位并继续拖动。

继承 `ThemedScrollbar` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 DesktopScrollbar 的完整长签名与默认参数
```dart
const DesktopScrollbar({
  bool alwaysVisible = false,
  bool interactive = true,
  double thickness = 6,
  double? activeThickness,
  double radius = 9999,
  double minThumbLength = 36,
  double mainAxisMargin = 0,
  double crossAxisMargin = 2,
  Duration fadeDelay = const .new(milliseconds: 600),
  Duration fadeDuration = const Duration(milliseconds: 300),
  Color? thumbColor,
  Color? hoverColor,
  Color? dragColor,
  Color? trackColor,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `DesktopScrollbar(…)` | 创建 `DesktopScrollbar`。 |
| `Curve get fadeCurve` | 桌面滚动条的显隐曲线，采用 fastOutSlowIn。 |
| `Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging})` | 依次按拖动、悬停、静止状态取滑块色；没有指定时按亮暗主题选择。 |
