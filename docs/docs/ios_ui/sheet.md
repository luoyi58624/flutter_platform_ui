# IosSheet 模态页面

点 **Edit trip**，留意后面的行程卡片：页面向后缩小，半高编辑器从底部上移。向上拖抓手或列表可展开，向下拖时列表先回到顶部，再把位移交给面板。选择一个新城市，点 **Save** 保存；点 **Cancel** 或下拉退出，原来的城市不变。

<flutter-preview name="iosSheet" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/sheet.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/sheet.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 什么时候使用

要在当前任务上编辑、选择或查看详情，用 Sheet。只需列出几个命令，用[操作菜单](./action_sheet)。编辑器拿到的是原值的副本，调用 `IosSheet.pop(context, value)` 后，`show<T>` 的 Future 返回这个值。未提交就关闭返回 null。

## 高度与手势

- 默认只有 `.large`。提供 `detents: const {.medium, .large}` 后，从半高打开。可用 `initialDetent` 覆盖起点，通过 `onDetentChanged` 观察档位变化。
- 调整顶部留白比例时，直接用 `Navigator.push` 推入带 `topGap` 的 `IosSheetRoute`。直接推入时继承导航器的环境。
- 点抓手切换档位，也可在面板内部调用 `IosSheet.of(context).snapTo(.large)`。抓手支持键盘和读屏。可滚动正文使用 `core_widgets` 的 `Scroll` 参与连续手势交接；日期滚轮独立消费纵向手势。
- `enableDrag: false` 关闭拖动。`dismissible: false` 禁止背景点击、下拉和系统返回，仍可以主动保存或取消。可用 `PopScope` 拦截尚未保存的更改。
- 默认使用最近的 Navigator。要盖住所有标签栏，传 `useRootNavigator: true`。后页联动依赖路由支持 Flutter 的 `delegatedTransition`，不需要截图，也不会重建一份页面。
- iOS 18 使用连续的底部面板，iOS 26 在半高时保留悬浮间距，展开后贴底。两套外观都会避开键盘，宽屏下限制面板宽度。
