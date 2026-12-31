## 未发布

- `AndroidTabs` 支持与 `PageView` 共用 `PageDriver`，按内容取宽、滚动箭头、激活项居中和自定义指示条。M2 / M3 指示条连续跟随翻页，页签和底栏的悬停与按压使用相同的圆形范围。
- **破坏性变更**：包名改为 `android_ui`，组件统一使用 `Android` 前缀，例如 `AndroidButton`。在入口用 `AndroidComponents(version: .m2)` 选择外观。
- 新增 Material 3 浅色和深色预设。入口使用 `AndroidComponents(version: .m3)`，按钮、选择标记、输入框、菜单、导航栏和浮层复用同一套 Android 组件；默认仍为 M2。
- `withRipple()` 默认跟随 `AndroidComponents.version`，也可传 `version: .m2` 或 `version: .m3` 单独切换。M2 保留纯色扩散，M3 使用 Android 原生颗粒波纹的着色和时序。
- 新增 ComponentProvider 直接使用示例和带 34 个交互页面的独立画廊。顶栏可切换版本、亮暗和文字方向。
- 顶栏 AndroidMoreButton 支持直接传菜单数据；显式声明 selected 的叶子项改为行尾勾选框，普通命令不占勾选位。常规菜单最小宽度从 224 调整为 196。
- 恢复旧版文字和描边按钮的 25% 波纹。列表、菜单将旧版按压底色与波纹合为一圈，悬停时不重复加深。确认弹窗的按钮保留 48 高热区，默认可见高度为 36。
- AndroidSwitch 恢复 24×14 轨道、20 直径滑块和 250 毫秒切换动画；仅高对比度模式默认加描边。独立开关和整行开关横拖时，轨道、滑块及光晕同步变色，松手才提交。
- AndroidPopupMenu 退场缩短到 125 毫秒。命令重排列表时，菜单在原位置淡出，不再跟随行尾按钮跳动。
- 完善菜单、表单、选择器、加载反馈、RTL 和大字布局。
- **破坏性变更**：移除 `AndroidIconButton.expanded`。若图标控制折叠内容，在 `icon` 中用 `Div(semantics: .new(expanded: open), child: ...)` 声明展开状态。

## 0.0.1

- 提供 Material 2 入口、主题、菜单、刷新器和可选安装的四项选区反馈。
