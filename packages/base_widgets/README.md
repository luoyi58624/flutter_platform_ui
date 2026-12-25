# base_widgets

独立的无品牌基础组件。无需组件 Provider 或全局样式注册，样式、图标、装饰、动画均在实例上提供。要使用 `Widget`、`Style` 等底层类型，可同时导入内核。

```dart
import 'package:base_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';

class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.onSave});

  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Button(
    style: const Style(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
    onTap: (_) => onSave(),
    child: '保存',
  );
}
```

单文件组件直接放在所属分类下，例如 `basic/divider.dart`。包含多个实现文件的组件保留独立目录，例如 `data/table/`。使用组件时统一从 `package:base_widgets/base_widgets.dart` 导入。

| 目录 | 职责 |
| --- | --- |
| `basic` | [Button](lib/src/basic/button.dart)、[Card](lib/src/basic/card.dart)、Divider、[Progress](lib/src/basic/progress.md)、Tag、Badge、Skeleton 等 |
| `forms` | [Form](lib/src/forms/form/README.md)、Input、Select、Picker、Slider、开关和选择组 |
| `overlays` | PopupBubble、OverlayTransition、Menu、ContextMenu、Dropdown、弹窗和通知 |
| `navigation` | Scaffold、AppBar、BottomTabBar、Tabs |
| `data` | ListTile、[Preview](lib/src/data/preview.md)、[Table](lib/src/data/table/README.md)、[Tree](lib/src/data/tree/README.md) |
| `foundation` | 布尔控件状态、选项和标签 |

`Button` 和 `Card` 都直接继承 `Div`，不预设品牌外观。按钮统一处理指针、键盘和读屏激活。卡片用 `semanticLabel` 命名区域，正文和内部控件保留各自的语义。省略 `selected` 表示普通区域，显式传入布尔值才声明选中状态。`disabled` 禁用交互但保留可读内容；`autofocus`、`focusNode` 和 `event` 沿用 Div 的行为，不自动添加按钮语义。

[ModelValue](../core_widgets/lib/src/widgets/model_value.dart) 和 [Popup](../core_widgets/lib/src/cores/popup/README.md) 由 Core 实现，Base 继续转导原有类型。表单绑定 `FormModelValueMixin` 仍由 Base 提供。

[Style 扩展](../core_widgets/lib/src/extensions/style.dart) 由 Core 提供，Base 继续转导 `withTapFade`、`withTapScale` 和 `withLoading` 所在的扩展。

气泡面板使用 `PopupBubble`，通知等服务使用独立的 `OverlayTransition`。

自定义菜单行使用 `Menu.itemBuilder` 装饰已有行，让基础层保留焦点、键盘处理和子菜单锚点。`desktop` 只控制该实例及其子菜单。普通弹层通过 `transition` 设置过渡；不传不附加品牌动画。

`MenuItem.shortcut` 使用由 Base 转导的 [Core Shortcut](../core_widgets/lib/src/foundation/shortcut/shortcut.dart)。菜单持焦时先匹配当前面板，再查父级；菜单栏可匹配整个命令树。设置菜单项不会注册应用级快捷键，菜单关闭后仍需生效的命令应由应用单独绑定。
