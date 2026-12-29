# Windows · 安装与入门

示例用 `flutter_hooks` 管理状态。把以下依赖合并到应用的 `pubspec.yaml`，调整相对路径并执行 `flutter pub get`。

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_hooks: ^0.21.3+1
  core_widgets:
    path: ../packages/core_widgets
  win_ui:
    path: ../packages/win_ui
```

## 运行第一个按钮

将 **Full example** 中的完整源码复制到 `lib/main.dart`，执行 `flutter run`。点两次按钮，计数从 0 变成 2。

在 `WidgetsApp.builder` 中用 `ComponentProvider` 安装一次 `WinComponents`，让页面和浮层共用预设。局部改色用 `Div.style.vars` 或控件的 `style`；再挂一个 Provider 会替换整套预设，不会合并祖先的配置。

<flutter-preview name="winStart" expanded>

::: code-group

<<< @/../lib/examples/win_ui/start.dart#usage [Usage]

<<< @/../lib/examples/win_ui/start.dart#setup [App setup]

<<< @/../lib/examples/win_ui/start.dart [Full example]

:::

</flutter-preview>

## 切换外观

在输入框里写点文字，再切换平面和 Aero 外观。示例更新的是应用入口的 `WinComponents`，不用给输入框单独挂载预设。独立运行时，把上一节的完整源码保存为 `lib/start.dart`，把本例保存为 `lib/main.dart`。

<flutter-preview name="winAppearance">

::: code-group

<<< @/../lib/examples/win_ui/appearance.dart#usage [Usage]

<<< @/../lib/examples/win_ui/appearance.dart [Full example]

:::

</flutter-preview>

## 换成其他示例

把[按钮示例](./controls#buttons)的 **Full example** 保存为 `lib/buttons.dart`。保留上面的 `WinStartExample`，增加导入并替换 `main`：

```dart
import 'buttons.dart';

void main() => runApp(const WinStartExample(child: WinButtonsExample()));
```

<script setup>
import Directory from '../.vitepress/theme/Directory.vue'
import { windows } from '../.vitepress/catalog'
</script>

<Directory :groups="windows" placeholder="搜索 win_ui 示例，例如 WinTree、窗口" />
