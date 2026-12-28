# Material 2 · 菜单与工具栏

## 把同一组文件操作放在四个位置

先在常驻菜单点「收藏」，看看星标。再打开「文件」菜单或行尾的三点按钮，这时应该看到「取消收藏」。也可以在文件行上右键或长按。

<flutter-preview name="m2Menus" expanded>

<<< @/../lib/examples/material2_ui/menus.dart

</flutter-preview>

`M2MenuItem` 是命令的声明，和普通 `MenuItem` 可以一起使用。`children` 创建子菜单，`.divider()` 分隔命令，`disabled` 保留暂时不能执行的操作。

| 需要的入口 | 组件 | 数据来源 |
| --- | --- | --- |
| 常驻面板、菜单栏 | `M2Menu`、`M2MenuBar` | `items` |
| 从目标旁弹出、在指针处打开 | `M2PopupMenu`、`M2ContextMenu` | 固定列表用 `menus`，打开时再读状态用 `getMenus` |

网页上若出现浏览器自己的右键菜单，仍可以通过三点按钮练习同一组命令。是否关闭浏览器原生菜单由应用决定。

## 浮动操作和自定义下拉面板

点「放大」或「缩小」调整正文字号。点击下方字号打开面板，选择「恢复默认字号」。

<flutter-preview name="m2Toolbar">

<<< @/../lib/examples/material2_ui/toolbar.dart

</flutter-preview>

`M2FloatingToolbar` 适合几条紧凑的命令。如果弹出内容并不是命令列表，使用 `M2Dropdown.builder` 直接构建组件。用 `Popup.of(context).close()` 收起时，传入的是 `builder` 里的上下文，不是页面的上下文。
