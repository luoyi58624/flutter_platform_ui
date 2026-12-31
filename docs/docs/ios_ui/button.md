# CupertinoButton 按钮

## 切换 iOS 18 和 26

点两次 **Add item**，再点 **Switch**。数量仍是 2，按钮会换一套外观。观察斜向色带穿过 **Switch** 的位置，再按住 **Add item** 轻轻移动手指，比较普通玻璃和强调色玻璃。点 **Reset** 清零后，重置按钮随即禁用。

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
| 按住按钮 | 淡化 | 轻微放大，亮斑跟随触点，松开后回弹 |

普通玻璃透出背后的颜色，强调色玻璃保留较浓的填充色，适合主要操作。在白底上，两者的差别主要是颜色和边缘反光。可对照 [Apple 的玻璃配色示例](https://developer.apple.com/design/human-interface-guidelines/color#Liquid-Glass-color)。

这里使用 Flutter 绘制，不调用 UIKit。支持 [着色器背景滤镜](https://docs.flutter.dev/ui/design/graphics/fragment-shaders#imagefilter-api) 时，默认胶囊边缘会折射背景，文字和图标不变形。其他平台用模糊、透色和方向性高光近似。高对比度下改用实色；减少动态效果时保留明暗反馈，关闭缩放和跟手光斑。

## 交互与布局

- `onTap` 同时响应指针、键盘和读屏激活。若也设置了 `event.onTap`，只调用后者。纯图标按钮用 `semanticLabel` 提供读屏名称。
- 用 `disabled: true` 禁用按钮。示例中的 `Reset` 仅在数量大于 0 时可用。
- `block: true` 占满可用宽度。普通和整行按钮的默认最小高度分别为 44 和 50，文字较大时可继续增高。
- 单个按钮用 `style` 覆盖外观。多个按钮共享的尺寸、字号和圆角可通过 `Tokens.button` 配置 `ButtonThemeData`，详见[基础按钮](../core_widgets/base_widgets/button)。
