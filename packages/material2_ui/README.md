# material2_ui

`package:material2_ui/material2_ui.dart` 只导出 Material 2 的组件与预设。下层组件与样式请从 [core_widgets](../core_widgets/README.md) 对应入口导入。导入包不产生注册副作用。[完整示例](../../example/lib/main.dart)。

```dart
import 'package:flutter/widgets.dart';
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

- `Material2Root` 通过 `ComponentProvider` 提供根样式，按 `components.style → theme → style` 的顺序合并。组件预设优先采用 `components` 参数，其次沿用外层预设，根部缺省为 `const M2Components()`。
- Button、Card、Input、ContextMenu、PopupMenu、Dropdown 复用下层行为并设置默认值。Scroll、Popup、Menu 和 FloatingToolbar 从 `cores.dart` 导入，Form 从 `base_widgets.dart` 导入。直接使用 Menu 时可指定 `MaterialMenuStyle.resolve()`。
- 覆写 `M2Components.icons` 可替换子树的平台图标。只改变局部变量时，用 `Div(style: Style(vars: ...), child: ...)`，不必重新安装预设。
- `M2Components.selectionStyle` 默认使用 `M2SelectionStyle`。它沿用核心的右键菜单、句柄和放大镜，只在浮动工具栏中追加分享、打开链接和系统文本处理。`MaterialSelectionMenus.items(context, state)` 提供同步命令，`toolbarWith(state, builder: ...)` 保留工具条本地化、系统动作和定位。也可以直接返回自己的 Widget，见[选区协议](../core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)。
- 定制句柄时，覆写选区样式的 `handleBuilder`，也可以直接复用 `buildAndroidHandle` 或 `buildIosHandle`。定制放大镜时，覆写 `magnifierSize` 或 `magnifierBuilder`。`MaterialMenuStyle` 是核心 `PlatformMenuStyle` 的兼容别名。

系统分享、打开外部链接和 Android 文本处理只在本层发起；可用性取决于目标平台与宿主插件。

## 局部关闭可选能力

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:material2_ui/material2_ui.dart';

class ReaderStyle extends M2SelectionStyle {
  const ReaderStyle();

  @override
  SelectionMagnifierBuilder? get magnifierBuilder => null;
}

class ReaderComponents extends M2Components {
  const ReaderComponents();

  @override
  SelectionStyle get selectionStyle => const ReaderStyle();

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

`M2Components` 直接继承 `Components` 的[平台滚动条和刷新器](../core_widgets/lib/src/cores/scroll/README.md#平台预设)。即使没有 `Material2Root`，列表有滚动范围时也会使用平台悬浮条，传入 `onRefresh` 即可启用下拉刷新。

```dart
Scroll(onRefresh: reload, children: rows)
```

Windows、macOS 和 Linux 悬停轨道显示滑块，悬停滑块时颜色加深。按下轨道直接定位，保持按下可继续拖动。Android 和 Fuchsia 只显示滚动进度；iOS 可拖动滑块，点击轨道仍交给正文。Web 跟随浏览器对应的平台。停止滚动且鼠标离开后滑块会淡出。

单个列表可以独立定制，例如常驻显示、点击轨道翻页，或用 `const NoScrollbar()` 关闭：

```dart
Scroll.sliver(
  scrollbar: const DesktopScrollbar(alwaysVisible: true, trackTap: .page),
  slivers: slivers,
)
```

见[滚动条和下拉刷新共用同一列表的示例](../../example/lib/src/pages/refresh.dart)及[核心滚动条配置](../core_widgets/lib/src/cores/scroll/README.md#滚动条)。
