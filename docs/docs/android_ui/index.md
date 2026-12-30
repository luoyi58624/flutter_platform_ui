# Material 2 / 3 · 安装与入门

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

在 `WidgetsApp.builder` 中挂载一次 `ComponentProvider`，包住整个导航器。页面、路由和弹层共用这套预设，不要在单个按钮或页面里重复挂载。默认是 M2，使用 M3 只需改入口：

```dart
builder: (_, navigator) => ComponentProvider(
  components: const AndroidComponents(version: .m3),
  child: navigator!,
),
```

将 **Full example** 中的完整源码复制到 `lib/main.dart`，执行 `flutter run`。点两次按钮，计数从 0 变成 2。

<flutter-preview name="m2Start" expanded>

::: code-group

<<< @/../lib/examples/android_ui/start.dart#usage [Usage]

<<< @/../lib/examples/android_ui/start.dart#setup [App setup]

<<< @/../lib/examples/android_ui/start.dart [Full example]

:::

</flutter-preview>

## 对比 M2 与 M3 {#versions}

把 **Reading** 改成自己的任务名，关闭 **Play sound**，拖动时长，再点 **M2 / M3**。同一份草稿不会重置。点 **Review** 看弹窗，关闭后再换版本对照。

要独立运行，把上面计数按钮的 **Full example** 保存为 `lib/start.dart`，再把下面的 **Full example** 保存为 `lib/main.dart`。示例已经在入口安装预设，不需要在表单里再包一层 `ComponentProvider`。

| 看哪里 | M2 | M3 |
| --- | --- | --- |
| 单选按钮组 | 选中段使用主色 | 胶囊外框，选中段用次级容器色 |
| 输入框 | 默认描边，高 44 | 默认填充和下划线，高 56 |
| 开关、滑块 | 圆形把手、细轨道 | 开关滑块随状态变径；滑块用竖条把手和断开的轨道 |
| 弹窗 | 卡片色和投影 | 分层表面色、28 圆角 |

<flutter-preview name="androidVersions" expanded>

::: code-group

<<< @/../lib/examples/android_ui/versions.dart#usage [Usage]

<<< @/../lib/examples/android_ui/start.dart#setup [App setup]

<<< @/../lib/examples/android_ui/versions.dart [Full example]

:::

</flutter-preview>

M3 使用内置的浅色和深色方案，不读取设备壁纸。使用 `ThemeModeProvider` 切换明暗。在某一处只想改变主色、圆角或尺寸时，用 `Div(style: .new(vars: ...))` 覆盖相应 token，不需要第二个 `ComponentProvider`。

## 换成其他示例

把[按钮示例](./basics#buttons)的 **Full example** 保存为 `lib/buttons.dart`。保留上面的 `AndroidStartExample`，增加导入并替换 `main`：

```dart
import 'buttons.dart';

void main() => runApp(const AndroidStartExample(version: .m3, child: AndroidButtonsExample()));
```

<script setup>
import Directory from '../.vitepress/theme/Directory.vue'
import { material } from '../.vitepress/catalog'
</script>

<Directory :groups="material" placeholder="搜索 android_ui 示例，例如 AndroidTable、输入" />
