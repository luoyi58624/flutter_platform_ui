# CupertinoApp 应用与页面栈

点 **Kyoto** 打开详情，切换到 **Saved**，再切回 **Explore**，仍然停在 Kyoto 详情。可以从左边缘向右滑返回，或再次点当前标签直接回到该标签首页。打开 **Dark** 检查两个标签的明暗切换。

<flutter-preview name="iosApp" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/app.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/app.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 入口和主题

`CupertinoApp` 在根 Navigator 上方安装 [iOS 预设](./)、`CupertinoTheme` 和 `CupertinoScrollBehavior`。默认 iOS 18，示例使用 iOS 26。既有应用不用迁移路由，在局部包一层 `CupertinoTheme` 即可。注意独立导航器应当放在主题里面。

| 配置 | 作用 |
| --- | --- |
| `CupertinoThemeData` | 指定明暗模式、主色、页面与栏背景，未设置明暗模式时跟随环境 |
| `CupertinoTextThemeData` | 覆盖正文、按钮、普通导航标题及大标题排版 |
| `CupertinoColors`、`CupertinoDynamicColor` | 用 `resolveFrom(context)` 解析语义颜色，跟随明暗与高对比度变化 |
| `CupertinoPageScaffold` | 顶部导航栏与底部工具栏分开处理安全区，键盘出现时缩短正文；可选择延伸到栏背后 |

## 页面与返回

使用声明式路由和深链时，可以通过 `CupertinoApp.router(routerConfig: config)` 接入已有的 RouterConfig，不再传 home 或 routes。

- 命名路由自动使用 `CupertinoPageRoute<T>`。自定义路由可传 `title` 给[导航栏](./navigation)，也可用 `CupertinoPage<T>` 配合声明式 Navigator.pages。
- 常规页面从阅读结束侧进入，后页稍向另一侧让位。用 `PopScope` 或 `enablePopGesture: false` 可阻止边缘返回。全屏对话框从底部进入并显示关闭按钮；要让后页缩小并保留圆角，请使用 [Sheet](./sheet)。
- `CupertinoPageTransition` 和 `CupertinoFullscreenDialogTransition` 可独立使用。手势接管时使用线性进度，普通切换使用缓动。
- 每个 `CupertinoTabView` 都有独立的 Navigator，内层页面可直接用 `Navigator.of(context)` 跳转。要跨整个标签栏打开页面则选择根导航器。
- `CupertinoTabScaffold` 首次访问时才构建页面。可以传入 `CupertinoTabController` 后设置 `index` 切换；由创建方释放控制器。`onReselect` 仅在用户再次点击选中项时触发。
- [底栏](./navigation)默认在移出后继续跟随手指，松手再切页。iOS 18 保留经典按压反馈，iOS 26 显示移动的玻璃。需要移出取消时，给 `CupertinoTabScaffold` 传入 `followFinger: false`。
