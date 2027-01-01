# 导航栏与底部标签栏

点 **Favorites** 切到 Osaka，再用分段选择器切换 iOS 18 和 26。点右上角 **Open** 进入详情，按左上角返回箭头，页面仍停在收藏标签。

<flutter-preview name="iosNavigation" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/navigation.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/navigation.dart#icons [Icons]

<<< @/../lib/examples/ios_ui/navigation.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## AppBar.buildToolbar 导航栏

放在 `core_widgets` 的 `Scaffold.appBar`。用 `title` 设置居中标题，`actions` 放置操作。在可返回的路由上自动显示返回按钮；全屏对话框显示关闭按钮。显式传入 `leading` 或将 `automaticallyImplyLeading` 设为 false 可替代或关闭自动按钮。

默认处理状态栏安全区。若父级已负责占位和状态栏图标明暗，设置 `ignoreStatusBar: true`。iOS 26 下，正文滚到导航栏下方时才加背景柔化效果。

## BottomTabBar 底部标签栏

放在 `Scaffold.footer`，至少提供两个 `BottomTabBarItem`。用 `selectedIndex` 指定当前页，在 `onChanged` 中更新下标和正文。组件不管理页面栈；需要保留多页状态时可以搭配 `IndexedStack`。

- `selectedIcon` 在选中时替换普通图标。单项设置 `enabled: false` 后不能激活。
- 在 iOS 26 下按住 **Explore**，把手指移到底栏上方，再横向滑到 **Favorites** 上方。玻璃和强调色会跟着走，正文不变；在栏外松手也会按最后跟随的标签切页，只调用一次 `onChanged`。若外部没有更新 `selectedIndex`，指示器会回到原页。
- 底栏默认跟随手指。将 `Tokens.bottomTabBar` 设为 `IosTabsThemeData(followFinger: false)` 可改为移出取消。两种模式都要从可用标签起手，停在禁用项上或手势被系统取消不会切页。
- 自定义单排滑选可在 `TouchActionScope` 设置 `followAxis: .horizontal`，纵排用 `.vertical`。它只跟踪从本组按下的指针，不扩展初次点击区域。`onPositionChanged` 返回未投影的全局位置，命令只写在各项的 `onChanged` 中。单项可用 `TouchAction(requireDirectHit: true, …)` 排除越界激活，例如[工具栏](./toolbar)中的删除命令。
- iOS 18 的栏底色延伸至屏幕下沿；iOS 26 的浮动胶囊避开手势区。栏内已处理安全区，不需要再加一层底部留白。
- 想让列表从浮动栏下方透出时，打开 `Scaffold.extendBody`，并为最后一项预留滚动空间。
