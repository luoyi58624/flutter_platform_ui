<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 滚动接力与分页

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/widgets.dart';
```

需要整页吸附看[分页](./more#pages)；父子区域要分配同一段位移看[滚动接力](./more#nested)。

## NestedScroll {#nestedscroll}

让 `parent` 参与子树内 Scroll 的拖动与惯性分配，用于折叠头、联动页头等效果。 每段位移先交给 `NestedScrollParent.onNestedPreScroll`，正文走不完的余量再交给 onNestedPostScroll，松手速度交给 onNestedPreFling。多层嵌套时 pre 由外到内、post 由内到外。 只有真正持有本次拖动的 Scroll 会驱动它上方的协作方；内层贴边把手势交给外层后， 包在内外层之间的协作方不参与。

继承 `flutter.StatefulWidget` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const NestedScroll({Key? key, required NestedScrollParent parent, required Widget child})` | 为 `child` 子树注册一个协作方。 |
| `final NestedScrollParent parent` | 接收位移与速度的协作方，可在重建时更换。 |
| `final Widget child` | 包含 Scroll 的子树。 |
| `State<NestedScroll> createState()` | 创建并维护嵌套协作节点。 |

## NestedScrollParent {#nestedscrollparent}

嵌套滚动协议 —— 安卓 `NestedScrollingParent3` 语义的 El 化。 起拖时先选定接收拖动的滚动视图，再由该视图逐笔分配位移： - **pre 段**（外→内）：正文滚动前，协作方可先消费位移，例如收起折叠头。 - **post 段**（内→外）：正文到达边界后，协作方可消费余量，例如展开折叠头。 两段均返回消费量，反号视为未消费，超出可用位移时按全量消费处理。 `onNestedPreFling` 则返回剩余速度。

| 声明 | 说明 |
| --- | --- |
| `const NestedScrollParent()` | 创建底层嵌套滚动协商参与者。 |
| `Axis? get nestedScrollAxis` | 兴趣轴；null 表示两轴都参与，节点声明可覆盖此值。 |
| `void onNestedScrollStart(Axis axis, ScrollDeltaSource source)` | 接收本次拖动的滚动视图开始触摸滚动会话。 |
| `void onNestedScrollStartFrom(ScrollHostPosition driver, ScrollDeltaSource source)` | 会话开始时给出驱动本次拖动的滚动位置，默认转给 `onNestedScrollStart`。 协作链的位移按滚动方向计，反向列表与屏幕方向相反。沿固定屏幕方向移动的参与者 （滑动关闭的面板）覆写本方法，用 `driver` 的 axisDirection 换算，并读取起手时的贴边状态。 `driver` 是活的滚动位置，会话期间可继续读取。 |
| `double onNestedPreScroll(double delta, ScrollDeltaSource source)` | pre 段:内层消费**之前**先抽税。返回消费量(0 = 不吃)。 delta 空间: touchDrag / fling 在用户空间(正 = 下拉/展开方向),pointerScroll 在 pixels 空间(正 = 内容前进)。 |
| `bool canConsumeNestedPreScroll(double delta, ScrollDeltaSource source)` | 不修改状态，判断当前方向是否能够在 pre 阶段消费滚轮。 用于正文已到边界时的接收者选择；默认不拦截滚轮，刷新器等不受影响。 |
| `double onNestedPostScroll(double unconsumed, ScrollDeltaSource source)` | post 段:内层滚到边界后,没消费掉的剩余量上交。返回消费量; 本级没吃完的部分继续交给更外层,全链吃不完才回落为内层 overscroll。 |
| `double onNestedPreFling(double velocity)` | fling 起飞速度交接(dragEnd)。返回剩余速度;**零速也回调**—— 慢拖松手同样是手势收尾信号(snap 动画启动等依赖它)。 |
| `void onNestedScrollCancel()` | 手势被取消时提前结清已拉出的状态，不能将取消误判为正常松手。 |
| `void onNestedScrollEnd()` | 触摸滚动会话结束(dragEnd / dragCancel)。 |

## ScrollDeltaSource {#scrolldeltasource}

滚动 delta 输入的来源：touchDrag 触摸拖拽、pointerScroll 滚轮 / 触控板信号、 fling 手势结束后的惯性帧。

| 声明 | 说明 |
| --- | --- |
| `static const ScrollDeltaSource touchDrag` | 触摸拖拽（含 stylus / touch），每个 dragUpdate 事件一次进链。 |
| `static const ScrollDeltaSource pointerScroll` | 滚轮 / 触控板：按偏移增大的方向计，在平滑动画开始前分配位移。 |
| `static const ScrollDeltaSource fling` | 手势结束的惯性 ballistic，每帧到达 position 前先过链。 |
| `static const List<ScrollDeltaSource> values` | 按声明顺序列出全部枚举值。 |

## PageView {#pageview}

分页视口。每页是一个定长虚拟条目，和普通列表共用按下、拖动、接力、取消及吸附。

继承 `flutter.StatefulWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 PageView 的完整长签名与默认参数
```dart
const PageView({
  Key? key,
  Axis scrollDirection = .horizontal,
  bool reverse = false,
  PageDriver? controller,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  bool pageSnapping = true,
  ValueChanged<int>? onPageChanged,
  List<Widget> children = const [],
  DragStartBehavior dragStartBehavior = .start,
  bool allowImplicitScrolling = false,
  String? restorationId,
  Clip clipBehavior = .hardEdge,
  ScrollBehavior? scrollBehavior,
  bool padEnds = true,
  HitTestBehavior hitTestBehavior = .opaque,
})

const PageView.builder({
  Key? key,
  Axis scrollDirection = .horizontal,
  bool reverse = false,
  PageDriver? controller,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  bool pageSnapping = true,
  ValueChanged<int>? onPageChanged,
  required IndexedWidgetBuilder itemBuilder,
  ChildIndexGetter? findChildIndexCallback,
  required int itemCount,
  DragStartBehavior dragStartBehavior = .start,
  bool allowImplicitScrolling = false,
  String? restorationId,
  Clip clipBehavior = .hardEdge,
  ScrollBehavior? scrollBehavior,
  bool padEnds = true,
  HitTestBehavior hitTestBehavior = .opaque,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `PageView(…)` | 使用现有组件作为页面。页面较多时建议使用 `PageView.builder`。 |
| `PageView.builder(…)` | 通过索引按需创建页面。 |
| `final List<Widget> children` | 按顺序展示的页面；builder 构造时为空。 |
| `final IndexedWidgetBuilder? itemBuilder` | 按需构建索引对应的页面，索引从零开始。 |
| `final ChildIndexGetter? findChildIndexCallback` | 页面重排后通过 Key 返回新索引；删除的页面返回 null。 |
| `final int? itemCount` | builder 的页面总数。直接传入 children 时由其长度决定。 |
| `final Axis scrollDirection` | 翻页主轴，默认水平。 |
| `final bool reverse` | 反转当前阅读方向下的翻页顺序。 |
| `final bool pageSnapping` | 松手后吸附到整页；关闭则可停在两页之间。 |
| `final bool allowImplicitScrolling` | 允许后代请求将自己移入视口，并在首尾各预留一屏缓存。 |
| `final bool padEnds` | 单页窄于视口时，给首尾留出使页面可居中的空白。 |
| `final PageDriver? controller` | 用于定位页码和读取进度。未传入时由视口自行维护。 |
| `final ScrollPhysics? physics` | 拖动和回弹算法，默认取 Components.scrollPhysics。整页吸附由 pageSnapping 单独控制。 |
| `final OverscrollBuilder? overscrollBuilder` | 首尾两页的硬边界效果，默认由 Components.overscrollBuilder 提供。 |
| `final ValueChanged<int>? onPageChanged` | 最接近当前位置的页码变化时调用，参数从零开始。 |
| `final DragStartBehavior dragStartBehavior` | 从按下处还是从识别成功处计算初始位移，默认后者。 |
| `final String? restorationId` | 在当前恢复作用域内标识这组页面。为空时不登记恢复数据。 |
| `final Clip clipBehavior` | 超出视口部分的裁剪方式。 |
| `final ScrollBehavior? scrollBehavior` | 提供允许拖动的设备、切换滚轮方向的修饰键和目标平台。 |
| `final HitTestBehavior hitTestBehavior` | 空白区域的命中行为。默认不透明。 |
| `ScrollCacheExtent get scrollCacheExtent` | 允许隐式滚动时，前后各缓存一屏；否则只构建可见页。 |
| `static bool isCurrent(RenderObject target)` | 判断目标是否处在当前页，防止后台表单的定位请求把视口切回旧页。 |
| `State<PageView> createState()` | 维护翻页吸附和页码通知，跟随页面卸载释放监听。 |

## PageDriver {#pagedriver}

分页控制器。页码从 0 开始，拖动过程中 `page` 包含页内进度。

继承 `ScrollDriver` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 PageDriver 的完整长签名与默认参数
```dart
PageDriver({
  int initialPage = 0,
  double viewportFraction = 1,
  bool keepPage = true,
  ValueChanged<ScrollHostPosition>? onAttach,
  ValueChanged<ScrollHostPosition>? onDetach,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `PageDriver(…)` | 默认从第 0 页开始。keepPage 为 true 时，通过 PageStorageKey 记住页码。 |
| `final int initialPage` | 首次挂载显示的页码。 |
| `final double viewportFraction` | 每一页沿主轴占视口的比例。 |
| `double? get page` | 当前位置折算成从零开始的页码，包括滑动中的小数部分。未挂载或主轴长度为零时返回 null。 |
| `void jumpToPage(int page)` | 立即定位到指定页。 |
| `Future<void> animateToPage(int page, {required Duration duration, Curve curve = Curves.easeOut})` | 动画定位到指定页；用户按下或发出新命令时可中断。 |
| `Future<void> nextPage({required Duration duration, Curve curve = Curves.easeOut})` | 从最接近的整页向后翻一页。时长由 duration 指定，默认先快后慢。 |
| `Future<void> previousPage({required Duration duration, Curve curve = Curves.easeOut})` | 从最接近的整页向前翻一页，到达首页后不会继续向前。 |
