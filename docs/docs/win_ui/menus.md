# Windows · 菜单与对话框

## 让多个入口共享命令

在下方菜单点「固定」，再打开「文件(F)」或行尾的更多按钮，此时命令已变为「取消固定」。文件行还接受右键和长按。浏览器占用右键时，可以改用可见按钮。

<flutter-preview name="winMenus" expanded>

<<< @/../lib/examples/win_ui/menus.dart

</flutter-preview>

`WinMenuBar` 和常驻的 `WinMenu` 读取 `items`。`WinMenuButton` 自带按钮，`WinPopupMenu` 可以把普通组件作为触发目标，`WinContextMenu` 则包住整行。后三者能用 `getItems` 在打开时读取最新状态；固定菜单也可以直接给 `items`。

- 菜单栏持焦时，用方向键进入子菜单，Esc 逐级返回。桌面应用可用 Alt 或 F10 进入主菜单栏；同一窗口通常只让一条菜单栏开启 `globalShortcuts`。
- `WinListItem` 负责文件行，`WinStockIcon` 提供彩色文件图标。菜单中的 `MenuItem.divider` 仅分隔命令，禁用项保留位置但不能触发。

## 输入对话框与多页属性

点击「重命名」，试着只输入空格，然后输入新名称并确认。打开「属性」检查常规页，切到「详细信息」查看文档类型。

<flutter-preview name="winDialogs">

<<< @/../lib/examples/win_ui/dialogs.dart

</flutter-preview>

`WinCommandLink` 适合带说明的命令。`WinDialog.prompt` 的 `validate` 返回错误文字时阻止提交，取消则返回 `null`。多页内容用 `WinDialog.show` 包住 `WinPropertySheet`，每页用 `TabItem`，键值对用 `WinPropertyRow`。

只需用户回答是或否时，使用 `WinDialog.confirm`。属性页需要编辑时，将草稿放在外层，在 `onApply` 中校验并保存；返回 `false` 可阻止确认退出。
