# Material 2 · 安装与入门

`material2_ui` 提供 Material 2 风格的按钮、表单、导航和弹层。先运行下面的计数器，后续示例都可以放进它的 `child`。如果要做 Windows 风格的桌面应用，请转到 [win_ui](../win_ui/)。

## 1. 添加本地依赖

使用 **Flutter 3.50.0 或更高版本**，Dart SDK 需满足 `^3.14.3`。`material2_ui` 是仓库内的本地包，保留它和 `core_widgets` 在 `packages/` 下的相对位置。应用只需直接依赖 `material2_ui`。

假设应用目录与 `packages/` 同级，把下面的配置合并进应用的 `pubspec.yaml`。如果应用在别处，按这个文件的位置调整 `path`。不要重复添加顶层 `flutter:`；其中的 `uses-material-design` 用来打包图标字体。

```yaml
dependencies:
  flutter:
    sdk: flutter
  material2_ui:
    path: ../packages/material2_ui

flutter:
  uses-material-design: true
```

在应用目录执行 `flutter pub get`。开发本仓库的工作区成员时，也可以在仓库根目录执行。

## 2. 运行第一个按钮

把下方源码完整复制到 `lib/main.dart`，执行 `flutter run`。先点两次按钮，文字应从「已点击 0 次」变成「已点击 2 次」。

<flutter-preview name="m2Start" expanded>

<<< @/../lib/examples/material2_ui/start.dart

</flutter-preview>

`M2Button` 的 `type: .primary` 使用主色；`onTap` 会收到点击详情，这里只用 `setState` 更新计数。`M2Components.localizationsDelegates` 提供日期、时间等组件需要的本地化资源。已有多语言配置时合并委托和语言列表，保留应用支持的其他语言。

## 3. 接入已有应用

已有 `WidgetsApp` 的项目不需要再嵌套一个应用。把下面的设置合并到现有构造参数，保留原来的路由和 `home`。如果已有 `builder`，让原来的返回值成为 `ComponentProvider` 的子树。

```dart
supportedLocales: const [.new('zh', 'CN')],
localizationsDelegates: M2Components.localizationsDelegates,
builder: (_, navigator) => ComponentProvider(
  components: const M2Components(),
  child: navigator!,
),
```

这里的 `navigator!` 要求应用已配置首页或路由。不要把它替换为某个按钮，否则弹层找不到 `Navigator` 或 `Overlay`。打开对话框时，使用页面内部的 `context`。

如果还要统一设置根样式，可以用 `Material2Root(child: navigator!)` 代替上面的 `ComponentProvider`。它优先采用显式传入的 `components`，其次沿用外层预设，最外层默认使用 `M2Components`。根样式按 `components.style → theme → style` 的顺序合并。

## 继续试用组件

其他页面的源码只包含示例组件。例如，把[按钮示例](./basics)的第一段源码保存为 `lib/buttons.dart`。保留本页的导入和 `M2StartExample`，在 `main.dart` 顶部追加下面的导入，替换原来的 `main()`：

```dart
import 'buttons.dart';

void main() => runApp(const M2StartExample(child: M2ButtonsExample()));
```

- [按钮、卡片与列表](./basics)：选择份数，加入清单；用整行开关和独立操作做通知设置。
- [表单与选项](./forms)：校验报名信息，限制人数，用单选、复选框和标签筛选。
- [下拉选择、日期与时间](./pickers)：搜索城市、选择交通方式、联动省市，预约到店时间。
- [进度、表格与树](./data)：用滑块控制进度，勾选和排序文件，展开目录。
- [页面布局与导航](./navigation)：组合顶栏和底栏，在页签之间保留编辑内容。
- [菜单与工具栏](./menus)：从菜单栏、更多按钮和右键执行同一命令，定制下拉面板。
- [提示、对话框与抽屉](./feedback)：保存后短暂提示，归档后允许撤销，移动前请求确认。
