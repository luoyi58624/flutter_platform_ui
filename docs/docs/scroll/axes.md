<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 双轴视口

```dart
import 'package:core_widgets/cores.dart';
```

普通宽内容用 [TwoAxisScroll.virtual](./two-axis)，需要按列裁剪时由自定义视口决定哪些单元格可见。另见[编辑器](./editor)和[表格](./table)。

## TwoAxisScroll {#twoaxisscroll}

单视口双轴滚动：一个视口同时读取横纵两个滚动位置，不嵌套第二个滚动容器。 EventEngin 识别拖动并锁定一个轴，两个方向独立保存偏移与惯性。 内容只有 `viewportBuilder` 返回的那一个视口，按两个偏移自行决定挂载与摆放哪些内容， 因此两个方向都可以只处理视口内的部分。 滚动位置沿用 Scroll 的实现，嵌套接力、平滑滚轮与平台滚动条的表现一致。

继承 `flutter.StatelessWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 TwoAxisScroll 的完整长签名与默认参数
```dart
const TwoAxisScroll({
  Key? key,
  ScrollDriver? horizontalController,
  ScrollDriver? verticalController,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  bool scrollbars = true,
  Scrollbar? scrollbar,
  bool viewportPlacesScrollbars = false,
  Widget Function(BuildContext context, Widget viewport)? viewportDecorator,
  required TwoAxisViewportBuilder viewportBuilder,
})

const TwoAxisScroll.virtual({
  Key? key,
  ScrollDriver? horizontalController,
  ScrollDriver? verticalController,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  bool scrollbars = true,
  Scrollbar? scrollbar,
  required double Function(double viewportWidth) contentWidth,
  Listenable? widthListenable,
  bool reverseHorizontal = false,
  ScrollCacheExtent? scrollCacheExtent,
  Widget Function(BuildContext context, Widget viewport)? viewportDecorator,
  required List<Widget> segments,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `TwoAxisScroll(…)` | 创建由 `viewportBuilder` 提供视口的双轴滚动。 |
| `TwoAxisScroll.virtual(…)` | 创建纵向排列 `segments` 的双轴滚动：区段按内容宽度排版，横向位置只平移画面。 |
| `final bool reverseHorizontal` | 纵向区段的横向零点是否从右边缘开始。编辑器默认仍按物理坐标滚动。 |
| `final ScrollDriver? horizontalController` | 横向滚动位置，缺省由内部持有。 |
| `final ScrollDriver? verticalController` | 纵向滚动位置，缺省由内部持有。 |
| `final ScrollPhysics? physics` | 两个方向共用的滚动物理，默认使用 Components.scrollPhysics。 |
| `final OverscrollBuilder? overscrollBuilder` | 覆盖硬边界组件。横纵轴各自持有形变进度，不共享动画。 |
| `final bool scrollbars` | 是否允许安装滚动条，关闭时不读取组件预设。 |
| `final Scrollbar? scrollbar` | 两个方向共用的滚动条策略，未指定时使用最近的组件预设。 |
| `final bool viewportPlacesScrollbars` | 两条滚动条是否交给视口自己摆放。 视口里只有一部分区域滚动时（例如表格钉住表头与合计行，只有数据区滚动）设为 true， 并在视口内把两个方向的 `TwoAxisScrollbar` 各自排在那块区域上，滚动条的轨道就只覆盖它。 为 false 时滚动条覆盖整个视口。 |
| `final TwoAxisViewportBuilder? viewportBuilder` | 用两个偏移构建视口；视口负责向两个偏移上报视口尺寸与内容范围。 |
| `final Widget Function(BuildContext context, Widget viewport)? viewportDecorator` | 在两个滚动偏移共用的视口外包装固定布局，含义同 Scroll.viewportDecorator。 包装处位于区段横向平移之外，固定装饰不会随正文滚动。 |
| `final List<Widget>? segments` | 纵向滚动的区段。 |
| `final double Function(double viewportWidth)? contentWidth` | 布局期按视口宽度给出内容宽度；结果小于视口时按视口宽度铺满。 |
| `final Listenable? widthListenable` | `contentWidth` 依赖的值变化时通知重新求宽，例如编辑器在行布局后更新最长行宽。 |
| `final ScrollCacheExtent? scrollCacheExtent` | 区段视口的预布局范围，含义同 Scroll.scrollCacheExtent。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## TwoAxisViewportBuilder {#twoaxisviewportbuilder}

用横纵两个滚动偏移构建唯一视口。

`typedef TwoAxisViewportBuilder = Widget Function(BuildContext context, ScrollHostPosition vertical, ScrollHostPosition horizontal)`

## TwoAxisScrollbar {#twoaxisscrollbar}

在固定表头、行尾以外的区域摆放某一轴的滚动条。

继承 `flutter.StatelessWidget` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const TwoAxisScrollbar({Key? key, required Axis axis})` | 创建 `TwoAxisScrollbar`。 |
| `final Axis axis` | 滚动条负责的轴。默认不从手势方向推断。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## WheelHoverRegion {#wheelhoverregion}

自定义双轴视口的根渲染对象可实现此协议，标出随各轴移动的区域。 平滑滚轮只在移动区延迟悬停，固定表头、列等仍正常跟踪鼠标。 未实现此协议的视口默认整个区域都会移动。

| 声明 | 说明 |
| --- | --- |
| `WheelHoverRegion()` | 供子类初始化。 |
| `bool movesWithAxis(Axis axis, Offset position)` | 本地坐标 `position` 所在的内容是否会随 `axis` 滚动。 |
