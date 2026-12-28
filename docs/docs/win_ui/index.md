# Windows · 安装与入门

`win_ui` 提供 Windows 风格的表单、键盘菜单、文件视图和应用内窗口。只想使用按钮或输入框时，不必创建桌面、窗口管理器或任务栏。需要 Material 2 外观时请看 [material2_ui](../material2_ui/)。

## 1. 添加本地依赖

使用 **Flutter 3.50.0 或更高版本**，Dart SDK 需满足 `^3.14.3`。本页示例使用 `win_ui` 的 Windows 控件和 `core_widgets` 的基础组件，保留两者在 `packages/` 下的相对位置。

假设应用目录与 `packages/` 同级，把下面的配置合并进应用的 `pubspec.yaml`。如果应用在别处，按这个文件的位置调整 `path`。

```yaml
dependencies:
  flutter:
    sdk: flutter
  core_widgets:
    path: ../packages/core_widgets
  win_ui:
    path: ../packages/win_ui
```

在应用目录执行 `flutter pub get`。开发本仓库的工作区成员时，也可以在仓库根目录执行。

## 2. 运行第一个按钮

把下方源码完整复制到 `lib/main.dart`，执行 `flutter run`。先点两次按钮，文字应从「已点击 0 次」变成「已点击 2 次」。

示例从 `package:core_widgets/flutter_widgets.dart` 引入经过过滤的 Flutter 接口，从 `package:core_widgets/cores.dart` 按需引入 `Div`、`Text` 等组件。复制时保留这两个入口，避免引入同名的 Flutter 组件。

要同时试用多个控件，在仓库的 `packages/win_ui/example` 目录运行 `flutter run -d windows`，双击桌面的「Windows 控件」。按 Ctrl+F 搜索类名或中文名，按回车即可打开对应的演示窗口。

<flutter-preview name="winStart" expanded>

<<< @/../lib/examples/win_ui/start.dart

</flutter-preview>

`WinButton(primary: true)` 用于主要操作。`onTap` 接收点击详情，示例只用它触发计数。后面工具栏里的 `WinCommandButton` 使用不带参数的 `onPressed`，两种回调签名不同。

## 3. 接入已有应用

已有 `WidgetsApp` 的项目不需要再嵌套一个应用。把下面的设置合并到现有构造参数，保留原来的路由和 `home`。如果已有 `builder`，让原来的返回值成为 `ComponentProvider` 的子树。

```dart
builder: (_, navigator) => ComponentProvider(
  components: const WinComponents(),
  child: navigator!,
),
```

这里的 `navigator!` 要求应用已配置首页或路由。不要把它替换为某个按钮，否则弹层找不到 `Navigator` 或 `Overlay`。打开对话框时，使用页面内部的 `context`。

## 4. 切换 Windows 外观

在输入框中写几个字，点「切换外观」。观察按钮边框和开关的变化，输入内容应继续保留。

<flutter-preview name="winAppearance">

<<< @/../lib/examples/win_ui/appearance.dart

</flutter-preview>

`WinComponents()` 默认使用 Windows 10 平面风格。把 `win7` 设为 `true` 可切换至 Windows 7 Aero 风格。这是外观选项，不检测当前系统，也不表示支持在 Windows 7 上运行 Flutter。示例只替换局部预设，没有重建导航器或给输入框换键。

## 继续试用组件

其他页面的源码只包含示例组件。例如，把[按钮示例](./controls)的第一段源码保存为 `lib/buttons.dart`。保留本页的导入和 `WinStartExample`，在 `main.dart` 顶部追加下面的导入，替换原来的 `main()`：

```dart
import 'buttons.dart';

void main() => runApp(const WinStartExample(child: WinButtonsExample()));
```

- [按钮与设置](./controls)：长按调整份数、关闭消息，折叠一组备份选项。
- [输入、搜索与命令行](./input)：配置文件导出，输入关键词查看建议，用 Tab 补全文件名。
- [日历、时间与颜色](./pickers)：让月历和日期字段联动，再用色板选择或自定义颜色。
- [菜单与对话框](./menus)：为文件提供右键操作、重命名校验和多页属性窗口。
- [侧栏、页签与编辑器](./navigation)：收起侧栏，新建多篇笔记，在状态栏显示当前文档。
- [文件、表格与曲线](./data)：拖动分栏、沿路径返回、调整列宽，比较进度与历史值。
- [窗口与桌面](./desktop)：在任务栏恢复便笺，用磁贴和快捷操作搭建桌面面板。
