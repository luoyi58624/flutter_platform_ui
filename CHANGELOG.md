## 未发布

- `Popup` 内核和过渡协议迁入 `core_widgets`，原有 Base 和 Material 导入保持兼容。`PopupBubble`、`OverlayTransition` 仍由 Base 提供。
- **破坏性变更**：根工程更名为 `flutter_platform_ui`。应用改用 `material2_ui`；原子控件位于 `base_ui`，视图和交互内核位于 `core_widgets`。
- 移除组件及外观 Provider。选区通过 `SelectionGlobalConfig` 定制，成品默认实现由 `Material2Ui.install()` 安装。详见 [入口迁移](README.md#旧代码如何迁移)。
- 修复菜单行装饰后的子菜单定位，以及异步候选回填、页签与选择器回退项提交、时间取整和树的键盘导航。

## 0.0.1

* TODO: Describe initial release.
