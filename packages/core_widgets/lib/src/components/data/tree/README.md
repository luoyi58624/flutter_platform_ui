# Tree

无主题依赖的纵向虚拟树，从 `package:core_widgets/base_widgets.dart` 导入。`controller`、`style`、`event` 分别处理状态、外观与交互，`builder` 定制节点内容。

- `TreeController` 持有节点、选择、展开和焦点。只读的 `scrollState` 返回最近挂载的真实视口，未挂载时为 `null`。
- `TreeStyle` 声明尺寸和各结构面的样式，支持 `copyWith`。
- `TreeEvent` 从 `event.dart` 导入，接收用户交互；直接操作控制器只通知监听者，不触发用户事件。

默认提供行高、缩进、内容间距和展开指示，并在悬停、选中和键盘聚焦时显示反馈。显式传入 `style` 时整份替换默认外观；传入 `style: const .new()` 可只保留布局和展开指示。展开控件还可通过 `style.expand` 单独配置。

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

展开指示默认使用内联矢量箭头，无需安装图标字体。展开图标取自 `Components.instance.icons.treeExpand`，随阅读方向镜像。展开时用 150ms 转向下方。箭头边长取 `expand.iconSize`（默认 12），颜色继承展开控件的文字色，可用 `expand.color` 单独指定。

样式更新时，只有缩进、行内边距、展开控件、图标尺寸、文字排版或截断方式变化才清空已测宽度；只改颜色、背景等绘制属性时保留滚出视口的宽度，焦点或主题切换不会让横向范围跳动。更换树的 builder 会清理离屏行的历史宽度并校正滚动范围。

## 数据与交互

节点使用 [TreeItem](item.dart)。`value` 必填，并且必须在整棵树中唯一；`label` 是默认行内容，`leading` 支持 IconData 或 Widget。同组兄弟中只要有前缀，省略前缀的节点就为标准图标留位；叶子总会保留展开控件的空间。`children` 默认为空列表，表示叶子节点。点击回调通过 `TreeEvent.onNodeTap` 接入。

使用新列表替换 `controller.items`，不要直接修改已交付节点的 `children`。替换后按 `value` 保留选择，仍有子节点的分支保留展开状态。重复值和循环引用会导致赋值失败，不影响原有数据。

`selectedKey` / `selectedNode` 管理单选，`expandedKeys` 管理展开；控制器还提供 `expand`、`collapse`、`toggleExpansion`、`expandAll`、`collapseAll`。收起祖先会保留后代的选择与展开状态。`nodeFor`、`parentOf`、`visibleNodes`、`visibleIndexOf` 查询数据，不创建 Widget。

单击整行选择并激活节点；箭头只切换展开；默认双击分支切换展开。Android 默认启用 `expandOnTap`，激活分支时直接切换展开并关闭行双击识别，快速两次点按会分别执行。右键在选中后通过 `onNodeSecondaryTap` 回传全局坐标。整棵树共用一个焦点：上下键选择、左右键在父子间导航或展开收起，Home / End 定位首尾，Enter / 空格激活。RTL 下左右键含义对调。语义暴露选择、展开状态和对应动作。

`Tree.builder(context, node)` 在所在行的样式上下文中执行；返回 null 时使用节点 label。仅改选择时，已挂载行中只有旧行、新行重新构建。自定义内容可保留编辑器焦点和独立读屏动作，禁用节点会阻止焦点和动作。默认按自然宽度测量，不能在内部的横向无界约束中使用 `Expanded`。

## 尺寸与虚拟化

树需要有界宽度。`height` 指定视口高度；省略时与表格一样按内容取高，并受父级最大高度限制。父级高度无界时全部行依次排开，不进行纵向虚拟化。

有限高度下只构建视口和上下各两行缓存，固定行高支持直接跳转远处，不构建中间节点。纵向使用 `VirtualList.builder`，设置 `overflowX: true` 以容纳宽标签。横向滚轮不会改变纵向位置。

横向零点跟随阅读方向，RTL 从右侧起算。方向键、Home、End 移到深层节点时，先把该行滚入视口，再按实际量出的前缀露出标签开头。长文件名只保证可读起点，不强迫滚到末尾。通过 `controller.scrollState?.scrollTo(x: 80)` 单独平移时不主动回正；使用 `controller.scrollState?.offset2D` 读取横纵偏移。

横向宽度由实际挂载行逐步测量，首次显示更宽节点时横向范围可能增长；未显示的内容不会为测宽提前构建。键盘远跳时在目标行测出真实前缀的同一轮布局内定位，不等到下一帧。行使用实际窗口宽度决定省略位置，邻近深层节点把横轴撑宽后，切回根目录仍可看见文件名末尾的省略号。

默认不创建提示层。上层组件可通过 `labelTooltip` 为被截断的字符串标签提供提示外观：用传入的 key 控制弹层，保留 child，关闭提示自身的触发与点击拦截。树在鼠标悬停或键盘定位 500 ms 后才检查该行的实际裁剪结果；整树共用一个计时器。移出、滚动或失焦会回收提示，树持焦时也可按 Escape 收起。自定义行自行处理内容；读屏直接使用节点的完整语义名称，不依赖气泡。

测量缓存按可见顺序每 64 行一页，每个槽位保存自然/截断宽度和要露出的前缀终点，使用两个 double。只分配到访页，跳到十万行尾不分配中间页。长度为 N 的投影，稳定时最多 `ceil(N / 64) × 1024` 字节的数值缓冲区，不含对象头与页索引；并非恒定内存。单次开合只遍历新展开的分支或找出要移除的连续区间，复制可见列表的入口引用，更新后缀下标（仍需 O(N) 的快照空间）。不变的整页直接复用，其余已测行按区间平移；若批量操作或视图跳过中间投影，按旧行的业务键迁移。迁移期间新旧页可同时存在；换数据或测量样式失效时清空。见[范围、重复峰值与缓存界限回归](../../../../../test/src/base_widgets/data/tree/tree_widths_test.dart)。

`row`（或 `tree`）声明 `textOverflow` 为省略、渐隐或裁剪时，标签限制在行的剩余宽度内按该方式截断，树不再随长标签横向滚动，适合窄屏。每行仍保留缩进和展开控件，并按 `TreeStyle.labelReserve` 预留标签宽度（默认 48，超过 48 时最多取窗口的一半，短标签按实际宽度）；深层节点放不下时，才产生刚好露出这一段的横向范围。自定义内容在这种模式下收到有界宽度。

[树视图测试](../../../../../test/src/base_widgets/data/tree/tree_test.dart)和[桌面滚动条测试](../../../../../test/src/base_widgets/data/tree/scrollbar_test.dart)覆盖万节点虚拟化、双轴滚动、滚动条、范围缩小、状态保留、样式注入、RTL、键盘和语义热重载。
