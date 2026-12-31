# 相似名称不代表同一个组件：四个包，56 组对照

[边界与决定](00-scope.md) · [逐个构造签名索引](01-inventory.md) · [Button 调用方](03-button-uses.md) · [迁移前的验证](04-migration.md)

**覆盖范围**：按定义归属，上一页统计的 286 个公开 Widget 类在下方各出现一次。额外附上 32 个参与比较的别名、静态入口、路由或控制器，避免只看 Widget 漏判。按用途放在一起**不等于**它们互为替代，也不意味着要给每组加工厂。未列某个品牌，只表示本组没列它的公开入口，不表示该端缺失基础能力。

**证据强度**：由解析后的继承、构造签名、默认值、直接构建关系和重点方法源码对照得出。点名称看定义。没有逐行人工读完所有私有实现，也没有逐项在设备上运行。“验证”是改到该处之前要做的事，不是已通过的测试。数据基线同[清单](01-inventory.md)。

## 为什么不能按名称批量迁移

1. **别名也可能有大量品牌代码。** 看 [AndroidSlider 的别名与轨道构建](../../../../packages/android_ui/lib/src/components/form/slider/index.dart#L12) 和 [每个滑块端点各自的提示浮层](../../../../packages/android_ui/lib/src/components/form/slider/index.dart#L65)。品牌提供画法，不必再建一份滑动状态。反过来，Windows 和 iOS 即便都构造基础滑块，调用的单位也不同。
2. **同一个基础控件，交互时序可以相反。** [Windows 树](../../../../packages/win_ui/lib/src/components/data/tree/index.dart#L46)、[Windows 表格](../../../../packages/win_ui/lib/src/components/data/details/index.dart#L97) 都显式启用 immediateTap。Android 树点击展开的默认值也不同于 Base。只迁移颜色而丢失这两个属性，会改变操作结果。
3. **同样是把 Button 传出，回调里做的事不同。** [AndroidTag](../../../../packages/android_ui/lib/src/components/data/tag/index.dart#L14) 给接收者挂波纹，需要真的 Div；[AndroidTable](../../../../packages/android_ui/lib/src/components/data/table/index.dart#L14) 读参数再生成 AndroidIconButton。要逐一核对回调体，不能全局搜索替换。见[旧类型依赖](03-button-uses.md)。

## 按用途查找

- [应用入口、基本交互与内容](#应用入口基本交互与内容)
- [表单与选择](#表单与选择)
- [数据展示和操作](#数据展示和操作)
- [页面、导航和窗口](#页面导航和窗口)
- [菜单、浮层与反馈](#菜单浮层与反馈)
- [滚动、虚拟化与选区](#滚动虚拟化与选区)

## 应用入口、基本交互与内容

### 1. 应用入口

Base / Core：[App](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L41)、[ComponentProvider](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L12)、[ThemeModeProvider](../../../../packages/core_widgets/lib/src/cores/div/style/theme_mode.dart#L12)、[BreakpointProvider](../../../../packages/core_widgets/lib/src/cores/div/style/breakpoint.dart#L8)；iOS：[CupertinoApp](../../../../packages/ios_ui/lib/src/app/app.dart#L8)、[CupertinoTheme](../../../../packages/ios_ui/lib/src/app/theme.dart#L145)；Windows：[WinFluent](../../../../packages/win_ui/lib/src/app/index.dart#L47)。

- **现状**：Core 的 App 合并根样式，不等于安装局部 ComponentProvider。CupertinoApp 有 router 入口，CupertinoTheme 内部仍创建 Provider；WinFluent 是局部 InheritedTheme，不是应用壳。[六组实际挂载](05-probe.md)中，只设全局实例时，两个版本的现有 CupertinoButton 都报缺少局部预设，AndroidButton 与 WinButton 则能挂载。
- **验证**：不把三者强行统一成换肤开关。分别测只有全局实例、原品牌画廊、局部深浅色。

### 2. 渲染与叠放

Base / Core：[Div](../../../../packages/core_widgets/lib/src/cores/div/div.dart#L22)、[Stack](../../../../packages/core_widgets/lib/src/cores/stack/stack.dart#L30)、[Positioned](../../../../packages/core_widgets/lib/src/cores/stack/positioned.dart#L7)、[Transition](../../../../packages/core_widgets/lib/src/cores/div/transition.dart#L14)。

- **现状**：Div 是 RenderObjectWidget，Positioned 是父数据节点。新的 Button 是声明节点，不能继续冒充二者之一。
- **验证**：检查直接依赖 RenderDiv、坐标、命中和父数据的调用，绝不改 Core 渲染协议来适配 Button。

### 3. 绑定与隔离

Base / Core：[ModelValue](../../../../packages/core_widgets/lib/src/widgets/model_value.dart#L39)、[StopPropagation](../../../../packages/core_widgets/lib/src/cores/div/stop_propagation.dart#L9)、[KeepFocusScope](../../../../packages/core_widgets/lib/src/cores/div/focus/keep_focus.dart#L9)、[TouchActionScope](../../../../packages/core_widgets/lib/src/cores/touch_action.dart#L27)、[TouchAction](../../../../packages/core_widgets/lib/src/cores/touch_action.dart#L67)。

- **现状**：值绑定、停止冒泡、焦点保持和跟手命中分别解决不同问题。ActionSheet、滑选、输入前后缀已依赖这些边界。
- **验证**：先验证嵌套操作不会触发父项，也不能把每个 TouchAction 换成一个 Button。

### 4. 文字

Base / Core：[Text](../../../../packages/core_widgets/lib/src/cores/text.dart#L14)；iOS：[CupertinoLabel](../../../../packages/ios_ui/lib/src/components/basic/content/index.dart#L11)、[CupertinoContentUnavailableView](../../../../packages/ios_ui/lib/src/components/basic/content/index.dart#L64)；Windows：[WinTextBlock](../../../../packages/win_ui/lib/src/components/basic/text_block/index.dart#L10)。

- **现状**：Text 是 Div 子类；iOS 有语义排版标签和无内容视图；WinTextBlock 可接 SelectionController，内部有文档选择路径。
- **验证**：不能把所有 child 强制转成 String；确认读屏不重复、文字仍可按控件要求选中。

### 5. 图标和图片

Base / Core：[Icon](../../../../packages/core_widgets/lib/src/cores/icon/icon.dart#L22)、[Image](../../../../packages/core_widgets/lib/src/cores/image/index.dart#L42)；Windows：[WinIcon](../../../../packages/win_ui/lib/src/components/basic/symbol/index.dart#L129)、[WinStockIcon](../../../../packages/win_ui/lib/src/components/basic/stock/index.dart#L44)、[WinKeycap](../../../../packages/win_ui/lib/src/components/basic/keycap/index.dart#L13)。

- **现状**：Icon 有普通、iconify 和 svg 入口；Android 还导出平台图标集。Windows 有系统图标、符号和键帽，键帽本身存在显式 WinButton 路径。
- **验证**：保留图标着色、无文字按钮的 label、资源加载和键帽的按压行为，别按 child 类型误认按钮。

### 6. 普通按钮

Base / Core：[Button](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L73)；Android：[AndroidButton](../../../../packages/android_ui/lib/src/components/basic/button/index.dart#L11)；iOS：[CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16)；Windows：[WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13)。

- **现状**：Android 有 type、variant、loading、minTapHeight，iOS 有 filled，Windows 有 primary；原三端都向内构造基础 Button。
- **验证**：只有这一行是本次拟迁移对象。见调用清单和详细签名；先消除递归再启用品牌分派。

### 7. 图标与更多操作

Android：[AndroidIconButton](../../../../packages/android_ui/lib/src/components/basic/icon_button/index.dart#L11)、[AndroidMoreButton](../../../../packages/android_ui/lib/src/components/basic/more_button/index.dart#L20)；Windows：[WinMenuButton](../../../../packages/win_ui/lib/src/components/basic/menu_button/index.dart#L11)、[WinDropDownButton](../../../../packages/win_ui/lib/src/components/basic/action_button/index.dart#L102)、[WinSplitButton](../../../../packages/win_ui/lib/src/components/basic/action_button/index.dart#L128)、[WinToggleSplitButton](../../../../packages/win_ui/lib/src/components/basic/action_button/index.dart#L150)。

- **现状**：AndroidIconButton 直接装饰基础热区；更多操作涉及 PopupMenu。Windows 的 split 分离主操作和下拉，toggle split 还有选中行为。
- **验证**：不要让菜单按钮、下拉箭头和主操作共用一次激活。验证左右命中、键盘打开、Escape 和焦点恢复。

### 8. 命令与连续触发

Windows：[WinCommandButton](../../../../packages/win_ui/lib/src/components/basic/command/index.dart#L37)、[WinCommandLink](../../../../packages/win_ui/lib/src/components/basic/command/index.dart#L109)、[WinRepeatButton](../../../../packages/win_ui/lib/src/components/basic/repeat_button/index.dart#L11)、[WinToggleButton](../../../../packages/win_ui/lib/src/components/basic/action_button/index.dart#L16)、[WinHyperlink](../../../../packages/win_ui/lib/src/components/basic/hyperlink/index.dart#L9)。

- **现状**：命令按钮、超链接、切换按钮取用 wrapEvent；CommandLink 组合标题与 note；RepeatButton 复用显式 WinButton。
- **验证**：轻点、长按连续执行、取消、禁用、焦点丢失应分开测试。不能给普通 Button 默认增加重复触发。

### 9. 分组与分段

Base / Core：[ButtonGroup](../../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/button_group.dart#L50)；Android：[AndroidButtonGroup](../../../../packages/android_ui/lib/src/components/basic/button_group/index.dart#L14)；iOS：[CupertinoSegmentedControl](../../../../packages/ios_ui/lib/src/components/form/segmented_control/index.dart#L14)；Windows：[WinSelectorBar](../../../../packages/win_ui/lib/src/components/form/toggle/radio_buttons.dart#L41)。

- **现状**：Base 有命令、单选、多选三种构造；Android 继承并画共享边，iOS 组合单选组和跟手选择。SelectorBar 是专用选择入口，不能仅凭外形认定与多选组等价。
- **验证**：测试方向键只移焦、回车激活、限选、连续边框与滑过抬起；不能拆成 N 个独立成品按钮。

### 10. 卡片

Base / Core：[Card](../../../../packages/core_widgets/lib/src/base_widgets/basic/card/card.dart#L8)；Android：[AndroidCard](../../../../packages/android_ui/lib/src/components/basic/card/index.dart#L10)。

- **现状**：Card 自己继承 Div；AndroidCard 有独立加载、选中与热区路径，复用静态事件/语义帮助方法及自身波纹。
- **验证**：Button 改型不表示 Card 要改型。检验卡片内次操作只执行一次，保留静态辅助函数。

### 11. 边框和分组

Base / Core：[Divider](../../../../packages/core_widgets/lib/src/base_widgets/basic/divider/divider.dart#L8)、[GroupBox](../../../../packages/core_widgets/lib/src/base_widgets/basic/group_box/group_box.dart#L37)；Android：[AndroidDivider](../../../../packages/android_ui/lib/src/components/basic/divider/index.dart#L9)、[AndroidGroupBox](../../../../packages/android_ui/lib/src/components/desktop/group_box/index.dart#L8)；iOS：[CupertinoDivider](../../../../packages/ios_ui/lib/src/components/basic/accessories/index.dart#L72)；Windows：[WinGroupBox](../../../../packages/win_ui/lib/src/components/basic/group_box/index.dart#L13)。

- **现状**：分隔线没有按钮激活；GroupBox 组织一组内容。Android 有独立样式入口，Windows 还受桌面外观影响。
- **验证**：标题基线、相邻线、RTL、缩放分别检查；不能靠 Button 主题推导所有边框。

### 12. 装饰与空态

Base / Core：[Badge](../../../../packages/core_widgets/lib/src/base_widgets/basic/badge/badge.dart#L8)、[Skeleton](../../../../packages/core_widgets/lib/src/base_widgets/basic/skeleton/skeleton.dart#L8)、[Watermark](../../../../packages/core_widgets/lib/src/base_widgets/basic/watermark/watermark.dart#L10)、[LoadingWidget](../../../../packages/core_widgets/lib/src/base_widgets/basic/loading.dart#L16)；iOS：[CupertinoBadge](../../../../packages/ios_ui/lib/src/components/basic/accessories/index.dart#L8)；Windows：[WinBadge](../../../../packages/win_ui/lib/src/components/data/person_picture/index.dart#L10)、[WinPersonPicture](../../../../packages/win_ui/lib/src/components/data/person_picture/index.dart#L37)。

- **现状**：角标、骨架、水印、加载占位不是四种按钮。iOS 和 Windows 都可复用基础 Badge，人物图片不是徽标的同义词。
- **验证**：装饰不抢点击或焦点，变化不挤动按钮。通用 loading 不因为有 LoadingWidget 就升格为必选 Button 属性。

## 表单与选择

### 13. 表单模型

Base / Core：[Form](../../../../packages/core_widgets/lib/src/base_widgets/forms/form/form.dart#L38)、[FormItem](../../../../packages/core_widgets/lib/src/base_widgets/forms/form/item.dart#L30)；Android：[AndroidForm](../../../../packages/android_ui/lib/src/components/form/form/index.dart#L7)、[AndroidFormItem](../../../../packages/android_ui/lib/src/components/form/form_item/index.dart#L10)；iOS：[CupertinoForm](../../../../packages/ios_ui/lib/src/components/form/form/index.dart#L13)、[CupertinoFormSection](../../../../packages/ios_ui/lib/src/components/form/form/index.dart#L47)、[CupertinoFormRow](../../../../packages/ios_ui/lib/src/components/form/form/index.dart#L75)、[CupertinoTextFormFieldRow](../../../../packages/ios_ui/lib/src/components/form/form/index.dart#L159)。

- **现状**：AndroidForm 是别名，AndroidFormItem 组合 Base；CupertinoForm 继承 Base，分区、行、输入行处理呈现。Form 接收 Map 模型和规则。
- **验证**：保留 prop 到模型的路径、校验触发、错误占位与提交时机。不能为了改按钮就复制 FormState。

### 14. 复选

Base / Core：[Checkbox](../../../../packages/core_widgets/lib/src/base_widgets/forms/checkbox/checkbox.dart#L16)、[CheckboxGroup](../../../../packages/core_widgets/lib/src/base_widgets/forms/checkbox/checkbox_group.dart#L7)；Android：[AndroidCheckbox](../../../../packages/android_ui/lib/src/components/form/checkbox/index.dart#L13)、[AndroidCheckboxGroup](../../../../packages/android_ui/lib/src/components/form/checkbox_group/index.dart#L7)；iOS：[CupertinoCheckbox](../../../../packages/ios_ui/lib/src/components/form/choice/index.dart#L27)、[CupertinoCheckboxGroup](../../../../packages/ios_ui/lib/src/components/form/choice/index.dart#L91)；Windows：[WinCheckbox](../../../../packages/win_ui/lib/src/components/form/toggle/index.dart#L17)。

- **现状**：Base 单项是 bool，组是 `List<T>` 并可限选。Android 默认选项和 toggle 入口不同，组为别名；iOS 组接收 items 而非业务自己拼 child；Windows 单项组合 Base。
- **验证**：核对半选、到达 min/max、禁用、标签热区、一次变更。半选不是第三个普通 Button.selected 状态。

### 15. 单选

Base / Core：[Radio](../../../../packages/core_widgets/lib/src/base_widgets/forms/radio/radio.dart#L13)、[RadioGroup](../../../../packages/core_widgets/lib/src/base_widgets/forms/radio/radio_group.dart#L9)；Android：[AndroidRadio](../../../../packages/android_ui/lib/src/components/form/radio/index.dart#L14)、[AndroidRadioGroup](../../../../packages/android_ui/lib/src/components/form/radio_group/index.dart#L7)；iOS：[CupertinoRadio](../../../../packages/ios_ui/lib/src/components/form/choice/index.dart#L162)、[CupertinoRadioGroup](../../../../packages/ios_ui/lib/src/components/form/choice/index.dart#L226)；Windows：[WinRadio](../../../../packages/win_ui/lib/src/components/form/toggle/index.dart#L47)、[WinRadioButtons](../../../../packages/win_ui/lib/src/components/form/toggle/radio_buttons.dart#L8)。

- **现状**：Base Radio 默认 toggleable=true；Android 结合组 required；iOS 单项 value/groupValue，组 allowEmpty=false；WinRadio 默认 toggleable=false，WinRadioButtons 按列排布且默认 required。
- **验证**：同一项连点是否可清空、方向键和组值回写都是行为差异，不是颜色差异。

### 16. 开关

Base / Core：[Switch](../../../../packages/core_widgets/lib/src/base_widgets/forms/switch/switch.dart#L42)；Android：[AndroidSwitch](../../../../packages/android_ui/lib/src/components/form/switch/index.dart#L18)；iOS：[CupertinoSwitch](../../../../packages/ios_ui/lib/src/components/form/switch/index.dart#L13)；Windows：[WinSwitch](../../../../packages/win_ui/lib/src/components/form/toggle/index.dart#L75)。

- **现状**：Base onChanged 可以返回 Future。Android 用 HookWidget、拖动预览、跟随指示器的波纹；iOS 和 Windows 各有独立 State 并调用基础 Switch。
- **验证**：横拖预览与提交分离，验证撤销、异步等待、禁用、RTL 和滑块跟随。不要把整行点击和控件切换算两次。

### 17. 连续数值

Base / Core：[Slider](../../../../packages/core_widgets/lib/src/base_widgets/forms/slider/slider.dart#L81)；Android：[AndroidSlider](../../../../packages/android_ui/lib/src/components/form/slider/index.dart#L12)；iOS：[CupertinoSlider](../../../../packages/ios_ui/lib/src/components/form/slider/index.dart#L10)、[CupertinoRangeSlider](../../../../packages/ios_ui/lib/src/components/form/slider/index.dart#L101)；Windows：[WinSlider](../../../../packages/win_ui/lib/src/components/form/slider/index.dart#L15)、[WinRangeSlider](../../../../packages/win_ui/lib/src/components/form/slider/index.dart#L131)。

- **现状**：`AndroidSlider<D>` 是 `Slider<D>` 的别名，但同文件的 AndroidSliderStyle 通过 Tokens.slider 配置轨道、端点和独立的提示浮层；基础滑块仍管理数值和手势。iOS 单值和区间默认 0…1；Win 默认 0…100、可设置方向，单值 value 与区间 values 为必传。两端区间都调用基础 range，默认禁止交换。
- **验证**：保存步长、端点身份、按配置在松手时才提交、拖动取消。不能按 AndroidSlider 名字虚构 AndroidSliderState。

### 18. 编辑

Base / Core：[Editable](../../../../packages/core_widgets/lib/src/cores/editable/view.dart#L70)、[Input](../../../../packages/core_widgets/lib/src/base_widgets/forms/input/input.dart#L53)；Android：[AndroidInput](../../../../packages/android_ui/lib/src/components/form/input/index.dart#L17)；iOS：[CupertinoTextField](../../../../packages/ios_ui/lib/src/components/form/text_field/index.dart#L19)、[CupertinoSearchTextField](../../../../packages/ios_ui/lib/src/components/form/text_field/index.dart#L101)；Windows：[WinInput](../../../../packages/win_ui/lib/src/components/form/input/index.dart#L17)、[WinPasswordBox](../../../../packages/win_ui/lib/src/components/form/input/password_box.dart#L5)、[WinCommandLine](../../../../packages/win_ui/lib/src/components/navigation/command_line/index.dart#L15)、[WinTextEditor](../../../../packages/win_ui/lib/src/components/form/text_editor/index.dart#L21)、[WinRichEditBox](../../../../packages/win_ui/lib/src/components/form/text_editor/rich_edit.dart#L8)。

- **现状**：AndroidInput、CupertinoTextField、WinInput 继承 Input，各自加工外观、清除键、前后缀。搜索框有 search action；Windows 命令行、文本和富文本编辑器仍共享输入基础。
- **验证**：按钮只影响热区。测试点清除不丢焦、输入法 composing、光标/选区、只读、禁用、撤销。不得新建一份编辑模型。

### 19. 数字

Base / Core：[InputNumber](../../../../packages/core_widgets/lib/src/base_widgets/forms/input/input_number.dart#L10)；Android：[AndroidInputNumber](../../../../packages/android_ui/lib/src/components/form/input_number/index.dart#L11)；iOS：[CupertinoStepper](../../../../packages/ios_ui/lib/src/components/form/stepper/index.dart#L18)；Windows：[WinNumberBox](../../../../packages/win_ui/lib/src/components/form/number_box/index.dart#L20)。

- **现状**：AndroidInputNumber、WinNumberBox 继承 InputNumber；有 num?、上下限、精度、单位与严格步进。iOS Stepper 是 double 的 ModelValue 控件，按钮跟手，不是数字文本解析器。
- **验证**：空值、临时无效输入、长按步进、上下限和屏幕阅读器加减分别验证，不强行共用文本框契约。

### 20. 选择与查询

Base / Core：[Select](../../../../packages/core_widgets/lib/src/base_widgets/forms/select/select.dart#L72)；Android：[AndroidSelect](../../../../packages/android_ui/lib/src/components/form/select/index.dart#L19)；Windows：[WinComboBox](../../../../packages/win_ui/lib/src/components/form/combo_box/index.dart#L24)、[WinSimpleComboBox](../../../../packages/win_ui/lib/src/components/data/list_box/simple_combo.dart#L8)、[WinSearchBox](../../../../packages/win_ui/lib/src/components/form/search_box/index.dart#L21)。

- **现状**：AndroidSelect 与 WinComboBox 继承 Base Select；默认项高 48 与 24，最大面板高度 320 与 490。WinSimpleComboBox 与 WinSearchBox 不是 Select 子类，后者有独立建议弹层。
- **验证**：单选 `T?`、多选 `List<T>`、输入查询和选中提交不是同一值。复测清除、拼音输入、无结果、Esc、面板宽度与焦点。

### 21. 滚轮值

Base / Core：[Picker](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/picker.dart#L92)；Android：[AndroidPicker](../../../../packages/android_ui/lib/src/components/mobile/picker/index.dart#L10)；iOS：[CupertinoPicker](../../../../packages/ios_ui/lib/src/components/form/picker/index.dart#L24)、[CupertinoMultiPicker](../../../../packages/ios_ui/lib/src/components/form/picker/multi_picker.dart#L4)、[CupertinoPickerDefaultSelectionOverlay](../../../../packages/ios_ui/lib/src/components/form/picker/index.dart#L114)。

- **现状**：基础 Picker 的模型是 `List<T>`；Android 继承，默认 48 行高。CupertinoPicker 为单值 T，行高 36；CupertinoMultiPicker 继承多列 Picker；选中遮罩是装饰。
- **验证**：对照单/多列、联动和无效值校正。不可把单选值直接强转成列表，也不要给每个滚轮项套普通按钮。

### 22. 日期和时间字段

Base / Core：[PickerField](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/picker_field.dart#L61)、[DatePicker](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/date_picker.dart#L7)、[TimePicker](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/time_picker.dart#L25)；Android：[AndroidDatePicker](../../../../packages/android_ui/lib/src/components/form/date_picker/index.dart#L16)、[AndroidTimePicker](../../../../packages/android_ui/lib/src/components/form/time_picker/index.dart#L18)；iOS：[CupertinoPickerField](../../../../packages/ios_ui/lib/src/components/form/picker_field/index.dart#L15)、[CupertinoDatePickerField](../../../../packages/ios_ui/lib/src/components/form/picker_field/index.dart#L58)、[CupertinoTimePickerField](../../../../packages/ios_ui/lib/src/components/form/picker_field/index.dart#L116)；Windows：[WinDatePicker](../../../../packages/win_ui/lib/src/components/form/date_time_picker/index.dart#L16)、[WinTimePicker](../../../../packages/win_ui/lib/src/components/form/date_time_picker/index.dart#L68)。

- **现状**：Base 管 PickerSession 的临时值与确认取消；Android 暴露 error 和主题，iOS 字段区分 calendar、步进及 12/24 小时，Windows 传首日、today、步进等。
- **验证**：测试取消不写回、确认一次、打开中变只读/禁用、配置改变、原焦点恢复。不要把字段和面板当同一种组件。

### 23. 独立日历与时长

Base / Core：[Calendar](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/calendar.dart#L8)；iOS：[CupertinoCalendar](../../../../packages/ios_ui/lib/src/components/form/calendar/index.dart#L13)、[CupertinoDatePicker](../../../../packages/ios_ui/lib/src/components/form/picker/date_picker.dart#L19)、[CupertinoTimePicker](../../../../packages/ios_ui/lib/src/components/form/picker/time_picker.dart#L24)、[CupertinoTimerPicker](../../../../packages/ios_ui/lib/src/components/form/picker/time_picker.dart#L123)；Windows：[WinCalendar](../../../../packages/win_ui/lib/src/components/form/calendar/index.dart#L17)、[WinRangeCalendar](../../../../packages/win_ui/lib/src/components/form/calendar/range_calendar.dart#L28)。

- **现状**：Base Calendar 是抽象网格。CupertinoDatePicker 是值控件而非同名的 Base 字段；TimerPicker 使用 Duration。WinRangeCalendar 使用 WinDateRange，WinCalendar 有独立月变更。
- **验证**：核对闰日、跨月、边界、周起始、时长与时间语义。Android 日期面板由 AndroidDatePicker 内部提供，不假设有公开 AndroidCalendar。

### 24. 颜色

iOS：[CupertinoColorPicker](../../../../packages/ios_ui/lib/src/components/form/color_picker/index.dart#L67)、[CupertinoColorWell](../../../../packages/ios_ui/lib/src/components/form/picker_field/index.dart#L172)；Windows：[WinColorPicker](../../../../packages/win_ui/lib/src/components/form/color_picker/index.dart#L16)、[WinColorPalette](../../../../packages/win_ui/lib/src/components/form/color_palette/index.dart#L15)、[WinColorSpectrum](../../../../packages/win_ui/lib/src/components/form/color_spectrum/index.dart#L17)。

- **现状**：CupertinoColorPicker 管 Color，ColorWell 属于 PickerField；Windows 有色板、连续光谱和组合选择器。选色器内的确认按钮不是色值控制器。
- **验证**：确认/取消和拖动中间值、透明通道及键盘增减独立测，不能借助按钮主题改变选中的颜色。

### 25. 桌面专属输入

Windows：[WinHotKeyBox](../../../../packages/win_ui/lib/src/components/form/hot_key_box/index.dart#L11)、[WinIpAddressBox](../../../../packages/win_ui/lib/src/components/form/ip_address_box/index.dart#L15)、[WinRatingControl](../../../../packages/win_ui/lib/src/components/form/rating/index.dart#L10)。

- **现状**：快捷键捕获、分段地址和评分模型各自持有不同的数据。IP 地址内部可见基础 Input 路径，评分接收 double。
- **验证**：验证 Tab/方向键、快捷键拦截和量化值。没有其他端对应项不代表应该补 API。

## 数据展示和操作

### 26. 整行与分组

Base / Core：[ListGroup](../../../../packages/core_widgets/lib/src/base_widgets/data/list_tile/list_group.dart#L7)、[ListTile](../../../../packages/core_widgets/lib/src/base_widgets/data/list_tile/list_tile.dart#L6)；Android：[AndroidListGroup](../../../../packages/android_ui/lib/src/components/data/list_group/index.dart#L7)、[AndroidListTile](../../../../packages/android_ui/lib/src/components/data/list_tile/index.dart#L20)；iOS：[CupertinoListSection](../../../../packages/ios_ui/lib/src/components/data/list_section/index.dart#L22)、[CupertinoListTile](../../../../packages/ios_ui/lib/src/components/data/list_section/index.dart#L110)、[CupertinoListTileChevron](../../../../packages/ios_ui/lib/src/components/data/list_section/index.dart#L207)；Windows：[WinListItem](../../../../packages/win_ui/lib/src/components/data/list_item/index.dart#L13)。

- **现状**：AndroidListGroup 继承 ListGroup，iOS 分区组合 ListGroup 与分隔线。三端的行都构造 ListTile；iOS 另有 additionalInfo 和尾箭头，Win 有 compact。
- **验证**：有无 onTap、行内开关、选中与禁用分开测。尾箭头可能只是装饰，不能自动增加单独的焦点或点击。

### 27. 折叠行和侧滑

iOS：[CupertinoExpansionTile](../../../../packages/ios_ui/lib/src/components/data/expansion_tile/index.dart#L22)、[CupertinoSwipeActions](../../../../packages/ios_ui/lib/src/components/data/swipe_actions/index.dart#L70)；Windows：[WinExpander](../../../../packages/win_ui/lib/src/components/layout/expander/index.dart#L17)。

- **现状**：iOS 展开行可持有 controller，maintainState 默认 false；滑动行只有显式允许且越过阈值后松手才执行第一项。WinExpander 要求调用方传 expanded 和 onChanged。
- **验证**：验证折叠后子项状态、横滑与纵滚的竞争、取消和禁用；不能把展开、滑动和整行轻点合并。

### 28. 标签

Base / Core：[Tag](../../../../packages/core_widgets/lib/src/base_widgets/basic/tag/tag.dart#L40)、[TagGroup](../../../../packages/core_widgets/lib/src/base_widgets/basic/tag/tag_group.dart#L7)；Android：[AndroidTag](../../../../packages/android_ui/lib/src/components/data/tag/index.dart#L14)、[AndroidTagGroup](../../../../packages/android_ui/lib/src/components/data/tag_group/index.dart#L7)。

- **现状**：TagGroup 继承 CheckboxGroup，AndroidTagGroup 是别名。AndroidTag 继承 Tag，对关闭键另加波纹；标签本体的选择与关闭是两个动作。
- **验证**：单测关闭不选中、不可关、焦点和读屏。旧回调拿的是 Button，换基类前必须先处理这个接收者。

### 29. 表格

Base / Core：[Table](../../../../packages/core_widgets/lib/src/base_widgets/data/table/view.dart#L29)；Android：[AndroidTable](../../../../packages/android_ui/lib/src/components/data/table/index.dart#L14)；Windows：[WinDetailsView](../../../../packages/win_ui/lib/src/components/data/details/index.dart#L18)、[WinDetailsHeader](../../../../packages/win_ui/lib/src/components/data/details/index.dart#L114)。

- **现状**：Base 收 controller、event、复选和展开构造器。AndroidTable 组合 Table、AndroidCheckbox 和 AndroidIconButton；WinDetailsView 组合 WinScrollFrame 和 Table，显式 immediateTap: true，可调整列宽。
- **验证**：行选择、展开、排序、列宽拖动、复选、双击分开验证。不能把点击时序和表头行为都交给按钮。

### 30. 树

Base / Core：[Tree](../../../../packages/core_widgets/lib/src/base_widgets/data/tree/tree.dart#L54)；Android：[AndroidTree](../../../../packages/android_ui/lib/src/components/data/tree/index.dart#L13)；Windows：[WinTree](../../../../packages/win_ui/lib/src/components/data/tree/index.dart#L14)。

- **现状**：Base expandOnTap 与 immediateTap 默认均为 false。AndroidTree 默认点击展开；WinTree 默认不点行展开，却显式打开 immediateTap，用自己的滚动框。
- **验证**：区分点行、点箭头、双击、键盘左右与复选连动。默认值本身就决定交互，不是换皮。

### 31. 桌面选择与重排

Windows：[WinListBox](../../../../packages/win_ui/lib/src/components/data/list_box/index.dart#L65)、[WinGridView](../../../../packages/win_ui/lib/src/components/data/list_box/index.dart#L90)、[WinDragListBox](../../../../packages/win_ui/lib/src/components/data/list_box/drag_list_box.dart#L8)、[WinSelectionItem](../../../../packages/win_ui/lib/src/components/data/selection_item/index.dart#L9)、[WinDraggable](../../../../packages/win_ui/lib/src/components/layout/draggable/index.dart#L9)。

- **现状**：网格和可重排列表继承 WinListBox，保留 selected、onChanged 与 onActivate。WinSelectionItem 区分选择、打开和上下文菜单；WinDraggable 默认设备为鼠标与笔。
- **验证**：测试 Ctrl/Shift、范围选择、焦点项与选中项、拖动插入、放弃和双击。普通 onTap 不能代替这组操作。

### 32. 预览与缩放

Base / Core：[Preview](../../../../packages/core_widgets/lib/src/base_widgets/data/preview.dart#L91)；Windows：[WinZoomView](../../../../packages/win_ui/lib/src/components/layout/zoom_view/index.dart#L12)、[WinPagePreview](../../../../packages/win_ui/lib/src/components/data/page_preview/index.dart#L51)。

- **现状**：Preview 有分页、双击缩放、旋转、滚轮和竖拖；WinZoomView 要求 contentSize 并有独立缩放状态；WinPagePreview 根据打印设置绘制，不是可缩放图片列表。
- **验证**：不要因为名字带 Preview 就复用同一 State。分别测页码、缩放焦点、旋转与纸张预览。

### 33. 桌面图块与属性

Windows：[WinTileGrid](../../../../packages/win_ui/lib/src/components/data/tile_grid/index.dart#L29)、[WinTileButton](../../../../packages/win_ui/lib/src/components/data/tile_grid/index.dart#L96)、[WinUniformGrid](../../../../packages/win_ui/lib/src/components/layout/uniform_grid/index.dart#L8)、[WinPropertyRow](../../../../packages/win_ui/lib/src/windows/property_sheet/index.dart#L18)、[WinHistoryChart](../../../../packages/win_ui/lib/src/components/data/history_chart/index.dart#L12)。

- **现状**：TileGrid 接收 items，TileButton 通过命令按钮发起动作；UniformGrid 需要列数和 children。属性行排 label/value；历史图按 samples 与 maximum 绘图。
- **验证**：只有确实能激活的图块参与按钮交互；验证格子跨度、焦点顺序、属性对齐和图表语义，不向纯排版组件加手势。

## 页面、导航和窗口

### 34. 页面骨架

Base / Core：[Scaffold](../../../../packages/core_widgets/lib/src/base_widgets/navigation/scaffold.dart#L10)、[ScaffoldScope](../../../../packages/core_widgets/lib/src/base_widgets/navigation/scaffold.dart#L287)；iOS：[CupertinoPageScaffold](../../../../packages/ios_ui/lib/src/components/layout/page_scaffold/index.dart#L8)。

- **现状**：Base 负责 appBar、sidebar、footer、安全区和底部避让。iOS 组合 Scaffold，但呈现 navigationBar 与 bottomBar 插槽。
- **验证**：复测软键盘、安全区与底栏避让，不能用换根 Key 修布局或实现刷新。

### 35. 顶部导航

Base / Core：[AppBar](../../../../packages/core_widgets/lib/src/base_widgets/navigation/layout/app_bar.dart#L54)；Android：[AndroidAppBar](../../../../packages/android_ui/lib/src/components/layout/app_bar/index.dart#L13)；iOS：[CupertinoNavigationBar](../../../../packages/ios_ui/lib/src/components/navigation/navigation_bar/index.dart#L19)、[CupertinoNavigationBarBackButton](../../../../packages/ios_ui/lib/src/components/navigation/navigation_bar/index.dart#L109)、[CupertinoSliverNavigationBar](../../../../packages/ios_ui/lib/src/components/layout/scroll_view/index.dart#L166)。

- **现状**：Base 另有返回按钮热区。Android 组合 AndroidIconButton 和 AppBar；iOS 常规栏的返回用显式 CupertinoButton，Sliver 栏还有大标题与 pinned。
- **验证**：验证返回与关闭语义、RTL、无路由时不显示多余操作、滚动收起标题与状态栏处理。

### 36. 底部导航

Base / Core：[BottomTabBar](../../../../packages/core_widgets/lib/src/base_widgets/navigation/layout/bottom_tab_bar.dart#L19)；Android：[AndroidBottomTabBar](../../../../packages/android_ui/lib/src/components/layout/bottom_tab_bar/index.dart#L11)；iOS：[CupertinoTabBar](../../../../packages/ios_ui/lib/src/components/navigation/tab_bar/index.dart#L19)、[CupertinoTabScaffold](../../../../packages/ios_ui/lib/src/components/navigation/tab_scaffold/index.dart#L23)、[CupertinoTabView](../../../../packages/ios_ui/lib/src/components/navigation/tab_scaffold/index.dart#L175)。

- **现状**：Base 接收索引、子项和回调；Android 也提供索引式入口。iOS 把触摸跟手或玻璃选项压到基础栏，Scaffold 处理重选，TabView 有独立 navigatorKey 与路由。
- **验证**：同一标签再点、跨项滑过、各栈返回、恢复和切换页面不丢状态均要保留。不能对应用整体重挂。

### 37. 内容标签页

Base / Core：[Tabs](../../../../packages/core_widgets/lib/src/base_widgets/navigation/tabs/tabs.dart#L73)；Android：[AndroidTabs](../../../../packages/android_ui/lib/src/components/navigation/tabs/index.dart#L16)；iOS：[CupertinoTabs](../../../../packages/ios_ui/lib/src/components/navigation/tabs/index.dart#L16)；Windows：[WinTabs](../../../../packages/win_ui/lib/src/components/navigation/tabs/index.dart#L24)、[WinDocumentTabs](../../../../packages/win_ui/lib/src/components/navigation/tabs/document_tabs.dart#L7)。

- **现状**：AndroidTabs 继承 Tabs，默认最小项宽 90、高 48，可显示箭头。iOS 组合 Tabs，默认最小宽 68，可跟手。WinTabs 组合 Tabs，WinDocumentTabs 增加新增、关闭与重排。
- **验证**：切页、滚动到当前项、keepAlive、关闭邻项、拖动重排与键盘导航不是 ButtonGroup 的等价实现。

### 38. 翻页和位置指示

Base / Core：[PageView](../../../../packages/core_widgets/lib/src/widgets/page_view.dart#L76)；iOS：[CupertinoPageView](../../../../packages/ios_ui/lib/src/components/navigation/page_control/index.dart#L29)、[CupertinoPageControl](../../../../packages/ios_ui/lib/src/components/navigation/page_control/index.dart#L154)；Windows：[WinPagerControl](../../../../packages/win_ui/lib/src/components/navigation/pager/index.dart#L20)、[WinPipsPager](../../../../packages/win_ui/lib/src/components/navigation/pager/index.dart#L175)、[WinFlipView](../../../../packages/win_ui/lib/src/components/navigation/pager/flip_view.dart#L7)。

- **现状**：PageView 处理物理滚动与吸附；iOS 可叠加页码点、支持连续进度和单页隐藏；Windows pager 收 selectedIndex，PipsPager 可纵向；FlipView 还需要 itemBuilder。
- **验证**：页码变化不要触发两次导航；验证单页、首尾、程序跳页、反向滚动、焦点与恢复。

### 39. 主从导航

iOS：[CupertinoSidebar](../../../../packages/ios_ui/lib/src/components/navigation/split_view/index.dart#L44)、[CupertinoNavigationSplitView](../../../../packages/ios_ui/lib/src/components/navigation/split_view/index.dart#L190)；Windows：[WinNavigationView](../../../../packages/win_ui/lib/src/components/navigation/navigation_view/index.dart#L26)、[WinNavigationTile](../../../../packages/win_ui/lib/src/components/navigation/navigation_tile/index.dart#L11)、[WinBreadcrumb](../../../../packages/win_ui/lib/src/components/navigation/breadcrumb/index.dart#L22)。

- **现状**：iOS 主从视图维护可空选中值并用 detailBuilder 构建详情，断点默认 680。Windows 还检查 paneWidth + 220 与 collapseAt，导航项自身构造 Button；地址层级栏另有溢出和编辑。
- **验证**：测窄屏返回、宽屏选中、跨断点恢复与焦点。导航项不应继承普通品牌按钮的尺寸和底色。

### 40. 桌面分栏和工具区

Windows：[WinSplitView](../../../../packages/win_ui/lib/src/components/layout/splitter/index.dart#L12)、[WinSplitter](../../../../packages/win_ui/lib/src/components/layout/splitter/index.dart#L77)、[WinRebar](../../../../packages/win_ui/lib/src/components/navigation/rebar/index.dart#L24)、[WinStatusBar](../../../../packages/win_ui/lib/src/components/navigation/status_bar/index.dart#L18)。

- **现状**：分栏组合 Splitter，受面板与剩余区域最小值约束；Rebar 通过 bands 重排；StatusBar 呈现消息与分区。
- **验证**：拖动、键盘调整、双击重置、最小尺寸、反向布局各测，状态栏不能整体获得按钮角色。

### 41. 窗口与任务栏

Windows：[WinWindowHost](../../../../packages/win_ui/lib/src/windows/window/host.dart#L18)、[WinWindowPreview](../../../../packages/win_ui/lib/src/windows/window/thumbnail.dart#L7)、[WinWindowThumbnail](../../../../packages/win_ui/lib/src/windows/window/thumbnail.dart#L108)、[WinWindowManager](../../../../packages/win_ui/lib/src/windows/window/index.dart#L88)、[WinWindow](../../../../packages/win_ui/lib/src/windows/window/index.dart#L294)、[WinTaskbar](../../../../packages/win_ui/lib/src/windows/taskbar/index.dart#L64)、[WinTaskButton](../../../../packages/win_ui/lib/src/windows/taskbar/index.dart#L156)。

- **现状**：Host 接收窗口管理器和吸附选项；Preview 有关闭与激活，Thumbnail 只接窗口；Taskbar 独立处理方向、行数、滚动，TaskButton 区分 active、running 和 grouped。
- **验证**：任务激活、关闭、预览、最小化和窗口焦点归属是窗口模型问题。别给普通按钮新增窗口生命周期。

### 42. 页面与模态路由

iOS：[CupertinoPageRoute](../../../../packages/ios_ui/lib/src/presentation/page_route/index.dart#L8)、[CupertinoDialogRoute](../../../../packages/ios_ui/lib/src/presentation/popup_route/index.dart#L10)、[CupertinoModalPopupRoute](../../../../packages/ios_ui/lib/src/presentation/popup_route/index.dart#L60)、[CupertinoSheetRoute](../../../../packages/ios_ui/lib/src/presentation/sheet/index.dart#L92)、[CupertinoPageTransition](../../../../packages/ios_ui/lib/src/presentation/page_route/index.dart#L210)、[CupertinoFullscreenDialogTransition](../../../../packages/ios_ui/lib/src/presentation/page_route/index.dart#L259)。

- **现状**：路由条目不是 Widget。过渡控件接收主、次动画与 reduceMotion，全屏对话框过渡继承页面过渡；SheetRoute 的呈现方式也不等于页面按钮。
- **验证**：测试进出、返回手势取消、减弱动态效果与焦点归还；不要因按钮轻点而重建路由或改路由动画。

## 菜单、浮层与反馈

### 43. 弹层定位和外壳

Base / Core：[Popup](../../../../packages/core_widgets/lib/src/cores/popup/popup.dart#L165)、[OverlayTransition](../../../../packages/core_widgets/lib/src/base_widgets/overlays/overlay_transition.dart#L5)、[PopupBubble](../../../../packages/core_widgets/lib/src/base_widgets/overlays/popup_bubble.dart#L12)、[Dropdown](../../../../packages/core_widgets/lib/src/base_widgets/overlays/dropdown.dart#L8)；Android：[AndroidDropdown](../../../../packages/android_ui/lib/src/components/feedback/dropdown/index.dart#L10)；iOS：[CupertinoPopupSurface](../../../../packages/ios_ui/lib/src/menus/popover/index.dart#L29)、[CupertinoPopover](../../../../packages/ios_ui/lib/src/menus/popover/index.dart#L67)；Windows：[WinFlyout](../../../../packages/win_ui/lib/src/components/feedback/flyout/index.dart#L21)、[WinFlyoutSurface](../../../../packages/win_ui/lib/src/windows/taskbar/index.dart#L13)、[WinTeachingTip](../../../../packages/win_ui/lib/src/components/feedback/flyout/index.dart#L134)。

- **现状**：Popup 默认没有触发器；Dropdown 默认点击并匹配最小宽度，内部 KeepFocusScope。Android 默认 connected 过渡；iOS Popover 通过 PopupMenu 与气泡布局；WinFlyout 组合 Popup，有独立尾标和外部关闭行为。
- **验证**：验证锚点滚动、翻转方向、焦点保护、点外关闭、Escape 和退出期间不能重复提交。表面、定位、触发器各管自己的事。

### 44. 菜单内容与菜单栏

Base / Core：[Menu](../../../../packages/core_widgets/lib/src/cores/menu/menu.dart#L40)、[MenuBar](../../../../packages/core_widgets/lib/src/base_widgets/overlays/menu_bar/menu_bar.dart#L33)；Android：[AndroidMenu](../../../../packages/android_ui/lib/src/components/data/menu/index.dart#L14)、[AndroidMenuBar](../../../../packages/android_ui/lib/src/components/desktop/menu_bar/index.dart#L11)；Windows：[WinMenu](../../../../packages/win_ui/lib/src/menus/menu/index.dart#L24)、[WinMenuBar](../../../../packages/win_ui/lib/src/menus/menu/menu_bar.dart#L7)。

- **现状**：Menu 持有键盘、悬停、触摸选择与子项定制。两个品牌各有 MenuBar 子类；WinMenuBar 额外支持 accessKey，globalShortcuts 默认 true。
- **验证**：多窗口下 Alt 归属、方向键和子菜单、禁用项跳过、关闭焦点归还。不要让每个按钮竞争全局快捷键。

### 45. 弹出菜单

Base / Core：[PopupMenu](../../../../packages/core_widgets/lib/src/base_widgets/overlays/popup_menu.dart#L12)；Android：[AndroidPopupMenu](../../../../packages/android_ui/lib/src/components/feedback/popup_menu/index.dart#L15)；iOS：[CupertinoMenuAnchor](../../../../packages/ios_ui/lib/src/menus/menu/index.dart#L41)、[CupertinoMenuButton](../../../../packages/ios_ui/lib/src/menus/menu/index.dart#L98)；Windows：[WinPopupMenu](../../../../packages/win_ui/lib/src/menus/menu/triggers.dart#L4)。

- **现状**：Base 可同步 menus 或通过 getMenus 获取。Android 继承并提供菜单过渡；iOS Anchor 构建 PopupMenu，成品菜单按钮另管交互；WinPopupMenu 组合 PopupMenu 和 WinMenu。
- **验证**：检查动态加载、空项、重新打开、按住滑选、打开期间按钮禁用。菜单触发器与普通按钮不同。

### 46. 上下文菜单

Base / Core：[ContextMenu](../../../../packages/core_widgets/lib/src/base_widgets/overlays/context_menu.dart#L6)；Android：[AndroidContextMenu](../../../../packages/android_ui/lib/src/components/overlays/context_menu/index.dart#L16)；iOS：[CupertinoContextMenu](../../../../packages/ios_ui/lib/src/menus/context_menu/index.dart#L34)；Windows：[WinContextMenu](../../../../packages/win_ui/lib/src/menus/menu/triggers.dart#L49)。

- **现状**：Android 继承 Base，有 usePlatformStyle；iOS 也是子类但要求 actions；Windows 自有 State，默认右键和长按，另经 Menu.popup。
- **验证**：鼠标、键盘唤起和触摸长按分开验证。文本选区上的上下文菜单不能变成普通点击菜单。

### 47. 短提示

Base / Core：[Tooltip](../../../../packages/core_widgets/lib/src/base_widgets/overlays/tooltip/tooltip.dart#L27)；Android：[AndroidTooltip](../../../../packages/android_ui/lib/src/components/feedback/tooltip/index.dart#L10)；iOS：[CupertinoTooltip](../../../../packages/ios_ui/lib/src/menus/popover/index.dart#L151)；Windows：[WinTooltip](../../../../packages/win_ui/lib/src/components/basic/command/index.dart#L13)。

- **现状**：三端都构造 Tooltip；基础触发为 hover 和 longPress，Android 暴露箭头与过渡，iOS 有触发器，Windows 入口主要接 message、child、placement。
- **验证**：保证提示不改变按钮命中、禁用提示与读屏文案不重复。不要根据同名就透传全部参数。

### 48. 悬浮与命令工具栏

Base / Core：[FloatingToolbar](../../../../packages/core_widgets/lib/src/cores/floating_toolbar/index.dart#L39)；Android：[AndroidFloatingToolbar](../../../../packages/android_ui/lib/src/components/mobile/floating_toolbar/index.dart#L11)；iOS：[CupertinoTextSelectionToolbar](../../../../packages/ios_ui/lib/src/components/form/text_selection/index.dart#L57)、[CupertinoToolbar](../../../../packages/ios_ui/lib/src/components/navigation/toolbar/index.dart#L54)；Windows：[WinCommandBar](../../../../packages/win_ui/lib/src/components/navigation/command_bar/index.dart#L25)、[WinQuickAction](../../../../packages/win_ui/lib/src/components/navigation/quick_action/index.dart#L13)。

- **现状**：Android 组合基础悬浮栏；iOS 有专用选区工具栏及带跟手行为的普通工具栏；Windows 命令栏分主操作和 secondary，经命令与菜单按钮呈现。
- **验证**：选区、窗口命令、快速开关各用原上下文。验证溢出、收起、跟手取消和焦点保持。

### 49. 确认和取消

Base / Core：[Dialog](../../../../packages/core_widgets/lib/src/base_widgets/overlays/dialog/dialog.dart#L12)、[DialogActions](../../../../packages/core_widgets/lib/src/base_widgets/overlays/dialog/actions.dart#L15)；Android：[AndroidDialog](../../../../packages/android_ui/lib/src/components/feedback/dialog/index.dart#L18)、[AndroidDialogConfirm](../../../../packages/android_ui/lib/src/components/feedback/dialog_confirm/index.dart#L13)；iOS：[CupertinoAlertDialog](../../../../packages/ios_ui/lib/src/presentation/alert_dialog/index.dart#L29)、[CupertinoDialogAction](../../../../packages/ios_ui/lib/src/presentation/alert_dialog/index.dart#L144)；Windows：[WinDialog](../../../../packages/win_ui/lib/src/windows/dialog/index.dart#L22)、[WinTaskDialog](../../../../packages/win_ui/lib/src/windows/task_dialog/index.dart#L31)。

- **现状**：Base 把对话框外壳和确认取消逻辑拆开。AndroidDialogConfirm 与 CupertinoAlertDialog 都使用 DialogActions，但 iOS 还分危险/默认动作。WinTaskDialog 自行绑定默认命令、复选与详情。
- **验证**：验证异步确认中重复点击、拒绝关闭、取消、禁用、Enter 与 Escape。不能把所有 primary 都注册成默认命令。

### 50. 桌面专用对话框

Windows：[WinFileDialog](../../../../packages/win_ui/lib/src/windows/file_dialog/index.dart#L29)、[WinPropertySheet](../../../../packages/win_ui/lib/src/windows/property_sheet/index.dart#L80)、[WinFindReplaceDialog](../../../../packages/win_ui/lib/src/windows/find_replace/index.dart#L16)、[WinFontDialog](../../../../packages/win_ui/lib/src/windows/font_dialog/index.dart#L17)、[WinPageSetupDialog](../../../../packages/win_ui/lib/src/windows/page_setup/index.dart#L13)、[WinPrintDialog](../../../../packages/win_ui/lib/src/windows/print_dialog/index.dart#L52)。

- **现状**：文件框收 browser、name、onSubmit，属性页管理标签与应用操作。查找、字体、页面设置、打印还有非 Widget 入口。
- **验证**：文件名输入中的 Enter、页面修改未提交、对话框返回值必须独立验证；不迁移整个对话框家族。

### 51. 边缘弹层和操作表

Base / Core：[Drawer](../../../../packages/core_widgets/lib/src/base_widgets/overlays/drawer/drawer.dart#L32)；Android：[AndroidDrawer](../../../../packages/android_ui/lib/src/components/feedback/drawer/index.dart#L11)；iOS：[CupertinoSheet](../../../../packages/ios_ui/lib/src/presentation/sheet/index.dart#L33)、[CupertinoActionSheet](../../../../packages/ios_ui/lib/src/presentation/action_sheet/index.dart#L52)。

- **现状**：前两种 Drawer 通过静态 show 进入，不是 Widget。iOS Sheet 以 detents 定义停靠位置，ActionSheet 则有 TouchActionScope、单独操作与取消区。
- **验证**：拖动与滚动交接、点击遮罩、滑到相邻操作再抬起、取消值和焦点恢复。不能给每行装新的独立手势识别器。

### 52. 消息和通知

Base / Core：[Notice](../../../../packages/core_widgets/lib/src/base_widgets/overlays/notice.dart#L14)、[NoticeController](../../../../packages/core_widgets/lib/src/base_widgets/overlays/notice.dart#L89)；Android：[AndroidMessage](../../../../packages/android_ui/lib/src/components/feedback/message/index.dart#L14)、[AndroidToast](../../../../packages/android_ui/lib/src/components/feedback/toast/index.dart#L10)；iOS：[CupertinoToast](../../../../packages/ios_ui/lib/src/components/feedback/notice/index.dart#L273)、[CupertinoBanner](../../../../packages/ios_ui/lib/src/components/feedback/notice/index.dart#L33)；Windows：[WinInfoBar](../../../../packages/win_ui/lib/src/components/feedback/info_bar/index.dart#L35)。

- **现状**：Notice 可按 group 关闭。AndroidMessage 的关闭键是带波纹的 Button；iOS Banner 使用显式 CupertinoButton，Windows InfoBar 则用 WinCommandButton。Toast 与可操作的消息条不等价。
- **验证**：只替换真正依赖旧类型的位置，验证自动退出与手动关闭竞态、多个通知、读屏和关闭回调只一次。

### 53. 进度

Base / Core：[Progress](../../../../packages/core_widgets/lib/src/cores/progress/progress.dart#L49)；Android：[AndroidProgress](../../../../packages/android_ui/lib/src/components/data/progress/index.dart#L7)；iOS：[CupertinoActivityIndicator](../../../../packages/ios_ui/lib/src/components/feedback/activity_indicator/index.dart#L9)、[CupertinoProgressView](../../../../packages/ios_ui/lib/src/components/feedback/progress/index.dart#L7)；Windows：[WinProgressBar](../../../../packages/win_ui/lib/src/components/data/progress/index.dart#L13)、[WinProgressRing](../../../../packages/win_ui/lib/src/components/data/progress/index.dart#L60)。

- **现状**：Base 与 Android 默认 max 为 100；CupertinoProgressView 默认 total 为 1，还有独立忙碌指示器。Windows 两种入口将非空数值裁到 0…1，并有自己的绘制与忙碌动效。
- **验证**：值为 0.5 时不同尺度不可直接互换。空值、缓冲、零、结束、减弱动态效果和读屏百分比分开测。按钮 loading 不等于一套新的进度协议。

## 滚动、虚拟化与选区

### 54. 滚动与刷新

Base / Core：[Scroll](../../../../packages/core_widgets/lib/src/cores/scroll/scroll.dart#L51)、[NestedScroll](../../../../packages/core_widgets/lib/src/cores/scroll/nested/scroll.dart#L10)、[Refresher](../../../../packages/core_widgets/lib/src/cores/scroll/refresh/refresher.dart#L58)、[IosRefresher](../../../../packages/core_widgets/lib/src/cores/scroll/refresh/ios.dart#L40)、[AndroidRefresher](../../../../packages/core_widgets/lib/src/cores/scroll/refresh/android.dart#L27)、[Scrollbar](../../../../packages/core_widgets/lib/src/cores/scroll/scrollbar/scrollbar.dart#L27)、[AndroidScrollbar](../../../../packages/core_widgets/lib/src/cores/scroll/scrollbar/android.dart#L4)、[DesktopScrollbar](../../../../packages/core_widgets/lib/src/cores/scroll/scrollbar/desktop.dart#L6)、[IosScrollbar](../../../../packages/core_widgets/lib/src/cores/scroll/scrollbar/ios.dart#L4)；iOS：[CupertinoScrollView](../../../../packages/ios_ui/lib/src/components/layout/scroll_view/index.dart#L15)、[CupertinoSliverScrollView](../../../../packages/ios_ui/lib/src/components/layout/scroll_view/index.dart#L114)、[CupertinoSliverRefreshControl](../../../../packages/ios_ui/lib/src/components/layout/sliver_refresh/index.dart#L11)、[CupertinoScrollbar](../../../../packages/ios_ui/lib/src/components/layout/scrollbar/index.dart#L6)；Windows：[WinScrollFrame](../../../../packages/win_ui/lib/src/components/layout/scroll_frame/index.dart#L17)、[WinScrollStrip](../../../../packages/win_ui/lib/src/components/navigation/tabs/scroll_strip.dart#L7)。

- **现状**：Core 已含按平台命名的刷新和滚动条，不在品牌包。iOS 普通滚动构造 Scroll，Sliver 路径继承 ScrollView，滚动条继承 RawScrollbar。WinScrollStrip 包装 Scroll，WinScrollFrame 有横纵步长与固定轨道。
- **验证**：测试嵌套滚动、键盘、拖条、回弹与下拉刷新，滚动取消点击时波纹要退出。不能按名称移动 Core 的 Android 或 Ios 定义。

### 55. 虚拟化

Base / Core：[VirtualList](../../../../packages/core_widgets/lib/src/cores/scroll/viewports/virtual/list.dart#L8)、[VirtualGrid](../../../../packages/core_widgets/lib/src/cores/scroll/viewports/virtual/grid.dart#L11)、[VirtualMasonry](../../../../packages/core_widgets/lib/src/cores/scroll/viewports/virtual/masonry.dart#L15)。

- **现状**：列表、网格、瀑布流有不同的尺寸计算；网格和瀑布流都继承 TiledItems，三者都暴露语义索引与重绘边界选项。
- **验证**：复用、离屏回收、索引与滚动位置独立验证。不得为可见区重建而引入平台 Key。

### 56. 框选与文档选择

Base / Core：[SelectionBarrier](../../../../packages/core_widgets/lib/src/cores/selection/core/boundary.dart#L49)、[BoxSelection](../../../../packages/core_widgets/lib/src/cores/selection/box/index.dart#L30)、[BoxSelectable](../../../../packages/core_widgets/lib/src/cores/selection/box/selectable.dart#L15)、[DocsSelection](../../../../packages/core_widgets/lib/src/cores/selection/docs/index.dart#L37)、[SelectionMenuPositioned](../../../../packages/core_widgets/lib/src/cores/selection/core/toolbar.dart#L113)、[SelectionController](../../../../packages/core_widgets/lib/src/cores/selection/docs/controller.dart#L4)、[BoxSelectionController](../../../../packages/core_widgets/lib/src/cores/selection/box/controller.dart#L20)；Android：[AndroidSelectionStyle](../../../../packages/android_ui/lib/src/app/index.dart#L83)、[AndroidSelectionMenus](../../../../packages/android_ui/lib/src/selection/menus.dart#L14)；iOS：[CupertinoSelectionStyle](../../../../packages/ios_ui/lib/src/components/form/text_selection/index.dart#L20)、[CupertinoMagnifier](../../../../packages/ios_ui/lib/src/components/form/text_selection/index.dart#L127)；Windows：[WinMagnifier](../../../../packages/win_ui/lib/src/components/layout/magnifier/index.dart#L11)。

- **现状**：框选按条目，DocsSelection 处理文字、拖柄、放大镜、菜单与自动滚动。Android 有选择样式和菜单配置；iOS 放大镜有焦点偏移；Windows 放大镜包 child 并可突出指针，不是同一协议的同名实现。
- **验证**：检查文字拖选与长按、边缘自动滚动、点外与 Esc、跨按钮选区、放大镜和菜单定位。改 Button 不改选区全局协议。
