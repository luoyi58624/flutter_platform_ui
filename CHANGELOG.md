## 未发布

- **破坏性变更**：`base_ui.dart` 专注核心能力。直接使用按钮组、输入、页签、选择器、对话框、表格、树等控件时，另行导入 `base_widgets.dart`。使用上层组件库的应用无需额外导入。
- `Components` 不再提供普通控件的外观和过渡构建器，封装层改用实例参数。`ComponentProvider.maybeOf` 可区分未安装预设与显式安装的中性预设。
- 修复菜单行装饰后的子菜单定位，以及异步候选回填、页签与选择器回退项提交、时间取整和树的键盘导航。

## 0.0.1

* TODO: Describe initial release.
