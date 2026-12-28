# Windows · 侧栏、页签与编辑器

## 自适应侧栏

点击「小林」进入通知页，再从侧栏返回账户。预览内容宽度小于 420 时，用菜单按钮展开临时侧栏。

<flutter-preview name="winNavigation" expanded>

<<< @/../lib/examples/win_ui/navigation.dart

</flutter-preview>

`WinNavigationView` 通过 `value` 和 `onChanged` 管理当前页。`items` 只声明导航项，正文由调用方根据当前值传给 `child`。`WinNavigationTile` 在正文中提供第二个入口；`WinPersonPicture` 显示账户头像，`WinBadge` 显示数量。

## 文档页签与编辑器 {#documents}

在第一篇笔记里写几行字，点加号新建一篇，再切回第一篇。切换自动换行不会向原文插入换行符。最后一篇笔记不允许关闭。

<flutter-preview name="winDocuments">

<<< @/../lib/examples/win_ui/documents.dart

</flutter-preview>

固定的属性页用 `WinTabs`。允许新建和关闭文档时用 `WinDocumentTabs`，在 `onAdd`、`onClose` 中维护列表与当前值。示例用递增的编号作为 `TabItem.value` 和编辑器的键，而不是用会随关闭而改变的下标。

`WinTextEditor` 需要确定的高度，示例把文档区放在 `Expanded` 中。`WinStatusBar.message` 显示总数，右侧的 `WinStatusPart` 标识当前笔记。示例只在内存中保留已打开的文档，关闭后不写入磁盘。
