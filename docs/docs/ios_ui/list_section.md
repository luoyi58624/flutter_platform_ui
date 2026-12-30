# CupertinoListSection 设置列表

点 **Time**，选择另一个小时。点 **Cancel** 保留原值，点 **Save** 更新设置。关掉 **Alerts** 后时间行会禁用。切换 iOS 18 和 26，检查开关和时间是否保留。

<flutter-preview name="iosListSection" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/list_section.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/list_section.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 滑动切换外观

上方的[分段选择器](./controls)开启了 `followFinger: true`。按住 **iOS 26** 右侧慢慢拖过中线，再把手指移到设置行上方。松手前仍是原来的外观，松手才按横向位置确定版本，不会误触设置行。

## 组织设置行

- `CupertinoListSection` 平铺整组内容，`.insetGrouped` 添加横向留白和圆角卡面。用 `header` 和 `footer` 标注分组标题和说明。分组本身不滚动，多组内容可以放在同一个 Scroll 中。
- `CupertinoListTile` 用 `title` 和 `subtitle` 说明设置项，用 `leading` 放图标，`additionalInfo` 显示当前值，`trailing` 放独立的控件。没有尾部控件的可点击行默认显示箭头，设置 `showChevron: false` 可以隐藏。
- 行内按钮和开关独立响应，不会同时触发整行的 `onTap`。用 `disabled` 禁用整行及其内部控件。
- 自定义行也可以单独使用 `CupertinoListTileChevron`。查看[侧滑与折叠](./swipe_actions)，给列表添加双向操作、徽章、分隔线和可展开分组。

## 取消不改值

这里把当前时间复制到局部草稿。弹窗里的[滚轮](./picker)只改变草稿，[确认框](./alert_dialog)返回 true 后才把它写回设置。需要取消时不要把滚轮直接绑到已经保存的模型。
