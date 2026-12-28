# Windows 桌面示例

在仓库根目录运行 `flutter pub get`，进入 `packages/win_ui/example`，运行 `flutter run -d windows` 或 `flutter run -d chrome`。Windows 版本按 F11 切换全屏。默认启动桌面，而不是控件目录。

桌面中的文件、进程、设备、网络和负载数据均为会话内模拟。关闭整个示例后重置。资源管理器的复制、删除和回收不会改动电脑上的真实文件；任务管理器也不能结束宿主进程。

| 从这里开始 | 建议验证 |
| --- | --- |
| [Windows 控件](screenshots/desktop-controls.png) | 双击桌面快捷方式，按 Ctrl+F 输入类名或中文名，回车启动对应演示。 |
| 开始菜单与任务栏 | 打开开始菜单，搜索应用，固定或拖动磁贴。打开两个窗口并贴靠，再通过任务栏还原。 |
| [文件资源管理器](screenshots/desktop-explorer.png) | 打开“此电脑”或从开始菜单搜索“文件资源管理器”。在快速访问、地址栏和目录树间导航；用两个窗口验证复制、重名处理、撤销与回收。 |
| [任务管理器](screenshots/desktop-task-manager.png) | 右击任务栏打开，展开进程组、按资源列排序、切换到“性能”或“详细信息”，再结束一个示例窗口。 |
| 设置 | 从开始菜单打开设置，修改个性化和文字大小。通过“系统 → 通知和操作”编辑快速操作，通过“系统 → 剪贴板”启用文件复制历史。 |

系统可能拦截 Win 组合键。开始菜单可用 Ctrl+Esc，文件剪贴板可用 Ctrl+Alt+V，也可以直接用鼠标点对应入口。

## Windows 控件

桌面快捷方式、开始菜单的“控件”和 `WinControls.exe` 都能打开[演示目录](lib/src/controls/catalog.dart)。40 个示例分别开窗，目录按中文标题、用途或类名筛选。输入完整的 `WinMenu` 再按 Enter，会优先打开菜单示例，而不是名称相近的菜单按钮。Esc 清空筛选。

每个窗口右上方的三个工具按钮依次用于**切换样式、在新窗口打开、重置此示例**。换肤保留状态；再次从目录打开会激活原窗口。想同时比较不同状态，请打开副本。

| 搜索 | 可以试试 |
| --- | --- |
| [菜单和右键菜单](lib/src/controls/menus.dart) | 右击文件，展开排序子菜单。按 Alt+F 转到菜单栏，按 Esc 逐级退出。 |
| [列表框](lib/src/controls/choices.dart)、[拖动排序](lib/src/controls/ordering.dart) | 在一万条记录中用 Ctrl 和 Shift 选择；在文件夹列表拖动或用 Alt+↑ / ↓ 排序。 |
| [日期范围](lib/src/controls/dates.dart)、[颜色光谱](lib/src/controls/spectrum.dart) | 跨月拖选后按 Shift+方向键调整结束日期；切换光谱形状，观察色值同步。 |
| [写字板、字体和字形](lib/src/controls/typography.dart)、[查找与替换](lib/src/controls/editing.dart) | 对选区应用字形并撤销；将文中的两处“湖畔”全部替换为“海边”，一次撤销恢复。 |
| [文件对话框](lib/src/controls/files.dart)、[页面设置和打印](lib/src/controls/paper.dart) | 另存到虚拟文档，在另一窗口打开。切换纸张方向、调整页边距、比较逐份打印顺序。 |
| [外观对照](lib/src/controls/editing.dart) | 拖动任意一侧的音量滑块，比较两种样式的跟随、禁用和高对比度。 |

这些是应用内控件。字体候选由调用方提供，文件浏览器使用本次桌面会话的虚拟磁盘，打印仅展示设备和页码预览，不访问本机文档、枚举系统字体或发送打印作业。

### 两个行高亮用例

1. 资源管理器 → 快速访问 → 最近使用的文件：单击“使用说明”，再将鼠标移至“待办事项”上边缘，选中和悬停行应当相接。检查[交界处的颜色与命中](test/explorer/alignment_test.dart)。
2. 任务管理器 → 进程：从“CTF 加载程序”的名称移到最右侧“电源使用情况趋势”。整行保持同一底色，移出后恢复热力色；选中时上下边缘也不能漏出相邻行的黄色。检查[各列首尾像素](test/tasks/hover_test.dart)。

## 原文件列表与菜单示例

在开始菜单中打开“项目资料库”，即可使用下面的独立列表示例。它不是桌面里的文件资源管理器。

- 选中一个项目，输入搜索词，切换 Windows 7 / Windows 10 和深色模式。列表、选区和搜索词应保留。
- 右键任意行，依次展开“查看 → 排序方式”，或按方向键进入下一级，Esc 逐级返回。Delete 删除右键所指项目，“撤销删除”恢复。
- 按 Alt+F 打开“文件”，或点“新建”添加项目；在窄屏用标题栏切换版本，菜单提供被隐藏的工具栏命令。

## 三级菜单对照

![Windows 7，渐变与左侧图标栏](screenshots/win7-sort.png)

![Windows 10，平面菜单](screenshots/win10-sort.png)

[深色模式下的键盘菜单](screenshots/win10-dark.png) · [窄屏下拉菜单](screenshots/win7-phone.png)

### 320 宽、1.5 倍文字

| Windows 7 | Windows 10 |
| --- | --- |
| ![Windows 7 窄屏菜单](screenshots/win7-grandchild.png) | ![Windows 10 窄屏菜单](screenshots/win10-grandchild.png) |

在“需求清单.xlsx”上右键，进入“查看 → 排序方式”。放不下两列时用带返回首行的子菜单，可点首行返回，不必点被盖住的父项。按 ←、Esc 回到根菜单后，Delete 仍应作用于原来的文件。宽屏对照见上方图片。[分级返回、焦点与窗口伸缩测试](../test/menus/menu_test.dart)。

### 菜单之间的键盘切换

右键打开三级菜单后按 Alt+F，检查旧菜单是否全部关闭、文件菜单是否只出现一次。按两次 Esc，先收起菜单再退出菜单栏，焦点应回到原文件；单按 Delete 不得重放已关闭面板里的删除命令。参见 [Win7](screenshots/win7-handoff.png) / [Win10](screenshots/win10-handoff.png)。从右到左排版时，向左展开、向右返回；即使屏幕边缘使面板向反方向弹出，按键仍遵循阅读方向。

### 菜单操作之后继续用键盘

聚焦文件后按 Shift+F10，更改排序，确认[文件跟随焦点回到窗口内](screenshots/win7-sorted.png)。再次打开菜单，用方向键选“删除”再按 Enter；删除最后一行时焦点应移到[上一项](screenshots/win10-previous.png)，不能把这次 Enter 传给下一个文件。删除最后一个匹配结果后，双倍字号、320×280 下的[查看全部](screenshots/win7-empty.png)应可点按或用 Enter 激活。[文件导航回归](test/file_navigation_test.dart)覆盖两种外观。

### 搜索中改变窗口宽度

在搜索框部分输入“项目”，再开始拼音组字。拉窄到 [320](screenshots/win10-ime-narrow.png) 再拉宽，未提交的拼音、光标和焦点都应保留。用 Alt+F 打开菜单，调整窗口宽度，再按两次 Esc 回到搜索框。另见 [Win7 深色双倍字号](screenshots/win7-big-search.png)和[自动化回归](test/explorer_test.dart)。图中组字由测试输入通道模拟，不是系统候选窗截图。

输入“项目”后接着[组字 jihua](screenshots/win10-search-composing.png)，不确认，点清除再按 Ctrl+Z。[Win7](screenshots/win7-search-undo.png) 和 [Win10](screenshots/win10-search-undo.png) 都应只恢复“项目”及两条结果；重做恢复空搜索。若先确认“计划”，再撤销也应回到“项目”，不需要手工分隔输入历史。见[搜索回归](test/search_test.dart)。

## 验收

`flutter test` 覆盖[演示目录和各个窗口](test/controls/gallery_test.dart)、[桌面](test/desktop)、[资源管理器](test/explorer)、[任务管理器](test/tasks)、[设置](test/settings)和辅助应用。上表中的桌面图来自 Windows 175% 缩放下的 Release 渲染树，不是用户电脑的桌面。

新增演示时，从 [ui.dart](lib/src/ui.dart) 导入基础布局和内核控件，不从 Flutter 整包绕回 `core_widgets` 的 `hide` 列表。到 [catalog.dart](lib/src/controls/catalog.dart) 登记入口和可检索的公开类型；在 `packages/win_ui` 运行 `flutter test test/example_imports_test.dart` 检查目录和导入规则。

重点复核[快速访问行对齐](test/explorer/alignment_test.dart)和[进程名称、图标、末列边界](test/tasks/process_test.dart)。离屏导出时将 `UI_CAPTURE_DIR` 指向已有输出目录，`UI_FONT` 指向可读取的中文字体，`UI_LATIN` 和 `UI_MONO` 分别指定西文和等宽字体。`UI_CAPTURE_RATIO` 控制导出倍率，不改变逻辑布局。

### 项目资料库回归

`flutter test` 运行 [交互、布局与换肤测试](test/explorer_test.dart)。测试窗口覆盖 320–1190 逻辑像素，断点组使用 1.3 倍字号，窄屏三级菜单另测 1.5 倍。截图来自 Flutter 渲染树，不是系统窗口截图。

可选实字体截图：按 [截图复核方法](../../material2_ui/example/README.md#截图复核) 设置相同的环境变量，改用 `$env:UI_CASES = '^(win7|win10|switch|phone|resize)$'` 再运行测试。
