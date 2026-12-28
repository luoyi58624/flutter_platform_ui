# Windows · 窗口与桌面

## 打开、最小化和恢复便笺

点击任务栏左侧的加号，写一行便笺。再点加号不会创建副本。点任务栏中的文档图标最小化，再点一次恢复，文字仍在；关闭窗口后重新打开则是空白便笺。

<flutter-preview name="winWindow" expanded>

<<< @/../lib/examples/win_ui/window.dart

</flutter-preview>

`WinWindowHost` 管理的是 Flutter 应用内的窗口，不是系统进程或原生窗口。把它放进有界区域，用同一个 `WinWindowManager` 驱动宿主和 `WinTaskbar`。

1. 在 `State` 中创建管理器，不要在 `build` 中创建。页面销毁时调用 `dispose()`。
2. 调用 `open` 时传固定的 `id`，已有窗口会被激活。每次都要新开窗口时，为每个实例分配不同的 ID。
3. 用 `ListenableBuilder` 从 `manager.windows` 构建 `WinTaskButton`。活动窗口执行 `minimize`，其他窗口执行 `activate`。无需再维护一份窗口清单。

## 磁贴和快捷操作

点击「日历」或「邮件」，中间会显示所选应用。下方的「无线网络」和「静音」可以分别切换。这些操作只修改当前示例，不影响系统设置。

<flutter-preview name="winTiles">

<<< @/../lib/examples/win_ui/tiles.dart

</flutter-preview>

`WinTileGrid` 根据可用宽度计算格子尺寸；示例用 4 列，每个默认的中号 `WinTileItem` 占 2 × 2 格。`WinTileButton` 负责点击，网格只负责布局。

下方的 `WinFlyoutSurface` 提供面板背景，`WinUniformGrid` 在给定宽高内平分空间。给 `WinQuickAction` 传布尔值就是受控开关；不传 `value` 则是普通命令。
