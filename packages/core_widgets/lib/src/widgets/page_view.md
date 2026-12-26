# PageView

`PageView` 与 `PageView.builder` 使用 `PageController` 管理页面位置，复用 `ElViewport` 和滚动接力逻辑，分页吸附由 `PageScrollPhysics` 处理。

从 `package:core_widgets/widgets.dart` 导入 `PageView`，示例中的 `Div`、`Text` 来自 `cores.dart`，`Style` 来自 `style.dart`。给分页区域有界宽高。少量固定页用 `children`，长列表用 `.builder`。宿主创建的 `PageController` 随宿主释放，`onPageChanged` 可驱动页码或标签切换。

```dart
Div(
  style: const Style(height: 160),
  child: PageView(
    onPageChanged: (index) => debugPrint('当前页：$index'),
    children: const [
      Div(style: Style(alignment: .center), child: Text('概览')),
      Div(style: Style(alignment: .center), child: Text('历史')),
    ],
  ),
);
```

拖动、惯性和程序翻页期间，分页宿主不屏蔽页面内容的指针命中。仅在官方分页位置的 `ScrollContext.setIgnorePointer` 入口固定传递 false，页面自身显式声明的 `Style(pointerEvents: .none)` 仍然有效。

同轴 `Scroll` 起手时已经贴边、拖动方向继续向外时，把官方 `Drag` 交给第一个仍有行程的分页祖先。接管之后直到松手都由分页响应，反向拖动也先回拖页面；松手或取消由官方分页物理收尾。该能力也适用于直接使用官方 `PageView` 的场景。

嵌套 `PageView` 同样只在新手势从边缘向外开始时让出。构建时固定接入的官方方向识别器胜出后，按起手方向和当时的边界只判断一次，把后续输入交给本层或祖先的官方 `Drag`，分页物理保持不变。子滚动仍优先参与手势竞争，移动事件中不修改识别器集合。主指针决定起手状态，第二根手指不加入当前分页手势，避免祖先再次 hold 已交接的位置。外部控制器可挂接多个分页，边界判断只读取当前视图自己的位置。

`PageView` 与 `Scroll` 共用拖动选层规则。从起手的一层向外，交给第一个在拖动方向仍有行程的同轴祖先。中间层也贴边时继续向外，整条链都贴边时由最外层按自身物理处理。显式禁止用户滚动的祖先不参与。 [drag_relay.dart](../cores/scroll/internal/drag_relay.dart)

分页的拖动经过上方 `NestedScroll` 的协作方：每段位移按「协作方 pre → 分页 → 协作方 post」分配，松手速度先过协作方，因此可与折叠头、滑动关闭的面板衔接。内层接力过来的拖动同样经过分页上方的协作方。官方分页位置不可重写，位移在交给官方 `Drag` 之前分配，释放后的吸附惯性不过协作链。

起手时内层还有行程，即使同一次拖动撞到边界，余量和后续输入也不交给分页；反拖仍滚内层，释放惯性也留在内层。必须松手后重新向边界外起手，才可以选择分页。普通嵌套和分页嵌套遵守同一规则。

## 相关测试

[分页与滚动接力](../../../test/src/widgets/page_view_test.dart) · [辅助功能](../../../test/src/widgets/page_view_semantics_test.dart)
