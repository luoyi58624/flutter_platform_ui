# PageView 分页

少量页面用 `PageView(children: …)`。页数多时，`PageView.builder` 按需创建屏幕内的页面。它和 `Scroll(children: […])` 使用同一个视口，翻页时增加了一步：松手后把位置吸附到最近的一页。

```dart
import 'package:core_widgets/cores.dart' show Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';

const pages = SizedBox(
  height: 160,
  child: PageView(
    children: [
      Center(child: Text('概览')),
      Center(child: Text('历史')),
    ],
  ),
);
```

## 跳到指定页

在 `State` 中持有 `PageDriver`，把它传给 `PageView.controller`，并在 `dispose` 中释放。页码从 0 开始，`page` 在拖动中可以是小数。没有挂载或还没量出页面宽度时，`page` 为 `null`。不传控制器时，分页直接使用本层 `ScrollState`，不创建额外控制器。

```dart
final pages = PageDriver(initialPage: 1, viewportFraction: .8);

// 立即到第 3 页
pages.jumpToPage(2);

// 动画到下一页
await pages.nextPage(duration: const .new(milliseconds: 240));
```

- `viewportFraction: .8` 让一页占视口的 80%。`padEnds` 默认为 `true`，首尾两页都能居中。
- `onPageChanged` 只在最接近的整页发生变化时回调。监听 `PageDriver` 能读取连续页码和 `isScrolling`，后者在吸附结束时才恢复为 `false`。
- `PageDriver` 只提供分页命令，不提供像素控制或位置对象。多个视口可以共享同一控制器，`page` 读取最后挂载的视口，跳页时分别按各自的实际页宽换算。表单判断当前页时只看所属视口。
- 在路由里用 `PageStorageKey` 区分多个分页区域。默认记住页码，窗口宽度改变后仍显示同一页。需要每次从 `initialPage` 开始时，传 `keepPage: false`。
- `pageSnapping: false` 允许停在两页之间。`allowImplicitScrolling: true` 允许子组件请求滚入视口，并在前后各缓存一屏。

## 页面里还有列表怎么办？

横向翻页、纵向看列表，起手方向决定这次拖动交给谁。两者同轴时，只有列表**起手已在边界且继续向外拖**，才会交给能移动的外层分页。拖到一半撞边不会突然翻页；松手后在边界重新向外拖，才会翻页。

分页与列表都用本库的 `EventEngin`。不会把拖动交给 Flutter 的 `PageView` 或 `Scrollable`。

[分页接力测试](../../../test/src/widgets/page_view_test.dart) · [控制器与页码恢复](../../../test/src/widgets/page_view_pointer_test.dart) · [辅助功能](../../../test/src/widgets/page_view_semantics_test.dart)
