# base_widgets

从 `package:core_widgets/base_widgets.dart` 导入公共组件。在 `main` 中选定 `Components.instance`，用 `App` 挂载对应预设；不指定平台时使用基础实现。组件的 `createState()` 读取当前实现。运行中切换设计语言需要让目标子树重新创建 State，单纯重建不会替换已经挂载的 State。

以按钮为例：`ButtonState` 从最近的样式环境读取 `Tokens.button`，平台在 `super.buildDefaultStyle()` 上补充差异，最后合并实例的 `style`。只改文字颜色不会清掉尺寸和间距。局部预设用上层 `Div` 的 `Style.vars` 覆盖，平台专属字段放在对应的主题子类里，不作为公共组件参数。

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

普通按钮和图标按钮分目录管理：

- [Button](basic/button/button.dart) 通过 `Components.instance.createButtonState()` 创建状态，默认构造读取 `Tokens.button` 对应的 [ButtonThemeData](basic/button/theme.dart)。
- `Button.raw` 复用同一套点击、键盘、焦点和读屏逻辑，但不读取按钮预设，也不添加平台反馈或外层居中布局。它将 `style` 和 `child` 直接交给 `Div`，仍继承祖先的文字样式。点击范围和焦点提示由调用方决定，例如 `Button.raw(style: const .new(width: '100%', padding: .all(12)), onTap: (_) {}, child: '保存')`。需要内置加载指示器时用普通构造。
- [IconButton](basic/icon_button/icon_button.dart) 通过 `Components.instance.createIconButtonState()` 创建状态，使用 `Tokens.iconButton` 对应的 `IconButtonThemeData`，独立处理图标、热区和提示。

只负责行为且没有默认外观的组件无需空样式文件。上层仍统一从 `package:core_widgets/base_widgets.dart` 导入组件。

| 目录 | 职责 |
| --- | --- |
| `basic` | [Button](basic/button/button.dart)、[IconButton](basic/icon_button/icon_button.dart)、ButtonGroup、Option、[Card](basic/card/card.dart)、Divider、Tag、Badge、Skeleton 等 |
| `forms` | [Form](forms/form/README.md)、Input、Select、Picker、Slider、开关和选择组 |
| `overlays` | PopupBubble、OverlayTransition、MenuBar、ContextMenu、Dropdown、弹窗和通知 |
| `navigation` | Scaffold、AppBar、BottomTabBar、Tabs |
| `data` | ListTile、[Preview](data/preview.md)、[Table](data/table/README.md)、[Tree](data/tree/README.md) |

`Radio.toggle(label: '快递')`、`Checkbox.toggle(label: '礼品包装')` 和 `Tag.toggle(label: '加急')` 可以直接使用。独立复选框可用 `indeterminate: true` 显示半选。分组内用 `Radio(value: 1, label: '快递')`、`Checkbox(value: 'gift', label: '礼品包装')`，两者都必须传 `value`，`label` 只负责显示。分组的 `onChanged` 通知选择结果。未设置 `max` 的复选组可用 `Checkbox.indeterminate(items, label: '全选')` 按全部可选值自动切换全选和清空。

`Radio`、`Checkbox`、`Switch` 通过 `style` 设置整项的热区和文字，普通构造的 `builder` 只替换标记。若整项由调用方自绘，[Checkbox](forms/checkbox/checkbox.dart) 的组选项、独立布尔值、分组全选分别用 `Checkbox.raw`、`Checkbox.rawToggle` 和 `Checkbox.rawIndeterminate`。三者都要求提供 `builder`（半选时收到 null），保留标签热区、焦点与读屏，不附加平台间距或反馈。

[Slider](forms/slider/slider.dart) 默认绘制轨道和端点。自绘用 `Slider<double>.raw` 或 `Slider<List<double>>.rawRange`，直接传入返回 `SliderStyle` 的 `builder`。它们不读取 `Tokens.slider` 或自动展示刻度文字，仍处理吸附、方向、键盘和读屏。只需要交互时使用 `builder: (_, _) => const .new()`；要保留主题尺寸和动效时，在普通构造中使用 `SliderThemeData.builder`。

`Button` 和 `IconButton` 分别在自己的 State 内构建 `Div`，指针、键盘和读屏共用同一个激活动作。`CardState` 在内部构建 `Div`，整卡点击由 `event.onTap` 处理。用 `semanticLabel` 命名区域，正文和内部控件保留各自的语义。省略 `selected` 表示普通区域，显式传入布尔值才声明选中状态。`disabled` 禁用交互但保留可读内容；`autofocus`、`focusNode` 和 `event` 沿用 Div 的行为，不自动添加按钮语义。

[ModelValue](../widgets/model_value.dart) 从 `widgets.dart` 导入，[Popup](../cores/popup/README.md) 和 [Progress](../cores/progress/README.md) 从 `cores.dart` 导入。表单绑定 `FormModelValueMixin` 由 `base_widgets.dart` 提供。

使用 `withTapFade`、`withTapScale` 或 `withLoading` 时导入 [extensions.dart](../../extensions.dart)。

气泡面板使用 `PopupBubble`，通知等服务使用独立的 `OverlayTransition`。

从 `cores.dart` 导入 [Menu 和 MenuItem](data/menu/index.dart)。`MenuState.desktop` 选择桌面级联或移动滑选行为，菜单项的外观通过 `MenuItem.style` 设置。键盘导航、焦点和子菜单定位由组件统一处理。

`MenuItem.shortcut` 使用 `foundation.dart` 的 [Shortcut](../foundation/shortcut/shortcut.dart)。菜单持焦时先匹配当前面板，再查父级；菜单栏可匹配整个命令树。设置菜单项不会注册应用级快捷键，菜单关闭后仍需生效的命令应由应用单独绑定。
