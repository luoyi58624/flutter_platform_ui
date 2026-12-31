# core_widgets

按需导入以下入口，无需安装主题或上层包：

- `package:core_widgets/extensions.dart`：只导出平台、轴向、明暗、颜色、坐标、尺寸和样式扩展，不转导 Flutter 类型或组件。
- `package:core_widgets/cores.dart`：视图内核和交互组件，包括 `Div`、`Text`、`TouchAction`、`Scroll`、`Popup` 和 `Menu`。
- `package:core_widgets/widgets.dart`：`ModelValue`、`ModelValueMixin`、`ModelValueType` 和 `PageView`。
- `package:core_widgets/foundation.dart`：焦点、快捷键、触觉反馈和视口边界。
- `package:core_widgets/flutter_widgets.dart`：过滤同名类型后的 Flutter 基础组件与绘制类型。
- [`package:core_widgets/base_widgets.dart`](lib/src/base_widgets/README.md)：无品牌的 Button、Card、Form、ContextMenu、Table 等基础组件。
- [`package:core_widgets/event.dart`](lib/event.dart)：`Event`、`TableEvent` 和 `TreeEvent` 等交互配置。[事件引擎与回调详情](lib/src/cores/div/event/README.md) 与 `Div` 从 `cores.dart` 导入。
- [`package:core_widgets/style.dart`](lib/style.dart)：集中导出视图、选区、菜单、光标和基础组件的样式，不转导组件。与 Flutter 同名类型一起使用时，可用 `as style` 前缀。

## 模块

- **[样式计算入口](lib/src/cores/div/style/index.dart)**：先看 [StyleEngin.evaluate](lib/src/cores/div/style/engin/engin.dart) 怎样把 `Style` 算成 `ResolvedStyle`，再看 [Div 如何提交这一帧](lib/src/cores/div/style/README.md)。引擎从 `cores.dart` 导入。
- [样式声明](lib/src/styles/)：[Style 与 ResolvedStyle](lib/src/styles/style/index.dart)、[选区和句柄](lib/src/styles/selection/)、菜单、光标和[基础组件样式](lib/src/styles/base/)统一从 `style.dart` 导入。
- [Div](lib/src/cores/div/README.md)：布局、样式级联、绘制、事件、焦点和语义；包含文本、图标和图片能力。
  - [getVar 订阅基准与优化报告](../benchmarks/test/src/cores/div/get_var/INDEX.md)：重建范围、变量表规模、GC 后堆增量与 Flutter 官方注入对照。
- [焦点](lib/src/foundation/focus/focus.dart)：`FocusUtil` 负责带来源的聚焦、失焦、恢复检查和按需滚动。`FocusVisibility` 让原生 Focus 控件使用与 Div 相同的键盘焦点指示。
- [快捷键](lib/src/foundation/shortcut/shortcut.dart)：`Shortcut` 提供跨平台命令键、精确匹配及按键文案，不注册全局监听。菜单、编辑器和选区各自决定命令作用域。
- [Stack](lib/src/cores/stack/stack.dart) 与 [Positioned](lib/src/cores/stack/positioned.dart)：内核层叠布局，支持百分比定位和 `zIndex`。`Positioned.relative` 保留自然占位，`Positioned.fill` 贴住四边。默认 `Clip.hardEdge`，`Clip.none` 允许越界绘制，但不会扩大命中范围。需要跨面板拖动的热区可放在共同父级中，见 [IDE 面板](../../example/lib/src/examples/ide/split.dart)。
- [Scroll](lib/src/cores/scroll/README.md)：列表、双轴滚动、嵌套滚动、平台滚动条、下拉刷新器和控制器。
- [Progress](lib/src/cores/progress/README.md)：条形与环形进度、缓冲层和加载动画。默认刷新器使用 `Progress.circle`。
- [Popup](lib/src/cores/popup/README.md)：跟随元素或指针坐标的无外观浮层，负责定位、触发、嵌套关闭和过渡。
- [Menu](lib/src/cores/menu/index.dart)：桌面级联和触屏滑选菜单。
- [Selection](lib/src/cores/selection/README.md)：选区交互、命令、右键菜单、浮动工具栏、句柄和放大镜。[Editable](lib/src/cores/editable/README.md) 复用同一套协议。
- [ModelValue](lib/src/widgets/model_value.dart) 和 `ModelValueMixin` 用于组件双向绑定。
- [Icon](lib/src/cores/icon/icon.dart) 支持字体图标、Iconify 和内联 SVG。[PlatformIcons](lib/src/cores/icon/icons.dart) 提供桌面和移动图标集，均可从 `cores.dart` 导入。
- [PageView](lib/src/widgets/page_view.md) 负责分页与滚动接力，`Text` 复用 Div 文本引擎，`TouchAction` 处理触屏按压和滑选。

```dart
import 'package:core_widgets/cores.dart';

const document = DocsSelection(child: Div(child: '选中这里'));
```

未安装 [ComponentProvider](lib/src/cores/component/components.dart) 时，`ComponentProvider.of(context)` 返回 [`const Components()`](lib/src/cores/component/components.dart)。它默认提供[平台滚动条和刷新器](lib/src/cores/scroll/README.md#平台预设)，列表传入 `onRefresh` 即可下拉刷新。文档和编辑器按输入方式显示右键菜单或触摸反馈。桌面触屏也支持句柄、放大镜和浮动工具栏，关闭这些反馈不影响选中和复制。

使用品牌组件时，在应用入口通过 `ComponentProvider` 安装一次对应的预设，让页面和浮层共用它。只有同屏展示不同完整风格等特殊场景才需要再次安装。`components` 不合并祖先配置；`ComponentProvider.style` 仅覆盖当前预设的 `Components.style`。只更改局部变量时用 `Div.style.vars`。通过 `ComponentProvider.of(context).icons` 读取图标集，默认跟随平台，也可以覆写 `Components.icons`。

继承 `Components` 并覆写 `selectionStyle` 返回自定义的 [SelectionStyle](lib/src/styles/selection/index.dart)。同样可以覆写 `scrollbarBuilder` 和 `refresherBuilder` 定制滚动条和刷新指示器。通过 `ComponentProvider` 注入子树后，最近的预设整份生效，实例配置优先。返回 `const NoScrollbar()` 可关闭滚动条，不传 `onRefresh` 则不读取刷新预设。多个列表可共用同一份 `Refresher` 配置，分别通过各自的 `ScrollState.showRefresh()` 和 `closeRefresh()` 触发刷新或提前收起指示器。

[test/testing.dart](test/testing.dart) 仅供工作区回归使用，不从组件入口转导。

## 快捷键

用同一个快捷键生成提示并绑定操作，无需导入菜单组件：

```dart
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';

const saveAs = Shortcut(.keyS, primary: true, shift: true);

Widget bindSaveAs(Widget editor, VoidCallback saveDocumentAs) => CallbackShortcuts(
  bindings: {saveAs: saveDocumentAs},
  child: editor,
);
```

`saveAs.label` 在 Windows 显示 `Ctrl+Shift+S`，在 macOS 显示 `⇧⌘S`。
已有按键回调可直接使用 `saveAs.matches(event)`；在 Div 的 `onKeyDown` 中传入 `event.originalEvent`。
仅匹配完整修饰键和首次真实按下。应用级绑定可在导航器外包裹 `CallbackShortcuts`，由内层持焦控件先处理。
