# material2_ui

应用使用单一入口 `package:material2_ui/material2_ui.dart`。导入包不产生注册副作用。[完整示例](../../example/lib/main.dart)。

```dart
import 'package:material2_ui/material2_ui.dart';

void main() {
  runApp(WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => Material2Root(
      child: Center(child: Button(onTap: (_) {}, child: '保存')),
    ),
  ));
}
```

- `Material2Root` 用 Div 提供基础色和局部变量，支持 `theme` 与 `style`。组件预设优先采用 `components` 参数，其次沿用外层预设，根部缺省为 `const M2Components()`。
- Button、Card、Input、ContextMenu、PopupMenu、Dropdown 复用下层行为并设置默认值。Scroll 和 Popup 从 Core 转导，Form、Menu 等从 Base 转导。直接使用 Menu 时可指定 `MaterialMenuStyle.resolve()`。
- 不想改变应用样式时，直接使用 `ComponentProvider(components: const M2Components(), child: app)`。不需要在启动或测试前后注册、重置全局回调。
- `MaterialSelectionMenus.items(context, state)` 提供标准命令，`toolbarWith(state, builder: ...)` 保留工具条本地化、系统动作和定位。也可以直接返回自己的 Widget，见[选区协议](../core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)。
- `MaterialSelectionHandleStyle.android/ios` 与 `MaterialMagnifierStyle.android/ios` 提供平台外观。`Scroll` 的显式刷新器优先于平台默认值。

系统分享、打开外部链接和 Android 文本处理只在本层发起；可用性取决于目标平台与宿主插件。

## 局部关闭可选能力

```dart
class ReaderComponents extends M2Components {
  const ReaderComponents();

  @override
  MagnifierStyle? get magnifierStyle => null;

  @override
  ScrollbarBuilder? get scrollbarBuilder => null;
}

Widget reader(Widget child) => ComponentProvider(
  components: const ReaderComponents(),
  child: child,
);
```

这样只关闭该子树的放大镜和默认滚动条，其他实现不变。原有的 `M2Scrollbar` 是核心 `ThemedScrollbar` 的别名。

## 滚动条与下拉刷新

`Material2Root` 默认提供 `M2Components`，它继承核心的 [`ScrollComponents`](../core_widgets/lib/src/cores/scroll/README.md#平台预设)。列表有滚动范围时自动使用平台悬浮条；再传入 `onRefresh` 即可启用下拉刷新，不需要手动指定 `scrollbar` 或 `refresher`。

```dart
Scroll(onRefresh: reload, children: rows)
```

Windows、macOS 和 Linux 可悬停加宽、拖动滑块、点击轨道翻页；Android 和 Fuchsia 只显示滚动进度；iOS 可拖动滑块，点击轨道仍交给正文。Web 跟随浏览器对应的平台。默认接入不代表常驻显示，停止滚动且鼠标离开后滑块会淡出。

单个列表可以独立定制，例如常驻显示、点击轨道定位，或用 `const NoScrollbar()` 关闭：

```dart
Scroll.sliver(
  scrollbar: const ThemedScrollbar(alwaysVisible: true, trackTap: .jump),
  slivers: slivers,
)
```

见[滚动条和下拉刷新共用同一列表的示例](../../example/lib/src/pages/refresh.dart)及[核心滚动条配置](../core_widgets/lib/src/cores/scroll/README.md#滚动条)。
