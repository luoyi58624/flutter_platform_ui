## 未发布

- **破坏性变更**：`ModelValue.value` 改为受控值。用户操作只通过 `onChanged` 请求修改，父级回传后生效，回传本身不触发回调。需要自动双向同步时改传 `modelValue`，两者都省略时仍由组件或表单管理。分组子项的业务标识 `value` 不变。
- `Tabs` 支持共享 `PageDriver`、激活项居中、标题对齐与指示条绘制。新挂载的 `PageView` 首次布局后会通知控制器监听者读取初始页码。
- **破坏性变更**：移除 `Button.inheritTheme`、`Button.expanded` 和 `Button.wrapSemantics` 的 `expanded` 参数。显式 `style` 已跳过按钮预设。展开状态由内容通过 `semantics: .new(expanded: open)` 声明，不再触发选中样式。
- `Button` 支持受控的 `selected`，同步驱动 `style.onSelected` 和读屏选中状态。普通按钮省略即可。
- `Button`、卡片、表单、列表、导航和浮层补齐简易默认外观。显式 `style` 整份替换对应位置的预设和默认样式；只需要按钮布局和交互时传 `style: const .new()`。
- `Radio`、`Checkbox` 支持用 `label` 显示可点击的文字。单选框、复选框、标签、开关和滑块提供简单默认外观，自定义 `builder` 仍完全接管绘制。
- 表格选择、半选、展开和排序标记以及下拉选择的勾选标记改用内置矢量图标，不再受正文字体、字号和基线影响。
- **破坏性变更**：移除 `Event.cursor`，鼠标光标统一配置在 `Style.cursor`，可继承并由状态样式覆盖。仅设置光标不会拦截无底色区域后方的点击；需要拦截时保留 `event: .new(behavior: .opaque)`。
- **破坏性变更**：移除 `StyleOptions` 的四个未生效选项：`repaintBoundary`、`filterQuality`、`transformHitTests`、`ignoreSemantics`。从构造函数和 `copyWith` 调用中删除这些参数即可，渲染行为不变。
- **破坏性变更**：仅保留 `RenderDiv.resolved`。`DivElement` 分别提供当前帧、目标、焦点和交互状态，不再从 RenderDiv 写入声明或挂接观察器。`ResolvedBox` 改为 final，直接构造不可变值。见[源码入口](lib/src/cores/div/element/README.md)。
- 手工盒通过 `applyStyle`、`updateContent`、`semantics` 更新；组件盒只能从声明更新。`isContentClipped` 替代内部正文访问，移除 `hasDefiniteHeight`，盒布局计数只供测试。
- 取消回调重新指定原 `Event` 时保留下次输入；一次主题切换的临时时间线停表后释放。纯变量传播不重启已开始的过渡。
- 固定宽高和纯色盒不再逐个扫描绘制效果。静态文字布局、绘制共享输入，单纯换色不重复调主排版器的 `layout`。
- 新增独立入口 `package:core_widgets/base_widgets.dart`，提供基础组件、表单、菜单和数据控件。`cores.dart` 和 `widgets.dart` 的公开范围不变。

## 0.0.1

- 拆出视图、滚动、编辑和中立选区协议，提供独立入口与测试探针。
