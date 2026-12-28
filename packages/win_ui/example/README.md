# Windows 桌面示例

在仓库根目录运行 `flutter pub get`，进入 `packages/win_ui/example`，运行 `flutter run -d windows` 或 `flutter run -d chrome`。Windows 版本按 F11 切换全屏。默认启动桌面，而不是控件目录。

**Windows 版默认连接本机的文件和进程。** 在标有“本机”的窗口中，改名、剪切、删除、启动和结束任务都会影响当前电脑。只看界面请从发布目录运行 `win_example.exe --demo`，或用 Web 版。模拟数据关闭示例后重置。

| 从这里开始 | 建议验证 |
| --- | --- |
| [Windows 控件](screenshots/desktop-controls.png) | 双击桌面快捷方式，按 Ctrl+F 输入类名或中文名，回车启动对应演示。 |
| 开始菜单与任务栏 | 打开开始菜单，搜索应用，固定或拖动磁贴。打开两个窗口并贴靠，再通过任务栏还原。 |
| [文件资源管理器](screenshots/desktop-explorer.png) | 打开“此电脑”，在地址栏和目录树间导航。用 `--demo` 查看快速访问及示例文件，或在自己新建的测试目录中验证本机操作。 |
| [任务管理器](screenshots/desktop-task-manager.png) | 右击任务栏打开，按资源列排序，切换到“性能”或“详细信息”。要练习结束示例窗口，请先使用 `--demo`。 |
| 设置 | 从开始菜单打开设置，修改个性化和文字大小。通过“系统 → 通知和操作”编辑快速操作，通过“系统 → 剪贴板”启用文件复制历史。 |

系统可能拦截 Win 组合键。开始菜单可用 Ctrl+Esc，文件剪贴板可用 Ctrl+Alt+V，也可以直接用鼠标点对应入口。

## Windows 本机模式

Windows 版右击任务栏空白处，切换**本机资源管理器和任务管理器**。打开时直接进入“此电脑”；关闭时关闭本机视图，原来的模拟窗口保留。开关不持久化，Web 版没有本机入口。旧的 `--host` 启动方式与默认启动相同。

```powershell
# 同时打开本机资源管理器和任务管理器；也可以只传一个窗口参数。
.\win_example.exe --explorer --tasks
# 使用模拟目录和模拟进程，不访问本机数据源。
.\win_example.exe --demo --explorer --tasks
```

| 入口 | 数据与操作 |
| --- | --- |
| 此电脑 / 文件资源管理器 | 本地卷容量、当前用户的已知文件夹和文件属性。展开目录树只枚举一级；Ctrl+L 输入本地绝对路径，Alt+← / → 进退，Alt+↑ 上一级，F5 刷新。Ctrl+F 仅筛选当前目录。 |
| 文件操作 | Ctrl+N 新窗口，Ctrl+Shift+N 新建文件夹，右键新建文本文档，F2 改名。Ctrl / Shift 多选，Ctrl+A 全选，Ctrl+C / X / V 通过 Windows 文件剪贴板复制、剪切和粘贴。 |
| 任务管理器 → 进程 / 详细信息 | 按名称、PID 等筛选和排序。支持切换到窗口、请求关闭、查看属性、定位程序文件和结束任务；详细信息中可调整优先级。通过“查看”刷新或暂停采样。 |
| 任务管理器 → 性能 | 整机 CPU、物理内存、物理磁盘读写和活动物理以太网 / WLAN 适配器的收发速率。未采到、权限不足或计数器重置显示 `—`，不会用模拟数据补齐。 |

本机窗口仍由 `win_ui` 绘制，不是嵌入系统的 Explorer 或 Taskmgr。进程 I/O 不是物理磁盘读写，工作集不是专用内存，CPU 根据系统时间差计算，分组和读数可能与系统工具不同。最小化、锁屏或切走虚拟桌面会暂停相应数据源。

### 操作范围

- “此电脑”、开始菜单的文档与图片、任务栏资源管理器的“本机位置”使用系统返回的路径。桌面示例文件、桌面回收站、“运行”、设置和电源仍属模拟会话，不会把虚拟路径交给系统执行。
- 双击常见文档使用系统关联打开；程序或未知类型会先询问。地址栏不解析命令行。文件浏览限于本地路径，不跟随目录联接、云端占位项或 UNC 路径。
- 粘贴前显示来源和目标，确认后复核剪贴板版本；同名保留两份。单批最多 4096 项。文件操作可能部分完成，出错后先刷新核对，不要直接重复粘贴。
- Delete 经确认后移入 **Windows 系统回收站**，没有永久删除入口。同一窗口用 Ctrl+Z 请求还原最近一批删除。还原依赖系统返回的回收站项目身份，最多保留最近 8 批凭据；凭据过期、窗口关闭或操作中断时请检查系统回收站。
- “文件 → 运行新任务”接受系统程序名或本地文件完整路径，浏览选中后仍须点确定，不解析额外参数。更改优先级和强制结束需要确认，执行前核对 PID 与创建时间。只管理同用户、同会话的可操作进程，排除示例自身、系统桌面外壳和关键进程。强制结束可能丢失未保存的数据。

实现见 [Windows runner](windows/runner/host) 和 [示例数据层](lib/src/host)。本机通道只在 Windows 上可用，不要求以管理员身份运行。

### 验证

在本目录运行 `flutter test test/host` 验证通道、切换、窗口与计数器。Windows 本地集成检查先构建 `flutter build windows --release`，再执行：

```powershell
cmake --build build/windows/x64 --config Release --target win_host_tests
.\build\windows\x64\tests\Release\win_host_tests.exe
```

原生测试在当前 TEMP 下新建独立测试目录，验证分页、取消、中文路径、文件操作和专用测试子进程。可选参数 `--with-recycle` 会把测试目录中的样本实际移入 Windows 回收站并还原。此测试目标不随发布包构建。

界面回归使用受控数据源，不枚举测试机文件或进程。[地址栏](test/host/address_pixels_test.dart)、[经典控件](../test/controls/native_lines_test.dart)和[窗框](../test/windows/frame_pixels_test.dart)按实际设备像素读取合成结果，覆盖 100%、125%、150%、175% 和 200%。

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

### 两个行高亮用例（模拟模式）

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

重点复核[快速访问行对齐](test/explorer/alignment_test.dart)和[进程名称、图标、末列边界](test/tasks/process_test.dart)。离屏导出时将 `UI_CAPTURE_DIR` 指向已有输出目录。`UI_CAPTURE_RATIO` 控制导出倍率，不改变逻辑布局。

### 项目资料库回归

`flutter test` 运行 [交互、布局与换肤测试](test/explorer_test.dart)。测试窗口覆盖 320–1190 逻辑像素，断点组使用 1.3 倍字号，窄屏三级菜单另测 1.5 倍。截图来自 Flutter 渲染树，不是系统窗口截图。

需要按系统默认字体离屏复核时，在本示例目录使用[截图复核命令](../../material2_ui/example/README.md#截图复核)，将 `$entry` 改为 `'test/explorer_test.dart'`。运行前设置 `$env:UI_CASES = '^phone$'` 复现窄屏菜单；其他可选用例有 `win7`、`win10`、`switch`、`resize`。
