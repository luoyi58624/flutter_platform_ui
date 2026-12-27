---
sidebar: false
prev: false
next:
  text: 浏览组件
  link: /components/
---

# 快速开始

想直接用成品组件？从 [Material 2](../material2_ui/) 或 [Windows](../win_ui/) 的安装页开始。想从零绘制和处理点击？可以[在线试用 Div](../div/)，再按下方步骤把它放进自己的应用。

## 选择依赖

| 目标 | 工作区包 |
| --- | --- |
| 文字、布局、样式、点击、拖动和滚动 | `core_widgets` |
| Material 2 成品组件 | [material2_ui · 安装与示例](../material2_ui/) |
| Windows 桌面组件 | [win_ui · 安装与示例](../win_ui/) |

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
import 'package:core_widgets/flutter_widgets.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const .new(0xff087565),
    builder: (_, _) => Center(
      child: Div(
        style: const .new(
          padding: .all(16),
          bgColor: .new(0xff087565),
          color: .new(0xffffffff),
          onTap: .new(opacity: 0.7),
        ),
        event: .new(onTap: (e) => debugPrint('点击位置：${e.localPosition}')),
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
- [滚动一组内容](../scroll/) · [按需显示十万行](../scroll/virtual)
