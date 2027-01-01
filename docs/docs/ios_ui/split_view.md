# IosNavigationSplitView 分栏导航

在花卉手记中点 **Poppy**，编辑右侧笔记，再把窗口缩到 600 点以下。当前花朵会变成独立详情页，笔记和选区都还在。窄屏从左边缘滑回列表，或点返回箭头，再选择另一种花。


<flutter-preview name="iosSplitView" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/split_view.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/split_view.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 布局和返回

- 依据**父级可用宽度**而非设备型号判断。达到 `breakpoint`（默认 680）时显示两栏；`sidebarWidth` 默认 292，最多占可用宽度的 45%。从右到左排版时侧栏自动移到右边。
- 宽屏未选择时显示 `placeholder`。窄屏使用独立的 [iOS 导航栈](./app)，系统返回或完成侧滑时把值设为 `null`；半途取消保留详情。详情的标题和返回按钮由组件创建，`detailBuilder` 只返回正文。
- `value` 和 `modelValue` 二选一。每个 `IosSidebarItem` 的 `value` 必须唯一。外部值对应的项目不存在或已禁用时，不会自动选择相邻行，也不改写业务值。

## 状态与长列表

同一目标在调整窗口宽度、改变系统外观或重新排列侧栏后保留详情状态。主动切换目标或退出详情会移除对应的编辑器，示例通过 `notes` 保留每种花的草稿。

单独的列表使用 `IosScrollView` 和 `ListTile`。分栏的返回按钮文案由 `Tokens.appBar` 中的 `IosAppBarThemeData.backButtonLabel` 指定。侧栏按需构建行，切换到尚未创建的目标会定位到对应行；已可见时不移动。手指上下滑只滚动，不会像[固定页签](./tabs)那样切换目标。
