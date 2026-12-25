## 未发布

- **破坏性变更**：`Divider` 直接继承 `Div`。`Divider.line()` 改为 `Divider()`，默认只绘制一条细线。需要原有留白时显式传入 `size: 24`。
- **破坏性变更**：基础版 `Button` 和 `Card` 从 `core_widgets` 迁回 `base_widgets`。原先从 Core 导入这两个组件的代码请改用 `package:base_widgets/base_widgets.dart`，Material 入口不变。
- **破坏性变更**：基础组件包改名为 `base_widgets`，入口为 `package:base_widgets/base_widgets.dart`。单文件组件直接放在所属分类下，公开组件名不变。
- **破坏性变更**：`Editable`、`Input`、`Input.textarea` 和 `InputNumber` 的 `viewStyle` 改名为 `style`。自定义 `EditableState` 子类请同步更新 `style` getter，并将 `buildView` 改为 `buildDiv`。
- `Popup` 内核和过渡协议迁入 `core_widgets`，原有 Base 和 Material 导入保持兼容。`PopupBubble`、`OverlayTransition` 仍由 Base 提供。
- **破坏性变更**：根工程更名为 `flutter_platform_ui`。应用改用 `material2_ui`；原子控件位于 `base_widgets`，视图和交互内核位于 `core_widgets`。
- 移除组件及外观 Provider。选区通过 `SelectionGlobalConfig` 定制，成品默认实现由 `Material2Ui.install()` 安装。详见 [入口迁移](README.md#旧代码如何迁移)。
- 修复菜单行装饰后的子菜单定位，以及异步候选回填、页签与选择器回退项提交、时间取整和树的键盘导航。

## 0.0.1

* TODO: Describe initial release.
