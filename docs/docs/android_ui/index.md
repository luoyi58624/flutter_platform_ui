# Material 2 · 安装与入门

示例用 `flutter_hooks` 管理状态。把以下依赖合并到应用的 `pubspec.yaml`，调整相对路径并执行 `flutter pub get`。

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_hooks: ^0.21.3+1
  core_widgets:
    path: ../packages/core_widgets
  android_ui:
    path: ../packages/android_ui

flutter:
  uses-material-design: true
```

## 运行第一个按钮

先在 `WidgetsApp.builder` 中挂载 `ComponentProvider(components: const AndroidComponents(version: .m2), child: navigator!)`，让页面、路由和弹层共用一套预设。组件内部不会自动安装预设。`AndroidVersion.m2` 是默认外观，`.m3` 只做预留，目前仍使用 M2 样式。

将 **Full example** 中的完整源码复制到 `lib/main.dart`，执行 `flutter run`。点两次按钮，计数从 0 变成 2。

<flutter-preview name="m2Start" expanded>

::: code-group

<<< @/../lib/examples/android_ui/start.dart#usage [Usage]

<<< @/../lib/examples/android_ui/start.dart#setup [App setup]

<<< @/../lib/examples/android_ui/start.dart [Full example]

:::

</flutter-preview>

## 换成其他示例

把[按钮示例](./basics#buttons)的 **Full example** 保存为 `lib/buttons.dart`。保留上面的 `AndroidStartExample`，增加导入并替换 `main`：

```dart
import 'buttons.dart';

void main() => runApp(const AndroidStartExample(child: AndroidButtonsExample()));
```

<script setup>
import Directory from '../.vitepress/theme/Directory.vue'
import { material } from '../.vitepress/catalog'
</script>

<Directory :groups="material" placeholder="搜索 android_ui 示例，例如 AndroidTable、输入" />
