# flutter_platform_ui

Flutter 组件工作仓库。根工程只负责架构检查和跨包回归，不发布组件，也不再提供根 `lib/` 入口。

| 用途 | 导入 | 主要内容 |
| --- | --- | --- |
| 应用开发 | [`package:material2_ui/material2_ui.dart`](packages/material2_ui/README.md) | 成品入口、主题、平台图标、菜单过渡、四项选区反馈和刷新器 |
| 实现另一套设计 | [`package:base_widgets/base_widgets.dart`](packages/base_widgets/README.md) | Button、Card、Form、Input、Menu、PopupBubble、导航和数据控件 |
| 仅使用扩展 | [`package:core_widgets/extensions.dart`](packages/core_widgets/lib/extensions.dart) | 轴向、明暗、颜色、坐标、尺寸和样式扩展 |
| 自定义绘制和交互 | [`package:core_widgets/cores.dart`](packages/core_widgets/README.md) | Div、事件、Stack、Positioned、Scroll、Popup、Image、Editable 和选区协议 |
| 使用独立组件 | [`package:core_widgets/widgets.dart`](packages/core_widgets/README.md) | 包含内核和 ModelValue、Icon、PageView、Text、TouchAction |

```text
example → material2_ui → base_widgets → core_widgets
                 └────────────────→ core_widgets
```

## 应用入口

应用的 `pubspec.yaml` 只需指向 `packages/material2_ui`。见 [示例入口](example/lib/main.dart)。

```dart
import 'package:material2_ui/material2_ui.dart';

void main() {
  Material2Ui.install();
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

已有 Navigator/Overlay 的应用直接在页面使用 `DocsSelection`，无需再加浮层。只用内核时不必调用安装方法。
[自定义右键菜单与工具条](packages/core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)只需要 `context` 和 `state`。

## 旧代码如何迁移

- `Button` 和 `Card` 的无样式版本从 `package:base_widgets/base_widgets.dart` 导入，Core 不再导出它们。使用 Material 成品的应用无需修改导入。
- 基础组件依赖名改为 `base_widgets`，路径指向 `packages/base_widgets`，入口为 `package:base_widgets/base_widgets.dart`。根工程不提供兼容转导。应用使用成品入口；自建 UI 库按需同时导入 Core 和 Base 的公开入口。
- `Components`、`ComponentProvider` 不再参与构建。局部配色使用 `Div.style`；组件用实例参数提供图标、样式、过渡和 builder。
- `SelectionGlobalConfig` 只管理选区。普通菜单与下拉面板不是全局可变配置。应用可在安装后单独替换或关闭某个反馈。
- 测试探针集中在 [core_widgets/test/testing.dart](packages/core_widgets/test/testing.dart)，根工程的回归测试通过 [test/support/ui.dart](test/support/ui.dart) 使用。不要跨包导入 `lib/src`。

## 开发与验证

性能基准集中在 [packages/benchmarks](packages/benchmarks/README.md)，与普通回归测试分开运行。新增长耗时、堆内存、滚动对照或批量工作量测试时，请放到该包的 `test/src` 下，按被测模块归档。

各工程用相对 path 依赖，分别解析依赖。首次启动或移动目录后，在仓库根使用 PowerShell：

```powershell
foreach ($project in 'packages/core_widgets', 'packages/base_widgets', 'packages/material2_ui', 'example', '.') {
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

[架构与包边界](docs/plans/ui-packages/README.md) · [迁移记录](docs/plans/ui-packages/migration.md) · [表单](packages/base_widgets/lib/src/forms/form/README.md) · [表格](packages/base_widgets/lib/src/data/table/README.md) · [树](packages/base_widgets/lib/src/data/tree/README.md)
