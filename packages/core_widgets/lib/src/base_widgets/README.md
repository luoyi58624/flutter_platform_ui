# base_widgets

独立的无品牌基础组件。无需组件 Provider 或全局样式注册，直接使用就有简单外观。基础组件、Flutter 类型和样式分别导入。

同一位置的外观只选一份：实例样式优先，其次是已有的上层预设，最后才用内置默认值。传入 `style: const .new()` 即可去掉这一位置的外观，不需要逐个清除背景、内边距和交互色。布局、焦点和读屏行为独立于外观；多部件控件的外框、选项等分别设置。

```dart
import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/flutter_widgets.dart';

class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.onSave});

  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Button(
    onTap: (_) => onSave(),
    child: '保存',
  );
}
```

## 目录与样式

有默认外观的组件按目录管理，例如 [basic/button/](basic/button/)：

- [button.dart](basic/button/button.dart) 负责声明、布局和交互，通过 `part 'style.dart';` 接入外观。
- [style.dart](basic/button/style.dart) 以 `part of 'button.dart';` 开头。默认样式、状态反馈和配色计算均为库私有成员，不单独导入或导出。同目录有多组外观时用 `组件名_style.dart` 区分。

只负责行为且没有默认外观的组件无需空样式文件。上层仍统一从 `package:core_widgets/base_widgets.dart` 导入组件。

| 目录 | 职责 |
| --- | --- |
| `basic` | [Button](basic/button/button.dart)、[Card](basic/card/card.dart)、Divider、Tag、Badge、Skeleton 等 |
| `forms` | [Form](forms/form/README.md)、Input、Select、Picker、Slider、开关和选择组 |
| `overlays` | PopupBubble、OverlayTransition、MenuBar、ContextMenu、Dropdown、弹窗和通知 |
| `navigation` | Scaffold、AppBar、BottomTabBar、Tabs |
| `data` | ListTile、[Preview](data/preview.md)、[Table](data/table/README.md)、[Tree](data/tree/README.md) |
| `foundation` | 布尔控件状态、选项和标签 |

`Radio(label: '快递')`、`Checkbox(label: '礼品包装')` 和 `Tag.toggle(label: '加急')` 可以直接使用。单选框和复选框的文字与标记共用同一个点击和键盘入口；`indeterminate: true` 将复选框显示为半选。

`Radio`、`Checkbox`、`Switch` 只传样式、不传标签或构建器时仍只画样式本身。组件库用 `builder` 替换标记时不会叠加默认外观。`Slider` 默认绘制轨道和端点，若只需保留交互，可传 `builder: (_, _) => const .new()`。

`Button` 和 `Card` 都直接继承 `Div`，不预设品牌外观。按钮统一处理指针、键盘和读屏激活。卡片用 `semanticLabel` 命名区域，正文和内部控件保留各自的语义。省略 `selected` 表示普通区域，显式传入布尔值才声明选中状态。`disabled` 禁用交互但保留可读内容；`autofocus`、`focusNode` 和 `event` 沿用 Div 的行为，不自动添加按钮语义。

[ModelValue](../widgets/model_value.dart) 从 `widgets.dart` 导入，[Popup](../cores/popup/README.md) 和 [Progress](../cores/progress/README.md) 从 `cores.dart` 导入。表单绑定 `FormModelValueMixin` 由 `base_widgets.dart` 提供。

使用 `withTapFade`、`withTapScale` 或 `withLoading` 时导入 [extensions.dart](../../extensions.dart)。

气泡面板使用 `PopupBubble`，通知等服务使用独立的 `OverlayTransition`。

从 `cores.dart` 导入 [Menu 和 MenuItem](../cores/menu/index.dart)。自定义菜单行使用 `Menu.itemBuilder` 装饰已有行，让菜单保留焦点、键盘处理和子菜单锚点。`desktop` 只控制该实例及其子菜单。普通弹层通过 `transition` 设置过渡；不传不附加品牌动画。

`MenuItem.shortcut` 使用 `foundation.dart` 的 [Shortcut](../foundation/shortcut/shortcut.dart)。菜单持焦时先匹配当前面板，再查父级；菜单栏可匹配整个命令树。设置菜单项不会注册应用级快捷键，菜单关闭后仍需生效的命令应由应用单独绑定。
