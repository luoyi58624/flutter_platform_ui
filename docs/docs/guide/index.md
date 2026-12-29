# core_widgets · 安装与入门

`cores.dart` 提供视图、交互、滚动、浮层与文本能力。`base_widgets.dart` 在这些能力上组合按钮、开关、输入框等控件，不要求安装品牌预设。

## 添加依赖

示例用 `flutter_hooks` 管理状态。把以下依赖加入 `pubspec.yaml`，按应用位置调整 `path`，再执行 `flutter pub get`。

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_hooks: ^0.21.3+1
  core_widgets:
    path: ../packages/core_widgets
```

## 做一个能点击的 Div

把 **Full example** 中的完整源码放入 `lib/main.dart`，执行 `flutter run`。按住时背景变淡，松手后显示次数。尝试按住后移到按钮外再松手，计数不会增加。

<flutter-preview name="coreStart" expanded>

::: code-group

<<< @/../lib/examples/cores/start.dart#usage [Usage]

<<< @/../lib/examples/cores/start.dart#setup [App setup]

<<< @/../lib/examples/cores/start.dart [Full example]

:::

</flutter-preview>

`Style.onTap` 只改变按下时的外观，`Event.onTap` 才提交动作。需要 Tab 聚焦、回车或空格激活时，直接用[原始按钮](../core_widgets/base_widgets/button)。

## 运行其他示例

后续示例可以替换 `CoreExample` 的 `child`。例如，把 [Popup 的第一个示例](../core_widgets/popup)的 **Full example** 保存为 `lib/anchor.dart`，在上方入口增加导入，并替换原来的 `main`：

```dart
import 'anchor.dart';

void main() => runApp(const CoreExample(child: AnchorExample()));
```

- 已有应用不用再套 `WidgetsApp`。浮层需要 `Overlay`，请把组件放在导航器的页面内，保留应用原有路由。
- 预览用 `ComponentProvider` 安装基础的 `Components`，只给出根颜色、图标、选区与滚动预设。改按钮的外观直接用 `style`，不必改应用入口。
- 从 `flutter_widgets.dart` 引入过滤过的 Flutter 类型，避免 `Text`、`Table` 等与本包同名。

[浏览 core_widgets 示例](../core_widgets/) · [直接使用 Material 2](../material2_ui/) · [直接使用 Windows 控件](../win_ui/) · [直接使用 iOS 控件](../ios_ui/)
