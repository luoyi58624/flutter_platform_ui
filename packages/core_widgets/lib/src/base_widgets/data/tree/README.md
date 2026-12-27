# Tree

无主题依赖的双轴虚拟树，从 `package:core_widgets/base_widgets.dart` 导入。`controller`、`style`、`event` 分别处理状态、外观与交互，`builder` 定制节点内容。

- `TreeController` 持有节点、选择、展开、滚动位置、焦点。
- `TreeStyle` 声明尺寸和各结构面的样式，支持 `copyWith`。
- `TreeEvent` 从 `event.dart` 导入，接收用户交互；直接操作控制器只通知监听者，不触发用户事件。

默认只提供行高、缩进、内容间距和展开指示，不预设背景、边框、悬停、选中或焦点装饰。文字与展开指示继承所在视图的文字颜色；展开控件还可通过 `style.expand` 单独配置。

## 用法

```dart
import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/event.dart' show TreeEvent;
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show debugPrint;

final controller = TreeController(
  items: const [
    TreeItem(
      value: 'src',
      label: 'src',
      children: [TreeItem(value: 'src/main.dart', label: 'main.dart')],
    ),
  ],
  expandedKeys: ['src'],
);

Tree(
  controller: controller,
  style: const TreeStyle(height: 320),
  event: TreeEvent(onSelected: (node) => debugPrint('${node.value}')),
);
```

控制器在 State 中长期持有，卸载树后释放；外部 `focusNode` 由调用方释放。

需要外观时直接传入样式，例如 `TreeStyle(row: Style(onSelected: Style(bgColor: Color(0xffeeeeee))))`。焦点装饰放在 `tree.onFocusVisible`，展开指示样式放在 `expand`，行内边距通过 `rowPadding` 调整。

展开指示是指向阅读方向的折线箭头，展开时用 150ms 转向下方。箭头边长取 `expand.iconSize`（默认 12），颜色继承展开控件的文字色，可用 `expand.color` 单独指定。

样式更新时，只有缩进、行内边距、展开控件、图标尺寸、文字排版或截断方式变化才清空已测宽度；只改颜色、背景等绘制属性时保留滚出视口的宽度，焦点或主题切换不会让横向范围跳动。更换树的 builder 会清理离屏行的历史宽度并校正滚动范围。

## 数据与交互

节点使用 [TreeItem](item.dart)。`value` 必填，并且必须在整棵树中唯一；`label` 是默认行内容，`leading` 支持 IconData 或 Widget。`children` 默认为空列表，表示叶子节点。点击回调通过 `TreeEvent.onNodeTap` 接入。

使用新列表替换 `controller.items`，不要直接修改已交付节点的 `children`。替换后按 `value` 保留选择，仍有子节点的分支保留展开状态。重复值和循环引用会导致赋值失败，不影响原有数据。

`selectedKey` / `selectedNode` 管理单选，`expandedKeys` 管理展开；控制器还提供 `expand`、`collapse`、`toggleExpansion`、`expandAll`、`collapseAll`。收起祖先会保留后代的选择与展开状态。`nodeFor`、`parentOf`、`visibleNodes`、`visibleIndexOf` 查询数据，不创建 Widget。

单击整行选择并激活节点；箭头只切换展开；默认双击分支切换展开。移动封装启用 `expandOnTap`，激活分支时直接切换展开并关闭行双击识别，快速两次点按会分别执行。右键在选中后通过 `onNodeSecondaryTap` 回传全局坐标。整棵树共用一个焦点：上下键选择、左右键在父子间导航或展开收起，Home / End 定位首尾，Enter / 空格激活。RTL 下左右键含义对调。语义暴露选择、展开状态和对应动作。

`Tree.builder(context, node)` 在所在行的样式上下文中执行；返回 null 时使用节点 label。内容按自然宽度测量，不能在内部的横向无界约束中使用 `Expanded`。

## 尺寸与虚拟化

树需要有界宽度。`height` 指定视口高度；省略时与表格一样按内容取高，并受父级最大高度限制。父级高度无界时全部行依次排开，不进行纵向虚拟化。

有限高度下只构建视口和上下各两行缓存，固定行高支持直接跳转远处，不构建中间节点。纵向使用 `SliverFixedExtentList`，双轴滚动复用表格的 `TwoAxisScroll`。

横向宽度由实际挂载行逐步测量，首次显示更宽节点时横向范围可能增长；未显示的内容不会为测宽提前构建。收起、移除或替换数据时清理失效宽度，并在布局后校正两个方向的滚动位置。

`row`（或 `tree`）声明 `textOverflow` 为省略、渐隐或裁剪时，标签限制在行的剩余宽度内按该方式截断，树不再随长标签横向滚动，适合窄屏。每行仍保留缩进和展开控件，并至少保留 48 的标签宽度；深层节点放不下时，才产生刚好露出这一段的横向范围。自定义内容在这种模式下收到有界宽度。

[树视图测试](../../../../../test/src/base_widgets/data/tree/tree_test.dart)和[桌面滚动条测试](../../../../../test/src/base_widgets/data/tree/scrollbar_test.dart)覆盖万节点虚拟化、双轴滚动、滚动条、范围缩小、状态保留、样式注入、RTL、键盘和语义热重载。
