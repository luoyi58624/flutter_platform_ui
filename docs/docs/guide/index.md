---
sidebar: false
prev: false
next:
  text: 浏览组件
  link: /components/
---

# 快速开始

只想先看看效果？直接[在线试用 Div](../div/)。下面把它放进你自己的 Flutter 应用。

## 选择依赖

| 目标 | 工作区包 |
| --- | --- |
| 文字、布局、样式、点击和拖动 | `core_widgets` |
| Material 2 成品组件 | `material2_ui` |
| Windows 桌面组件 | `win_ui` |

在仓库根执行 `flutter pub get`，工作区成员共享一份锁文件。已有应用在自己的 `pubspec.yaml` 中按需添加依赖。下面的相对路径假设应用和 `packages/` 同级，例如本仓库的 `example/`。

```yaml
dependencies:
  flutter:
    sdk: flutter
  core_widgets:
    path: ../packages/core_widgets
```

## 做一个能点击的按钮

把下面的代码放到 `lib/main.dart`，然后执行 `flutter run`。

```dart
import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xff087565),
    builder: (_, _) => Center(
      child: Div(
        style: const Style(
          padding: EdgeInsets.all(16),
          bgColor: Color(0xff087565),
          color: Color(0xffffffff),
          onTap: Style(opacity: 0.7),
        ),
        event: Event(onTap: (e) => debugPrint('点击位置：${e.localPosition}')),
        child: '点我',
      ),
    ),
  );
}
```

按住按钮，背景会变淡（`Style.onTap`）。松手后，调试控制台会打印你点的位置（`Event.onTap`）。

## 下一步

- [给文字加背景、调间距](../div/)
- [点击后更新数字](../div/interaction)
- [让自定义 RenderBox 响应点击](../event/)
