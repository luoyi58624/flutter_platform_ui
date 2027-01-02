## 未发布

- **破坏性变更**：支持 `ModelValue` 的控件不再把非空 `value` 当作初值。使用 `value` 时由父级回传新值；只想设置初值并自动同步时，改用 `modelValue` 绑定可复用的 `ValueNotifier`，不需要手写 `onChanged`。[开关示例](docs/docs/core_widgets/base_widgets/switch.md)
- **破坏性变更**：`material2_ui` 改为 [android_ui](packages/android_ui/README.md)，入口改用 `package:android_ui/android_ui.dart`。例如 `M2Button` 改为 `AndroidButton`，`M2Components()` 改为 `AndroidComponents()`，默认仍为 M2。
- Android 组件支持 `AndroidComponents(version: .m3)`，可在[画廊](packages/android_ui/example/README.md)原地切换 Material 2 / 3。
- 新增 [ios_ui](packages/ios_ui/README.md)，通过 `IosComponents` 切换 iOS 18 / 26 外观，普通按钮使用公共 `Button`。
- **破坏性变更**：移除 `M2Scaffold`，改从 `package:core_widgets/base_widgets.dart` 导入 `Scaffold`。页面底色默认取 `Tokens.bgColor`，正文默认避让剩余安全区；需要自行处理时设置 `safeArea: false`。
- **破坏性变更**：移除 `EventConfig.delayTouchDown` 和 `delayTouchUp`。删除构造或 `copyWith` 中的这两个参数即可。可拖动的 `Scroll` 自动推迟子项的触摸按压反馈，轻点仍在松手时确认，滑选由 `TouchActionScope` 管理。[按压反馈](docs/docs/event/input.md#press)
- **破坏性变更**：`DivElement` 负责组件的样式、交互与继承。删除 `RenderDiv(style: …, event: …)`、`DivRenderObserver`、`DivStyleBinding`；手工渲染改用 `RenderDiv.resolved(frame)` 与 `applyStyle`，组件状态改从 `Div.of(context).element` 读取。[迁移示例](docs/plans/style-engin/migration.md)
- **破坏性变更**：`Divider` 直接继承 `Div`。`Divider.line()` 改为 `Divider()`，默认只绘制一条细线。需要原有留白时显式传入 `size: 24`。
- **破坏性变更**：移除独立的 `base_widgets` 包。基础版 `Button`、`Card` 等改从 `package:core_widgets/base_widgets.dart` 导入，组件名和 Material 入口不变。
- **破坏性变更**：`Editable`、`Input`、`Input.textarea` 和 `InputNumber` 的 `viewStyle` 改名为 `style`。自定义 `EditableState` 子类请同步更新 `style` getter，并将 `buildView` 改为 `buildDiv`。
- `Popup` 内核和过渡协议由 `cores.dart` 提供，基础组件和 Material 入口转导相同类型。`PopupBubble`、`OverlayTransition` 仍由基础组件层提供。
- **破坏性变更**：根工程更名为 `flutter_platform_ui`。应用改用 `material2_ui`；基础组件、视图和交互内核位于 `core_widgets`。
- **破坏性变更**：选区、滚动条和刷新器由核心 `ComponentProvider` 按子树注入，移除静态注册。Material 入口复用同一 `Scroll`，在 `WidgetsApp.builder` 中直接用 `ComponentProvider(components: const M2Components(), child: navigator!)` 安装预设。详见 [入口迁移](README.md#旧代码如何迁移)。
- 修复菜单行装饰后的子菜单定位，以及异步候选回填、页签与选择器回退项提交、时间取整和树的键盘导航。

## 0.0.1

* TODO: Describe initial release.
