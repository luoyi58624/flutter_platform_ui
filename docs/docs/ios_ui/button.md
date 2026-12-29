# CupertinoButton 按钮

## 切换 iOS 18 和 26

点两次 **Add item**，再点 **Switch**。数量仍是 2，按钮会换一套外观。按住按钮观察反馈，松开后点 **Reset** 清零，重置按钮随即禁用。

<flutter-preview name="iosButtons" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/button.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/button.dart#version [Switch version]

<<< @/../lib/examples/ios_ui/button.dart [Full example]

:::

</flutter-preview>

独立运行时，将[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再将本页的 **Full example** 保存为 `lib/main.dart`。

| 用法 | iOS 18 | iOS 26 |
| --- | --- | --- |
| `CupertinoButton` | 强调色文字，无底色 | 中性玻璃胶囊 |
| `CupertinoButton.filled` | 强调色填充，圆角矩形 | 着色玻璃胶囊 |
| 按住按钮 | 淡化 | 改变明暗并略微放大 |

iOS 26 的玻璃效果由背景滤镜、高光和阴影绘制，不调用 UIKit。开启高对比度时改用实色；开启减少动态效果时保留明暗反馈，不再缩放。

## 交互与布局

- `onTap` 同时响应指针、键盘和读屏激活。若也设置了 `event.onTap`，只调用后者。纯图标按钮用 `semanticLabel` 提供读屏名称。
- 用 `disabled: true` 禁用按钮。示例中的 `Reset` 仅在数量大于 0 时可用。
- `block: true` 占满可用宽度。普通和整行按钮的默认最小高度分别为 44 和 50，文字较大时可继续增高。
- 单个按钮用 `style` 覆盖外观。多个按钮共享的尺寸、字号和圆角可通过 `Tokens.button` 配置 `ButtonThemeData`，详见[基础按钮](../core_widgets/base_widgets/button)。
