# base_ui

`base_ui` 为 Flutter 应用和上层组件库提供两套按职责划分的入口。两者可以同时导入，互不转导。

| 入口 | 使用者 | 内容 |
| --- | --- | --- |
| `package:base_ui/base_ui.dart` | 应用、组件库 | 视图、样式、事件、文本、编辑器、滚动、选区、弹层和菜单内核，以及 `Scaffold`、`Form`、`Progress` 等核心能力 |
| `package:base_ui/base_widgets.dart` | 控件封装层、直接使用无样式控件的应用 | 按钮与按钮组、表单控件、输入框、页签、选择器、顶栏与底栏、抽屉、对话框、表格、树和配套模型 |

## 封装一个控件

```dart
import 'package:base_ui/base_ui.dart';
import 'package:base_ui/base_widgets.dart' show Button;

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

默认外观由封装层通过实例的 `style`、`builder` 或装饰回调提供。保留基础控件的事件、焦点和语义，
不要再套一个接管点击的控件。上层入口只公开自己的实现，以及调用方确实需要的模型和公共分组，例如：

```dart
export 'package:base_ui/base_widgets.dart' show ButtonGroupItem, CheckboxGroup, RadioGroup, SelectOption, TabItem;
```

## 从原单一入口迁移

- 原来直接使用 `Button`、`Switch`、`Radio`、`Checkbox`、`Input`、`Dialog` 等控件的代码，保留核心导入，另行导入 `base_widgets.dart`。
- 使用上层组件库的应用只需核心和对应的品牌入口，无需导入基础控件或访问 `lib/src`。
- `Components` 只注入核心需要的配色、平台图标、菜单、选区工具条、放大镜、选区句柄和刷新器等能力。
  顶栏返回按钮改由 `AppBar.buildToolbar(backButtonBuilder: ...)` 提供，抽屉和标签使用实例样式，表单控件使用自身的 `builder`。
  `Dropdown` 和 `PopupMenu` 优先采用实例 `transition`，否则使用各自的 `defaultTransitionBuilder`。

其他说明：[表单](lib/src/cores/form/README.md) · [抽屉](lib/src/base_widgets/drawer/README.md) · [表格](lib/src/base_widgets/table/README.md) · [树](lib/src/base_widgets/tree/README.md)
