# flutter_platform_ui

Flutter 组件工作仓库。根工程只负责架构检查和跨包回归，不发布组件，也不再提供根 `lib/` 入口。

| 用途 | 导入 | 主要内容 |
| --- | --- | --- |
| Material 2 组件 | [`package:material2_ui/material2_ui.dart`](packages/material2_ui/README.md) | Material2Root、M2Components、按钮、卡片、菜单过渡、选区分享和打开链接等平台操作 |
| 实现另一套设计 | [`package:core_widgets/base_widgets.dart`](packages/core_widgets/lib/src/base_widgets/README.md) | Button、Card、Form、Input、ContextMenu、PopupBubble、导航和数据控件 |
| 仅使用样式 | [`package:core_widgets/style.dart`](packages/core_widgets/lib/style.dart) | Div、选区、菜单、光标和基础组件的样式及构建接口 |
| 仅使用扩展 | [`package:core_widgets/extensions.dart`](packages/core_widgets/lib/extensions.dart) | 平台、轴向、明暗、颜色、坐标、尺寸和样式扩展 |
| 自定义绘制和交互 | [`package:core_widgets/cores.dart`](packages/core_widgets/README.md) | ComponentProvider、Icon、Div、Text、TouchAction、事件、Stack、Positioned、Scroll、Popup、Image、Editable、Menu 和选区反馈 |
| 使用独立组件 | [`package:core_widgets/widgets.dart`](packages/core_widgets/README.md) | ModelValue、ModelValueMixin、ModelValueType、PageView |
| 焦点和快捷键 | [`package:core_widgets/foundation.dart`](packages/core_widgets/lib/foundation.dart) | FocusUtil、FocusReason、Shortcut、触觉反馈和视口边界 |
| Flutter 基础类型 | [`package:core_widgets/flutter_widgets.dart`](packages/core_widgets/lib/flutter_widgets.dart) | Widget、BuildContext、Color 等，过滤同名组件和绘制类型 |

每个入口只公开所属目录的 API。组件内部使用的样式、扩展和其他组件，需要在调用处按需导入。

## 应用入口

示例直接依赖 `packages/material2_ui` 和 `packages/core_widgets`。见 [依赖声明](example/pubspec.yaml) 和 [示例入口](example/lib/main.dart)。

```dart
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  runApp(WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => const Material2Root(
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

已有 Navigator/Overlay 的应用直接在页面使用 `DocsSelection`，无需再加浮层。`Material2Root` 默认提供 `M2Components`。也可直接用 `ComponentProvider(components: const M2Components(), child: app)` 安装组件、平台图标和根样式。
[自定义右键菜单与工具条](packages/core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)只需要 `context` 和 `state`。

## 旧代码如何迁移

- 移除 `pubspec.yaml` 中的 `base_widgets` 依赖，改为依赖 `core_widgets`（路径 `packages/core_widgets`）。基础组件统一从 `package:core_widgets/base_widgets.dart` 导入。
- `material2_ui.dart` 不再转导 `core_widgets`。使用 `Div`、`Text`、`Scroll` 时直接导入 `cores.dart`，使用 `Style` 时导入 `style.dart`。同时使用基础和 Material 的同名组件时，可通过 `as base` 区分。
- 删除启动时的 `Material2Ui.install()` 和 `SelectionGlobalConfig` 静态赋值。继承 `M2SelectionStyle` 定制选区，在 `M2Components` 子类中覆写 `selectionStyle` 返回该样式，再通过 `Material2Root(components: const AppComponents(), child: app)` 注入。最近的预设整份生效，构建器为 null 时只关闭对应功能。见[选区样式示例](packages/core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)。
- 内核的 `Components` 默认提供[平台滚动条和刷新器](packages/core_widgets/lib/src/cores/scroll/README.md#平台预设)，无需额外注入。传入 `onRefresh` 即可下拉刷新。单个列表的 `scrollbar`、`refresher` 优先于预设。
- 测试探针集中在 [core_widgets/test/testing.dart](packages/core_widgets/test/testing.dart)，根工程的回归测试通过 [test/support/ui.dart](test/support/ui.dart) 使用。不要跨包导入 `lib/src`。

## 开发与验证

性能基准集中在 [packages/benchmarks](packages/benchmarks/README.md)，与普通回归测试分开运行。新增长耗时、堆内存、滚动对照或批量工作量测试时，请放到该包的 `test/src` 下，按被测模块归档。

各工程用相对 path 依赖，分别解析依赖。首次启动或移动目录后，在仓库根使用 PowerShell：

```powershell
foreach ($project in 'packages/core_widgets', 'packages/material2_ui', 'example', '.') {
  Push-Location $project
  try {
    flutter pub get
    dart analyze .
    flutter test --no-pub
  } finally {
    Pop-Location
  }
}

# 性能测试单独串行执行，避免不同基准争抢 CPU。
Push-Location packages/benchmarks
try {
  flutter pub get
  dart analyze .
  flutter test --no-pub --concurrency=1 -r expanded
} finally {
  Pop-Location
}
```

[架构与包边界](docs/plans/ui-packages/README.md) · [迁移记录](docs/plans/ui-packages/migration.md) · [表单](packages/core_widgets/lib/src/base_widgets/forms/form/README.md) · [表格](packages/core_widgets/lib/src/base_widgets/data/table/README.md) · [树](packages/core_widgets/lib/src/base_widgets/data/tree/README.md)
