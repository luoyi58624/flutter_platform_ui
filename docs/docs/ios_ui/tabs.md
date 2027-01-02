# Tabs 页内标签

在 **Today** 中点 **Save**。按住 **Today** 往下拖出标题栏，保持按住并移到 **Next** 下方，在那里松手。正文这时才从 Kyoto 切到 Osaka。切回 **Today**，仍是 **Saved**。关掉 **Follow** 再试，移出后松手会保留原页。

<flutter-preview name="iosTabs" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/tabs.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/tabs.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 选择与状态

- 每个 `TabItem<T>` 的 `value` 必须唯一，`label` 是标题，`child` 是正文。没有正文也可单独使用标题栏。纯图标标题请设置 `semanticLabel`。
- 用 `value` 控制选中的页签，或用 `modelValue` 双向绑定。用户请求切换或外部模型更新会触发 `onChanged`；回传 `value`、移动预览和系统取消不会。禁用页签不能被用户激活。
- 默认首次访问才创建正文，离开后保留状态并暂停动画。设为 `keepAlive: false` 会卸载隐藏页。需要每一页有独立的返回历史时，改用 [IosTabScaffold](./app)。

## 滑动与横向滚动

能容纳所有标题时，固定栏由 `Tokens.tabs` 中的 `IosTabsThemeData(followFinger: true)` 控制，用和[底部标签栏](./navigation)相同的越界滑选。横向拖动不重建正文。文字放大或宽度不足以容纳所有 `tabStyle.minWidth` 时，标题栏允许横向滚动，不会在滚动结束时误选。方向键、Home 和 End 移动焦点，回车或空格确认。
