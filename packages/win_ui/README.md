# win_ui

以同一套公开控件切换 Windows 10 平面风格和 Windows 7 Aero 风格。**这是外观预设，不是系统检测，也不意味着 Flutter 支持在 Windows 7 上运行。**

源码按组件分目录。例如 [按钮](lib/src/components/basic/button/index.dart)的参数、交互和高对比度处理共用，Aero 外观在 [win7.dart](lib/src/components/basic/button/win7.dart)，桌面与 Fluent 外观在 [win10.dart](lib/src/components/basic/button/win10.dart)。只差圆角或像素对齐的控件共用 [skin](lib/src/components/skin/index.dart)，相同的实现不复制。应用只导入 `package:win_ui/win_ui.dart`。

想直接上手：运行[桌面示例](example/README.md)，双击 **Windows 控件**，按 Ctrl+F 搜索中文标题或 `Win*` 类型名。目录中的示例各自开窗，能并排对照经典、设置和 Aero 样式。

在 `main()` 中设置一次 `Components.instance`。用 `App` 包住应用，页面、菜单和弹窗就能读取同一套预设。

```dart
import 'package:core_widgets/flutter_widgets.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  Components.instance = const WinComponents();
  runApp(App(
    child: WidgetsApp(
      color: const .new(0xff0078d4),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: const Center(child: Button(type: .primary, child: '保存')),
    ),
  ));
}
```

通过 `Components.instance as WinComponents` 读取应用预设。明暗模式由 `ThemeModeProvider` 提供。需要 Aero 外观时，在入口使用 `const WinComponents(win7: true)`。
单个控件用 `style`，局部强调色用 `Div.style.vars`。[同屏对照两套 Windows 外观](example/lib/src/controls/editing.dart) 只改变局部样式，不重装应用。
单个控件用 `style`，局部强调色用 `Div.style.vars`。只有像[同屏对照两套 Windows 风格](example/lib/src/controls/editing.dart)这样需要独立预设的场景才重新挂载；新的 `components` 不会和祖先合并。

| 入口 | 用途 |
| --- | --- |
| `MenuBar` | 窗口菜单栏。Alt 或 F10 进入，Alt+F 定位“文件(F)”，方向键在层级间移动，Esc 逐级返回。一个窗口一般只保留一条主菜单栏，非活动窗口可在 `Tokens.menuBarItem` 中使用 `WinMenuBarThemeData(globalShortcuts: false)`。 |
| `Menu` | 内嵌命令面板。支持选中、禁用、分组、分隔线、图标列、快捷键与多级子菜单。 |
| `PopupMenu` | 从按钮旁展开。用 `menus` 声明静态菜单，或用 `getMenus` 在打开时读取最新选择，空列表不弹出。 |
| `ContextMenu` | 右键、长按、后代持焦时的菜单键或 Shift+F10。靠近视口边缘时翻转。 |
| 按钮与选择 | `Button`、`IconButton`、`WinSplitButton`、`WinToggleSplitButton`、`WinRepeatButton`、`Checkbox`、`WinRadioButtons`、`Switch`、`WinSelectorBar`。 |
| 输入与编辑 | `Input`（密码模式可用 `WinInputThemeData(allowReveal: true)` 允许按住查看）、`WinIpAddressBox`、`WinHotKeyBox`、`WinSimpleComboBox`、`WinTextEditor`、`WinRichEditBox`。 |
| `Select` | 在 `WinFluent` 中，非编辑单选框展开时，当前选项原位覆盖触发框。经典窗口、搜索和多选默认沿边展开。显式 `placement` 优先；`.center` 居中的是整个面板，不是选中行。 |
| 列表与导航 | `WinListBox`、`WinGridView` 和 `WinDragListBox` 支持按需读取；`WinNavigationView`、`WinFlipView`、`WinPagerControl` 管理导航和翻页。 |
| 数值、日期和颜色 | `Slider`、`Slider.range`、`WinRatingControl`、`WinProgressBar`、`WinRangeCalendar`、`DatePicker`、`TimePicker`、`WinColorSpectrum`。 |
| 命令 | `WinCommandButton` 提供平面工具栏按钮。无回调即禁用；纯图标可提供 `tooltip` 和读屏标签。`Tooltip` 可单独用于其他目标。 |
| 工作区 | `WinWindowHost`、`WinWindowManager` 管理应用内窗口。`WinWindowThumbnail` 从现有图层生成预览，避免二次构建客户区。 |
| 桌面外壳 | `WinTaskbar`、`WinTaskButton`、`WinFlyoutSurface`、`WinQuickAction` 与 `WinTileGrid`。 |
| 文件与数据 | `Tree`、`Table`、`WinDetailsHeader`、`WinBreadcrumb`、`WinSplitView`、`WinSelectionItem`、`WinHistoryChart`。 |
| 窗口命令 | `WinDialog` 和 `WinPropertySheet` 提供确认、输入和多页属性窗口；`Tabs` 与 `WinDocumentTabs` 区分属性页和文档页。 |
| 常用对话框 | `WinMessageBox`、`WinTaskDialog`、`WinWizard`、`WinFindReplaceDialog`、`WinFontDialog`、`WinFileDialog`、`WinPageSetupDialog`、`WinPrintDialog`。 |

完整用法见[桌面示例](example/README.md)。Windows 示例默认启用本机文件和进程操作，纯演示请加 `--demo`。本机通道和模拟桌面都不是组件库的公开 API。

### 自定义 Win10 直角边线

内置经典控件已设置像素对齐。自己用 `Div` 拼接表头、工具栏或列表时，把配置写在**实际画线的盒子**上：

```dart
import 'package:core_widgets/cores.dart' show Div;
import 'package:win_ui/win_ui.dart';

const frame = Div(
  style: .new(
    options: WinComponents.nativeLines,
    height: 26,
    border: .all(borderColor: .new(0xffa0a0a0)),
  ),
);
```

`nativeLines` 只对齐直角装饰，线宽 1 表示一个物理像素；不要再手动除以设备像素比。需要内容和命中区域一起跟随外框时，使用 `options: WinComponents.nativeEdges`。边框不参与布局，填满框内的悬停按钮不必自行减去两倍线宽。圆角和斜线保留抗锯齿。

地址栏切换编辑时，两态不能混用这两种吸附方式。只读外框用 `WinComponents.nativeEdges`，与经典 `Input` 一致；输入框使用 `WinBreadcrumb.editorStyle(height: height, fontSize: 13)`，与路径标签共用行高和文字留白。两态使用相同高度、字号和 16 逻辑像素的前缀。

### 在工作区内开窗

在 State 中保留一个 `WinWindowManager`，把 `WinWindowHost(manager: manager)` 放进有界容器；在 State.dispose 中释放管理器。随时可从按钮或命令回调里开窗：

```dart
WinWindow openNotes(WinWindowManager manager) => manager.open(
  id: 'notes',
  title: '记事本',
  size: const .new(720, 480),
  child: const Input.textarea(placeholder: '键入笔记'),
);
```

重复打开同一 id 会唤回窗口。要创建多个实例，给每个实例不同的 id。窗口内容通过 `WinWindow.of(context)` 更新标题或切换状态。任务栏监听 `manager.windows`，无需维护第二份顺序表。最小化只隐藏窗口，不重建表单；关闭会卸载客户区。宿主不创建操作系统窗口，也不会接管原生进程。

桌面有任务栏时，让 `WinWindowHost` 占满桌面，用 `workArea` 指定去掉任务栏后的工作区，把任务栏放进 `foreground`。拖动标题栏时只有抓点受工作区限制，窗体可以移出屏幕或暂时盖住任务栏。触边后贴靠框在窗口后方展开，松手才提交位置或贴靠，按 Esc 则恢复拖动前的状态。`snap: false` 只关闭贴靠，不限制越界移动。

```dart
Widget fileRow(String name, VoidCallback remove) => ContextMenu(
  menus: [
    .new(title: '删除', onPressed: remove),
    const .divider(),
    const .new(title: '共享', disabled: true),
  ],
  child: ListTile(title: name, onTap: (_) {}),
);
```

菜单的 `Shortcut` 在菜单持焦时生效，不会在整个窗口抢走输入框的复制、撤销等命令。Web 需要自定义右键菜单时，由宿主明确关闭浏览器菜单；本库不修改全局设置。

### 按需读取列表

在有界区域内使用 `WinListBox`。示例中的选区由调用方保存；保留数据源实例，改变排序或过滤时再替换。不要在 `itemAt` 中发起 I/O。

```dart
final reports = WinListSource<int>(
  itemCount: 10000,
  itemAt: (i) => .new(value: i, label: '报告 ${i + 1}'),
  indexOfValue: (value) => value >= 0 && value < 10000 ? value : null,
);

Widget reportList(Set<int> selected, ValueChanged<Set<int>> update) => SizedBox(
  height: 220,
  child: WinListBox<int>(
    options: reports,
    selected: selected,
    mode: .extended,
    onChanged: update,
  ),
);
```

虚拟化只减少可见范围以外的创建工作，不会把全选变成常数时间。要做大列表的按键定位，可另外提供 `findPrefix`，避免逐项读取。参见[列表选择](example/lib/src/controls/choices.dart)和[拖动排序](example/lib/src/controls/ordering.dart)。

`WinSearchBox.suggestions` 也可以直接返回 `WinListSource`，不必先转成普通列表。刷新候选时用 `indexOfValue` 恢复高亮，确认时按行号读取并核对业务值，`itemAt` 无需保留上次返回的对象。

### 滑块松手再提交

拖动会触发昂贵的筛选或图表更新时，给 `Slider` 或 `Slider.range` 传 `commitOnEnd: true`。滑块自行显示预览，松手时才通过 `onChanged` 提交变化，取消拖动不写回。键盘仍逐档提交。需要实时联动时保留默认值 `false`。

[运行示例与验收说明](example/README.md) · [菜单回归](test/menus/menu_test.dart) · [控件回归](test/controls/controls_test.dart)
