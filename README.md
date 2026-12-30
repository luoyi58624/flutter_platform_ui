# flutter_platform_ui

Flutter 组件工作仓库。组件和示例在各自目录内测试，性能基准在 `packages/benchmarks` 中独立运行。

| 用途 | 导入 | 主要内容 |
| --- | --- | --- |
| Android 组件（Material 2 / 3） | [`package:android_ui/android_ui.dart`](packages/android_ui/README.md) | AndroidComponents、AndroidButton、AndroidInput、表单、菜单、表格与树 |
| Windows 成品 | [`package:win_ui/win_ui.dart`](packages/win_ui/README.md) | WinComponents(win7: …)、桌面控件、菜单栏、下拉和右键级联 |
| iOS 成品 | [`package:ios_ui/ios_ui.dart`](packages/ios_ui/README.md) | CupertinoComponents、表单、日期滚轮、导航、设置列表、对话框和菜单，支持 iOS 18 和 26 |
| 基础组件 | [`package:core_widgets/base_widgets.dart`](packages/core_widgets/lib/src/base_widgets/README.md) | Button、Card、Form、Input、ContextMenu、PopupBubble、导航和数据控件 |
| 事件声明 | [`package:core_widgets/event.dart`](packages/core_widgets/lib/event.dart) | Event、EventConfig、KeyboardActivation 和回调类型 |
| 仅使用样式 | [`package:core_widgets/style.dart`](packages/core_widgets/lib/style.dart) | Div、选区、菜单、光标和基础组件的样式及构建接口 |
| 仅使用扩展 | [`package:core_widgets/extensions.dart`](packages/core_widgets/lib/extensions.dart) | 平台、轴向、明暗、颜色、坐标、尺寸和样式扩展 |
| 自定义绘制和交互 | [`package:core_widgets/cores.dart`](packages/core_widgets/README.md) | Div、EventEngin、事件详情、StopPropagation、ComponentProvider、Icon、Text、TouchAction、Stack、Positioned、Scroll、Popup、Image、Editable、Menu 和选区反馈 |
| 使用独立组件 | [`package:core_widgets/widgets.dart`](packages/core_widgets/README.md) | ModelValue、ModelValueMixin、ModelValueType、PageView |
| 焦点和快捷键 | [`package:core_widgets/foundation.dart`](packages/core_widgets/lib/foundation.dart) | FocusUtil、FocusReason、Shortcut、触觉反馈和视口边界 |
| Flutter 基础类型 | [`package:core_widgets/flutter_widgets.dart`](packages/core_widgets/lib/flutter_widgets.dart) | Widget、BuildContext、Color 等，过滤同名组件和绘制类型 |

每个入口只公开所属目录的 API。组件内部使用的样式、扩展和其他组件，需要在调用处按需导入。

## 应用入口

使用成品控件时，在 `WidgetsApp.builder` 的导航子树外放置 `ComponentProvider`，传入 `const AndroidComponents(version: .m3)`（默认 `.m2`）、`WinComponents(win7: useAero)` 或 `const CupertinoComponents(version: .ios26)`。页面布局直接使用 `package:core_widgets/base_widgets.dart` 中的 `Scaffold`，背景色跟随预设的 `Tokens.bgColor`。

- [Android 画廊](packages/android_ui/example/README.md)：34 个示例，支持原地切换 M2 / M3、深色、窄屏和 RTL。
- [Windows 桌面](packages/win_ui/example/README.md)：在同一个工作区试用开始菜单、设置、文件资源管理器和任务管理器。
- [基础组件封装边界](docs/plans/ui-packages/material2-base-audit.md)：各模块职责和迁移注意事项。

[示例](example/lib/main.dart) 直接演示 `base_widgets.dart` 中的基础组件，工作区依赖只有 [core_widgets](example/pubspec.yaml)。品牌组件使用独立名称，如 `AndroidButton`，不替代示例中的 `Button`。

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

void main() {
  runApp(WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => const ComponentProvider(
      components: Components(),
      child: OverlayHost(),
    ),
  ));
}

class OverlayHost extends StatelessWidget {
  const OverlayHost({super.key});

  @override
  Widget build(BuildContext context) => Overlay.wrap(
    child: const Center(child: DocsSelection(child: Text('选择这段文字'))),
  );
}
```

已有 Navigator/Overlay 的应用直接在页面使用 `DocsSelection`，无需再加浮层。`ComponentProvider` 提供组件预设、平台图标和根样式。
[自定义右键菜单与工具条](packages/core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)只需要 `context` 和 `state`。

## 旧代码如何迁移

- 移除 `pubspec.yaml` 中的 `base_widgets` 依赖，改为依赖 `core_widgets`（路径 `packages/core_widgets`）。基础组件统一从 `package:core_widgets/base_widgets.dart` 导入。
- 使用 `Div`、`Text`、`Scroll` 时直接导入 `cores.dart`，使用 `Style` 时导入 `style.dart`，使用 `Event` 时导入 `event.dart`。
- 继承 `SelectionStyle` 定制选区，在 `Components` 子类中覆写 `selectionStyle`，再通过 `ComponentProvider` 注入。最近的预设整份生效，构建器为 null 时只关闭对应功能。见[选区样式示例](packages/core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)。
- 内核的 `Components` 默认提供[平台滚动条和刷新器](packages/core_widgets/lib/src/cores/scroll/README.md#平台预设)，无需额外注入。传入 `onRefresh` 即可下拉刷新。单个列表的 `scrollbar`、`refresher` 优先于预设。
- 性能基准通过 [benchmarks/test/support/core.dart](packages/benchmarks/test/support/core.dart) 使用 [Core 测试探针](packages/core_widgets/test/testing.dart)，不直接导入其他包的 `lib/src`。

## 开发与验证

性能基准集中在 [packages/benchmarks](packages/benchmarks/README.md)，与普通回归测试分开运行。新增长耗时、堆内存、滚动对照或批量工作量测试时，请放到该包的 `test/src` 下，按被测模块归档。

根目录是 Dart Pub Workspace，包含文档、基础示例、基准、四个组件包和两个品牌示例。首次启动或移动目录后，在仓库根执行一次 `flutter pub get`。所有成员共享根目录的 `pubspec.lock` 和 `.dart_tool/package_config.json`，分析和测试仍可按包运行。

[文档包](docs/README.md) 依赖相邻仓库的 `../el/packages/el_docs`。在[示例文件](docs/lib/examples)中直接用 `@Preview` 声明预览。增删入口或修改注解后，在 `docs/` 执行 `dart run tool/previews.dart --write` 更新独立 Flutter 目录。

```powershell
flutter pub get
dart pub workspace list
cd packages/android_ui/example
flutter run -d windows  # 或 -d chrome
```

在仓库根使用 PowerShell 验证各包：

```powershell
foreach ($project in 'packages/core_widgets', 'example', 'packages/ios_ui', 'packages/android_ui', 'packages/android_ui/example', 'packages/win_ui', 'packages/win_ui/example') {
  Push-Location $project
  try {
    dart analyze .
    flutter test --no-pub
  } finally {
    Pop-Location
  }
}

# 性能测试单独串行执行，避免不同基准争抢 CPU。
Push-Location packages/benchmarks
try {
  dart analyze .
  flutter test --no-pub --concurrency=1 -r expanded
} finally {
  Pop-Location
}
```

[架构与包边界](docs/plans/ui-packages/README.md) · [迁移记录](docs/plans/ui-packages/migration.md) · [表单](packages/core_widgets/lib/src/base_widgets/forms/form/README.md) · [表格](packages/core_widgets/lib/src/base_widgets/data/table/README.md) · [树](packages/core_widgets/lib/src/base_widgets/data/tree/README.md)
