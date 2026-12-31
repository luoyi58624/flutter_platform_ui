# CupertinoSwipeActions 侧滑操作与折叠行

用手指向左短滑邮件，露出 **Flag** 和 **Archive**。按住一项滑到另一项上松手，或者直接继续左滑归档。向右滑可以调整已读状态。点 **Undo** 撤销最近一次归档，点 **Inbox** 折叠整组。

桌面端可先让行获得焦点，用 Alt 加方向键展开操作，再用鼠标点击。鼠标横拖不会执行归档。


<flutter-preview name="iosSwipeActions" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/swipe_actions.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/swipe_actions.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 侧滑与确认

- `leading` 和 `trailing` 都从各自的外侧向内排列，随文字方向翻转。点击正文会先收起已打开的操作，不穿透到列表项。纵向滚动和页面边缘返回不会触发操作。
- `allowsFullSwipe` 默认关闭。开启后，越过阈值并松手才执行对应侧第一项；拉回或取消手势不会执行。第一项禁用时不会换成第二项。不可逆的操作应再做一次[确认](./alert_dialog)。
- 为每行使用稳定的业务键。用 `CupertinoSwipeActionsController.open(.trailing)` 打开操作区，`close()` 收起。行内有焦点时可用 Alt 加左右方向键。读屏可直接选择操作名称。
- iOS 18 使用连片色块，iOS 26 使用独立圆角操作。操作名建议简短，图标可通过 `icon` 替代可见文字，`label` 仍用于读屏。

## 展开状态和列表附件

`CupertinoExpansionTile` 默认折叠时释放子树。需要保留输入内容时设 `maintainState: true`。通过 `CupertinoExpansionTileController` 展开、折叠或切换；控制器由创建者释放。

`CupertinoBadge` 默认隐藏零，超过 99 显示 99+；`.dot` 是状态点。`CupertinoDivider` 支持起止缩进与竖向分隔。`CupertinoListTileChevron` 可单独放在自定义导航行末尾。
