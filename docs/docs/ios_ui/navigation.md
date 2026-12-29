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

## CupertinoNavigationBar 导航栏

放在 `core_widgets` 的 `Scaffold.appBar`。用 `middle` 设置居中标题，`trailing` 放置操作。在可返回的路由上自动显示返回按钮；全屏对话框显示关闭按钮。显式传入 `leading` 或将 `automaticallyImplyLeading` 设为 false 可替代或关闭自动按钮。

默认处理状态栏安全区。若父级已负责占位和状态栏图标明暗，设置 `ignoreStatusBar: true`。iOS 26 下，正文滚到导航栏下方时才加背景柔化效果。

## CupertinoTabBar 底部标签栏

放在 `Scaffold.footer`，至少提供两个 `BottomTabBarItem`。用 `currentIndex` 指定当前页，在 `onTap` 中更新下标和正文。组件不管理页面栈；需要保留多页状态时可以搭配 `IndexedStack`。

- `selectedIcon` 在选中时替换普通图标。单项设置 `enabled: false` 后不能激活。
- 在 iOS 26 下按住 **Explore**，滑向 **Favorites**。移动过程中只预览，不提前换页。松手后调用一次 `onTap`；滑出底栏或落在禁用项上不会切页。若外部没有更新 `currentIndex`，指示器会回到原页。
- iOS 18 的栏底色延伸至屏幕下沿；iOS 26 的浮动胶囊避开手势区。栏内已处理安全区，不需要再加一层底部留白。
- 想让列表从浮动栏下方透出时，打开 `Scaffold.extendBody`，并为最后一项预留滚动空间。
