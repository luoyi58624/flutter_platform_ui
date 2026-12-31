# Button 实际调用清单：先查谁依赖旧类型

**只读审计基线：`267bdf94`，不代表允许改下列文件。** 先读[范围](00-scope.md)。这里按解析后的构造表达式和方法接收者计数，不是 grep 单词。1 个源代码位置在循环中可能生成很多按钮。

## 1. 为什么不能只改一行 extends

- 工作区找到 168 个解析到同一份 [Button](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L73) 的直接构造表达式。四个产品包 lib 内 19 处，17 个文件。产品包外 149 处，71 个文件。排除了 example 的独立演示 Button。未把构造 tear-off、测试 finder、文档代码块、间接返回和运行时创建数算成构造点。
- 在 168 个位置中，17 处显式传 block，26 处显式传 semanticLabel。这两项**不是新功能**。删除它们会直接破坏现有源码。
- 三个成品库目前都会构造 Base Button。若公共 Button 反过来构建旧成品 Widget，终点又回到 Button。**正确的终点是 Div，不是第二颗 Button。**
- 整个工作区有 15 处对静态类型为 Button 的接收者调用 withRipple，其中 5 处在正式库。除此以外还有把 Button 当作 Div 传给局部函数的情况，不能只查扩展名。

## 2. 19 个库内直接构造位置：逐个决定

先核对现状和提议保留的行为，再决定是否移动代码。表中最后一列是验收要求，**不是已经跑完的测试**。

| 位置 | 旧实现依赖 | 拟处理和必须验证的行为 |
| --- | --- | --- |
| [Android · 成品按钮 :65](../../../../packages/android_ui/lib/src/components/basic/button/index.dart#L65) | 现状把成品参数转给 Base Button，再把结果交给接收 Div 的局部 decorate。 | 先得到最终 Div 再装饰。普通与 minTapHeight 分支均只有一条点击路径，不能回到公共 Button。 |
| [Android · 图标按钮 :79](../../../../packages/android_ui/lib/src/components/basic/icon_button/index.dart#L79) | 直接对 Button 调用 withRipple；loading、图标热区和 Tooltip 已经独立。 | 保留本控件热区和语义，装饰 Div。按下验证只有一个反馈，加载时不激活。 |
| [Android · 消息关闭 :101](../../../../packages/android_ui/lib/src/components/feedback/message/index.dart#L101) | 关闭图标有自己的禁用与无障碍名称和居中小波纹。 | 只保留关闭动作；不得继承成品按钮最小宽度。验收 onClose 一次，禁用零次。 |
| [Android · 日期 :47](../../../../packages/android_ui/lib/src/components/form/date_picker/calendar.dart#L47) | 月历的定制控件使用专属样式与颜色波纹。 | 保留日历自身布局、操作与焦点顺序。核查右侧裁剪、月切换及 RTL。 |
| [Android · 时间 :126](../../../../packages/android_ui/lib/src/components/form/time_picker/clock.dart#L126) | 加减使用各自的 key、禁用条件和“增加/减少 + 单位”语义，另有选中时间段的点击。 | 加减与选段不能合成一条。逐项测边界禁止、键盘调整和语义名称。 |
| [Base · Tag 关闭 :241](../../../../packages/core_widgets/lib/src/base_widgets/basic/tag/tag.dart#L241) | 把 Button 传给外部 itemBuilder。Android 的回调再调用 withRipple。 | 先处置公开回调类型，详见下节。关闭不能切换整个 Tag，也不能靠外层再拦一次点击来补救。 |
| [Base · Table 展开 :61](../../../../packages/core_widgets/lib/src/base_widgets/data/table/cells.dart#L61) | 把 Button 传给 expandButtonBuilder；自带停止行点击、展开图标和语义。 | 先保留 builder 入参。Android 仅读取声明再构建图标按钮。默认无 builder 的箭头也必须独立测尺寸、展开与行点击。 |
| [Base · Picker 取消 :128](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/picker_field.dart#L128) | 当前是普通文字动作，没有显式风格。 | 候选保留公共 Button。取消要丢弃草稿且不触发确认，核对弹层可用宽度。 |
| [Base · Picker 确认 :129](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/picker_field.dart#L129) | 和取消相邻，逻辑指向不同 action。 | 候选保留公共 Button。确认写回一次，不因一个动作触发两次关闭。 |
| [Base · AppBar 返回 :110](../../../../packages/core_widgets/lib/src/base_widgets/navigation/layout/app_bar.dart#L110) | 只需图标和返回热区，符号取决于 close 与 RTL。 | 保留返回布局，不变成带底色的大按钮。确认返回一次、关闭模式和焦点可达。 |
| [iOS · 成品按钮 :118](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L118) | 外层 State 管理玻璃光源；内层 Button 接收合并后的 style 和 event。 | 光源、追踪与透镜留在同一平台 State，终点改为真实 Div。测试 filled 和默认入口。 |
| [iOS · 输入清除 :257](../../../../packages/ios_ui/lib/src/components/form/text_field/index.dart#L257) | 输入内部的点击热区使用同一 tapRegionGroupId 相关机制与专属清除名称。 | 保持输入焦点、清空、onClear 和事件隔离，不能被嵌入的玻璃按钮抢焦点。 |
| [iOS · ActionSheet 操作 :217](../../../../packages/ios_ui/lib/src/presentation/action_sheet/index.dart#L217) | 处于 TouchAction 的跟手选择内，包含 block、disabled 与语义。 | 保留整行和行间滑选。滑过 A 在 B 抬起只执行 B；禁用项不能执行。 |
| [iOS · ActionSheet 取消 :238](../../../../packages/ios_ui/lib/src/presentation/action_sheet/index.dart#L238) | 与操作区分离，单独提供取消标签。 | 保留分区、宽度和 onCancel，不得误走选项回调。 |
| [iOS · 18 版 Alert :15](../../../../packages/ios_ui/lib/src/presentation/alert_dialog/ios18.dart#L15) | 经典按钮针对危险色、启用与 autofocus 设置独立样式。 | 别套 26 玻璃。核对默认操作、危险项、大字号和按键；26 另有显式 CupertinoButton。 |
| [Windows · 成品按钮 :56](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L56) | 由 ControlSkin 先算主题和主次，合并后再构造 Button。 | 去掉再分派，缓存仅存 Style。核对两颗按钮外部 style 不串、primary 不抢 Enter。 |
| [Windows · 命令链接 :132](../../../../packages/win_ui/lib/src/components/basic/command/index.dart#L132) | block 布局，标题和 note 合并成一个可读名称。 | 保留整行热区与标题层级，不改成普通对话框按钮，键盘与读屏同一动作。 |
| [Windows · 输入内按钮 :196](../../../../packages/win_ui/lib/src/components/form/input/index.dart#L196) | 内嵌操作带特定宽度、图标和语义。 | 保留输入区焦点和操作空间，不能套上 64/92 最小宽度。检查清除/密码相关路径。 |
| [Windows · 导航平铺项 :26](../../../../packages/win_ui/lib/src/components/navigation/navigation_tile/index.dart#L26) | 标题、摘要和 ExcludeSemantics 已处理，拥有外部焦点。 | 保留原布局、摘要和焦点，单次导航，不增加第二个焦点和重复朗读。 |

## 3. 公开回调和隐式类型依赖

### Tag 的关闭按钮不能简单换一个回调类型

- [TagState.buildCloseButton](../../../../packages/core_widgets/lib/src/base_widgets/basic/tag/tag.dart#L235) 的回调是 `Widget Function(Button item)?`。它接收对象，而不是只接收一个点击函数。现有 [Android Tag](../../../../packages/android_ui/lib/src/components/data/tag/index.dart#L188) 对它做波纹装饰。
- 在 Button 改为 StatefulWidget 后，回调里的 item 不再有 Div 扩展。不能通过 `as Div` 修复，也不能造一个自称兼容的 ButtonTarget 代替它。
- **需要选择**：接受破坏性版本，改为传真实 Div 并迁移显式类型的回调；或者保持旧回调，另找只对真实 Div 做装饰的位置。若第二条做不到又不能加 API，停下展示冲突。不要擅自添加第二个 builder。
- 先验证关闭热区与 Tag 主体各自的事件、禁用传播、跟手选择，以及任一外部 key 仍绑定预期节点。

### Table 不能照搬 Tag 的处理

- [Table 的扩展点](../../../../packages/core_widgets/lib/src/base_widgets/data/table/view.dart#L65) 是 `Widget Function(Button button)?`；[使用位置](../../../../packages/core_widgets/lib/src/base_widgets/data/table/cells.dart#L61) 创建箭头后再调用。[Android Table](../../../../packages/android_ui/lib/src/components/data/table/index.dart#L59) 只取 child、disabled、semanticLabel、event 构建 AndroidIconButton。
- 这里不像 Tag 那样直接调用 Div 扩展。不能为了改 Tag 连带更换 Table 的回调签名。要先验证“没有自定义 builder”时的默认图标热区是否被平台普通按钮扩宽；若会，单独确定默认路径的处理。
- 对照表格展开、全选、列排序和行点击四条路径。不要因为修复箭头把排序表头允许的冒泡一并禁掉。

### 仍然只需要事件或语义的调用

以下位置不需要创建完整 Button。删除静态工具前必须证明每个调用都有等价入口。保留工具也不等于保留 ButtonElement。

| 调用 | 当前所在位置 | 迁移条件 |
| --- | --- | --- |
| `wrapEvent` | [AndroidCard · card/index.dart:77](../../../../packages/android_ui/lib/src/components/basic/card/index.dart#L77) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapSemantics` | [AndroidCard · card/index.dart:104](../../../../packages/android_ui/lib/src/components/basic/card/index.dart#L104) | 保留名称、禁用和读屏等价性，核对失效回调 |
| `wrapEvent` | [_ClockState · time_picker/clock.dart:152](../../../../packages/android_ui/lib/src/components/form/time_picker/clock.dart#L152) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `createButtonElement` | [Button · button/button.dart:115](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L115) | 旧 Element 路径；只在新分派和回归测试通过后移除 |
| `wrapSemantics` | [ButtonElement · button/button.dart:155](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L155) | 旧 Element 路径；只在新分派和回归测试通过后移除 |
| `wrapSemantics` | [ButtonElement · button/button.dart:156](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L156) | 旧 Element 路径；只在新分派和回归测试通过后移除 |
| `wrapEvent` | [ButtonElement · button/button.dart:172](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L172) | 旧 Element 路径；只在新分派和回归测试通过后移除 |
| `wrapSemantics` | [ButtonElement · button/button.dart:178](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L178) | 旧 Element 路径；只在新分派和回归测试通过后移除 |
| `wrapEvent` | [_GroupBodyState · button_group/body.dart:148](../../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/body.dart#L148) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [PickerFieldState · picker/picker_field.dart:203](../../../../packages/core_widgets/lib/src/base_widgets/forms/picker/picker_field.dart#L203) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [SelectState · select/state.dart:581](../../../../packages/core_widgets/lib/src/base_widgets/forms/select/state.dart#L581) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [BottomTabBar · layout/bottom_tab_bar.dart:91](../../../../packages/core_widgets/lib/src/base_widgets/navigation/layout/bottom_tab_bar.dart#L91) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [MenuBarState · menu_bar/menu_bar.dart:284](../../../../packages/core_widgets/lib/src/base_widgets/overlays/menu_bar/menu_bar.dart#L284) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [WinToggleButton · action_button/index.dart:55](../../../../packages/win_ui/lib/src/components/basic/action_button/index.dart#L55) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [WinCommandButton · command/index.dart:86](../../../../packages/win_ui/lib/src/components/basic/command/index.dart#L86) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [WinHyperlink · hyperlink/index.dart:25](../../../../packages/win_ui/lib/src/components/basic/hyperlink/index.dart#L25) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [WinComboBox · combo_box/index.dart:204](../../../../packages/win_ui/lib/src/components/form/combo_box/index.dart#L204) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [_ProjectState · ide/panels.dart:138](../../../../example/lib/src/examples/ide/panels.dart#L138) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapEvent` | [_RideArticleState · pages/rich_text.dart:280](../../../../example/lib/src/pages/rich_text.dart#L280) | 保留键盘策略与当前控件自身的业务语义，不另套成品按钮 |
| `wrapSemantics` | [_RideArticleState · pages/rich_text.dart:281](../../../../example/lib/src/pages/rich_text.dart#L281) | 保留名称、禁用和读屏等价性，核对失效回调 |
| `wrapSemantics` | [test/time_picker_viewport_test.dart:49](../../../../packages/android_ui/test/time_picker_viewport_test.dart#L49) | 保留名称、禁用和读屏等价性，核对失效回调 |

## 4. withRipple 的接收者

[AndroidRippleExt](../../../../packages/android_ui/lib/src/commons/ripple/index.dart#L17) 定义在 Div 上。下列行号是方法调用表达式的起始位置，链式调用可跨行。Button 类型是**编译破坏点**，Div/Card 类型是**不可连带改动的对照**。

| 解析出的接收者 | 位置 | 需要做什么 |
| --- | --- | --- |
| `Div` | [commons/row_ink.dart:147](../../../../packages/android_ui/lib/src/commons/row_ink.dart#L147) | 本次不改；确认只装饰一次 |
| `Div` | [commons/row_ink.dart:148](../../../../packages/android_ui/lib/src/commons/row_ink.dart#L148) | 本次不改；确认只装饰一次 |
| `Div` | [components/basic/button/index.dart:56](../../../../packages/android_ui/lib/src/components/basic/button/index.dart#L56) | 检查调用者传入值；局部 decorate 的形参是 Div |
| `Div` | [components/basic/button_group/index.dart:137](../../../../packages/android_ui/lib/src/components/basic/button_group/index.dart#L137) | 本次不改；确认只装饰一次 |
| `Card` | [components/basic/card/index.dart:110](../../../../packages/android_ui/lib/src/components/basic/card/index.dart#L110) | 本次不改；确认只装饰一次 |
| `Button` | [components/basic/icon_button/index.dart:79](../../../../packages/android_ui/lib/src/components/basic/icon_button/index.dart#L79) | 迁移到真实的 Div，不能重复安装 |
| `Div` | [components/data/table/index.dart:66](../../../../packages/android_ui/lib/src/components/data/table/index.dart#L66) | 本次不改；确认只装饰一次 |
| `Div` | [components/data/tag/index.dart:148](../../../../packages/android_ui/lib/src/components/data/tag/index.dart#L148) | 本次不改；确认只装饰一次 |
| `Button` | [components/data/tag/index.dart:202](../../../../packages/android_ui/lib/src/components/data/tag/index.dart#L202) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [components/feedback/message/index.dart:101](../../../../packages/android_ui/lib/src/components/feedback/message/index.dart#L101) | 迁移到真实的 Div，不能重复安装 |
| `Div` | [components/form/checkbox/index.dart:108](../../../../packages/android_ui/lib/src/components/form/checkbox/index.dart#L108) | 本次不改；确认只装饰一次 |
| `Button` | [components/form/date_picker/calendar.dart:47](../../../../packages/android_ui/lib/src/components/form/date_picker/calendar.dart#L47) | 迁移到真实的 Div，不能重复安装 |
| `Div` | [components/form/date_picker/calendar.dart:133](../../../../packages/android_ui/lib/src/components/form/date_picker/calendar.dart#L133) | 本次不改；确认只装饰一次 |
| `Div` | [components/form/radio/index.dart:91](../../../../packages/android_ui/lib/src/components/form/radio/index.dart#L91) | 本次不改；确认只装饰一次 |
| `Div` | [components/form/switch/index.dart:82](../../../../packages/android_ui/lib/src/components/form/switch/index.dart#L82) | 本次不改；确认只装饰一次 |
| `Button` | [components/form/time_picker/clock.dart:126](../../../../packages/android_ui/lib/src/components/form/time_picker/clock.dart#L126) | 迁移到真实的 Div，不能重复安装 |
| `Div` | [components/form/time_picker/clock.dart:149](../../../../packages/android_ui/lib/src/components/form/time_picker/clock.dart#L149) | 本次不改；确认只装饰一次 |
| `Div` | [components/layout/bottom_tab_bar/m2.dart:32](../../../../packages/android_ui/lib/src/components/layout/bottom_tab_bar/m2.dart#L32) | 本次不改；确认只装饰一次 |
| `Div` | [components/layout/bottom_tab_bar/m3.dart:30](../../../../packages/android_ui/lib/src/components/layout/bottom_tab_bar/m3.dart#L30) | 本次不改；确认只装饰一次 |
| `Div` | [components/mobile/picker/index.dart:43](../../../../packages/android_ui/lib/src/components/mobile/picker/index.dart#L43) | 本次不改；确认只装饰一次 |
| `Div` | [components/navigation/tabs/index.dart:54](../../../../packages/android_ui/lib/src/components/navigation/tabs/index.dart#L54) | 本次不改；确认只装饰一次 |
| `Button` | [docs/lib/examples/android_ui/ripple.dart:31](../../../../docs/lib/examples/android_ui/ripple.dart#L31) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [docs/lib/examples/android_ui/theme.dart:84](../../../../docs/lib/examples/android_ui/theme.dart#L84) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/example/lib/src/examples/button_variants.dart:89](../../../../packages/android_ui/example/lib/src/examples/button_variants.dart#L89) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/android_button_test.dart:143](../../../../packages/android_ui/test/android_button_test.dart#L143) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/android_button_test.dart:147](../../../../packages/android_ui/test/android_button_test.dart#L147) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/android_button_test.dart:152](../../../../packages/android_ui/test/android_button_test.dart#L152) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/android_button_test.dart:233](../../../../packages/android_ui/test/android_button_test.dart#L233) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/android_button_test.dart:251](../../../../packages/android_ui/test/android_button_test.dart#L251) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/android_button_test.dart:279](../../../../packages/android_ui/test/android_button_test.dart#L279) | 迁移到真实的 Div，不能重复安装 |
| `Button` | [packages/android_ui/test/src/components/basic/button_test.dart:28](../../../../packages/android_ui/test/src/components/basic/button_test.dart#L28) | 迁移到真实的 Div，不能重复安装 |

### 主题变量不是工厂

当前四库直接读 `getVar<ButtonThemeData>(Tokens.button)` 的位置：[button/m2.dart:7](../../../../packages/android_ui/lib/src/components/basic/button/m2.dart#L7)、[button/m3.dart:7](../../../../packages/android_ui/lib/src/components/basic/button/m3.dart#L7)、[dialog_confirm/index.dart:96](../../../../packages/android_ui/lib/src/components/feedback/dialog_confirm/index.dart#L96)、[input/appearance.dart:121](../../../../packages/android_ui/lib/src/components/form/input/appearance.dart#L121)、[button/style.dart:26](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/style.dart#L26)、[button_group/body.dart:122](../../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/body.dart#L122)、[button/index.dart:114](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L114)。还要查合并和别名：[基础按钮组](../../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/body.dart#L122) 将主题放入 item state，Android 的组外观、分隔线也会读取。只查包含 getVar 的行会漏掉这些下游。

主题的配置来源：[app/m2.dart:69](../../../../packages/android_ui/lib/src/app/m2.dart#L69)、[app/m2.dart:90](../../../../packages/android_ui/lib/src/app/m2.dart#L90)、[app/m3.dart:18](../../../../packages/android_ui/lib/src/app/m3.dart#L18)、[app/m3.dart:121](../../../../packages/android_ui/lib/src/app/m3.dart#L121)、[app/index.dart:59](../../../../packages/ios_ui/lib/src/app/index.dart#L59)。生成的 copyWith / merge 不是新的配置来源。删除主题时不能简单移除非空断言，尺寸、文字、暗色面板与相邻描边仍需提供等价数据。

## 5. 三端专用构造入口的下游

按解析后的类型分组，位置均在四包 lib 内。不要只处理普通 Button 然后删除这些入口。变体参数是这一组调用**实际传入**的参数，并不代表所有参数组合。

| 入口 | 位置（同文件多处分别列行） | 使用的参数（去重） |
| --- | --- | --- |
| [AndroidButton](../../../../packages/android_ui/lib/src/components/basic/button/index.dart#L11) | [components/feedback/dialog_confirm/index.dart:183](../../../../packages/android_ui/lib/src/components/feedback/dialog_confirm/index.dart#L183) | variant、minTapHeight、style、type、loading、disabled、onTap、child |
| [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [components/feedback/notice/index.dart:168](../../../../packages/ios_ui/lib/src/components/feedback/notice/index.dart#L168) | onTap、style、child |
| [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [components/form/calendar/index.dart:148](../../../../packages/ios_ui/lib/src/components/form/calendar/index.dart#L148) | semanticLabel、disabled、onTap、style、child |
| [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [components/form/picker_field/index.dart:309](../../../../packages/ios_ui/lib/src/components/form/picker_field/index.dart#L309)、[312 .filled](../../../../packages/ios_ui/lib/src/components/form/picker_field/index.dart#L312) | onTap、child |
| [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [components/navigation/navigation_bar/index.dart:124](../../../../packages/ios_ui/lib/src/components/navigation/navigation_bar/index.dart#L124) | onTap、semanticLabel、style、child |
| [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [menus/menu/index.dart:153](../../../../packages/ios_ui/lib/src/menus/menu/index.dart#L153) | semanticLabel、style、disabled、onTap、child |
| [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [presentation/alert_dialog/ios26.dart:17 .filled](../../../../packages/ios_ui/lib/src/presentation/alert_dialog/ios26.dart#L17)、[25](../../../../packages/ios_ui/lib/src/presentation/alert_dialog/ios26.dart#L25) | disabled、autofocus、semanticLabel、style、onTap、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [components/basic/keycap/index.dart:77](../../../../packages/win_ui/lib/src/components/basic/keycap/index.dart#L77) | onTap、disabled、semanticLabel、focusNode、style、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [components/basic/repeat_button/index.dart:62](../../../../packages/win_ui/lib/src/components/basic/repeat_button/index.dart#L62) | focusNode、disabled、semanticLabel、style、event、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [components/feedback/flyout/index.dart:193](../../../../packages/win_ui/lib/src/components/feedback/flyout/index.dart#L193) | primary、onTap、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [components/form/color_picker/index.dart:42](../../../../packages/win_ui/lib/src/components/form/color_picker/index.dart#L42)、[48](../../../../packages/win_ui/lib/src/components/form/color_picker/index.dart#L48) | primary、disabled、onTap、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [components/form/date_time_picker/index.dart:173](../../../../packages/win_ui/lib/src/components/form/date_time_picker/index.dart#L173)、[174](../../../../packages/win_ui/lib/src/components/form/date_time_picker/index.dart#L174) | primary、onTap、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/dialog/index.dart:74](../../../../packages/win_ui/lib/src/windows/dialog/index.dart#L74)、[75](../../../../packages/win_ui/lib/src/windows/dialog/index.dart#L75)、[124](../../../../packages/win_ui/lib/src/windows/dialog/index.dart#L124)、[188](../../../../packages/win_ui/lib/src/windows/dialog/index.dart#L188)、[189](../../../../packages/win_ui/lib/src/windows/dialog/index.dart#L189) | autofocus、onTap、child、primary |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/dialog_units/index.dart:85](../../../../packages/win_ui/lib/src/windows/dialog_units/index.dart#L85)、[91](../../../../packages/win_ui/lib/src/windows/dialog_units/index.dart#L91) | disabled、onTap、child、style |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/file_dialog/index.dart:161](../../../../packages/win_ui/lib/src/windows/file_dialog/index.dart#L161)、[169](../../../../packages/win_ui/lib/src/windows/file_dialog/index.dart#L169) | key、onTap、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/find_replace/index.dart:229](../../../../packages/win_ui/lib/src/windows/find_replace/index.dart#L229)、[237](../../../../packages/win_ui/lib/src/windows/find_replace/index.dart#L237)、[244](../../../../packages/win_ui/lib/src/windows/find_replace/index.dart#L244)、[252](../../../../packages/win_ui/lib/src/windows/find_replace/index.dart#L252) | key、disabled、child、onTap、style |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/font_dialog/index.dart:172](../../../../packages/win_ui/lib/src/windows/font_dialog/index.dart#L172)、[178](../../../../packages/win_ui/lib/src/windows/font_dialog/index.dart#L178) | disabled、onTap、child、style |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/print_dialog/index.dart:184](../../../../packages/win_ui/lib/src/windows/print_dialog/index.dart#L184) | child、onTap、style |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/property_sheet/index.dart:135](../../../../packages/win_ui/lib/src/windows/property_sheet/index.dart#L135)、[136](../../../../packages/win_ui/lib/src/windows/property_sheet/index.dart#L136)、[137](../../../../packages/win_ui/lib/src/windows/property_sheet/index.dart#L137) | autofocus、onTap、child、disabled |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/task_dialog/index.dart:179](../../../../packages/win_ui/lib/src/windows/task_dialog/index.dart#L179) | autofocus、primary、disabled、onTap、style、child |
| [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) | [windows/wizard/index.dart:225](../../../../packages/win_ui/lib/src/windows/wizard/index.dart#L225)、[226](../../../../packages/win_ui/lib/src/windows/wizard/index.dart#L226)、[237](../../../../packages/win_ui/lib/src/windows/wizard/index.dart#L237) | disabled、onTap、child、autofocus、primary |

## 6. 非产品库中的直接使用

用途：定位示例和测试影响，**不是**批量改名清单。先看未传 style 的调用（可能依赖默认外观），再看带 block、semanticLabel、焦点或手势的调用。行号均属于原快照。

| 文件 | 直接构造行 | 其中未传 style | 特别核对 |
| --- | --- | ---: | --- |
| [docs/lib/examples/android_ui/ripple.dart](../../../../docs/lib/examples/android_ui/ripple.dart) | [31](../../../../docs/lib/examples/android_ui/ripple.dart#L31) | 0 | withRipple |
| [docs/lib/examples/android_ui/theme.dart](../../../../docs/lib/examples/android_ui/theme.dart) | [84](../../../../docs/lib/examples/android_ui/theme.dart#L84) | 1 | withRipple |
| [docs/lib/examples/base_widgets/badge.dart](../../../../docs/lib/examples/base_widgets/badge.dart) | [53](../../../../docs/lib/examples/base_widgets/badge.dart#L53)、[54](../../../../docs/lib/examples/base_widgets/badge.dart#L54) | 2 | — |
| [docs/lib/examples/base_widgets/button_expand.dart](../../../../docs/lib/examples/base_widgets/button_expand.dart) | [56](../../../../docs/lib/examples/base_widgets/button_expand.dart#L56) | 0 | block |
| [docs/lib/examples/base_widgets/button_states.dart](../../../../docs/lib/examples/base_widgets/button_states.dart) | [71](../../../../docs/lib/examples/base_widgets/button_states.dart#L71) | 0 | disabled、block |
| [docs/lib/examples/base_widgets/button.dart](../../../../docs/lib/examples/base_widgets/button.dart) | [23](../../../../docs/lib/examples/base_widgets/button.dart#L23) | 1 | — |
| [docs/lib/examples/base_widgets/canvas.dart](../../../../docs/lib/examples/base_widgets/canvas.dart) | [43](../../../../docs/lib/examples/base_widgets/canvas.dart#L43)、[44](../../../../docs/lib/examples/base_widgets/canvas.dart#L44)、[45](../../../../docs/lib/examples/base_widgets/canvas.dart#L45)、[46](../../../../docs/lib/examples/base_widgets/canvas.dart#L46) | 4 | — |
| [docs/lib/examples/base_widgets/dialog.dart](../../../../docs/lib/examples/base_widgets/dialog.dart) | [24](../../../../docs/lib/examples/base_widgets/dialog.dart#L24)、[54](../../../../docs/lib/examples/base_widgets/dialog.dart#L54) | 2 | — |
| [docs/lib/examples/base_widgets/drawer.dart](../../../../docs/lib/examples/base_widgets/drawer.dart) | [39](../../../../docs/lib/examples/base_widgets/drawer.dart#L39)、[71](../../../../docs/lib/examples/base_widgets/drawer.dart#L71)、[102](../../../../docs/lib/examples/base_widgets/drawer.dart#L102)、[107](../../../../docs/lib/examples/base_widgets/drawer.dart#L107)、[126](../../../../docs/lib/examples/base_widgets/drawer.dart#L126) | 3 | disabled |
| [docs/lib/examples/base_widgets/dropdown.dart](../../../../docs/lib/examples/base_widgets/dropdown.dart) | [61](../../../../docs/lib/examples/base_widgets/dropdown.dart#L61) | 0 | semanticLabel |
| [docs/lib/examples/base_widgets/folders.dart](../../../../docs/lib/examples/base_widgets/folders.dart) | [39](../../../../docs/lib/examples/base_widgets/folders.dart#L39)、[40](../../../../docs/lib/examples/base_widgets/folders.dart#L40) | 2 | — |
| [docs/lib/examples/base_widgets/form.dart](../../../../docs/lib/examples/base_widgets/form.dart) | [40](../../../../docs/lib/examples/base_widgets/form.dart#L40) | 1 | — |
| [docs/lib/examples/base_widgets/number.dart](../../../../docs/lib/examples/base_widgets/number.dart) | [64](../../../../docs/lib/examples/base_widgets/number.dart#L64) | 0 | — |
| [docs/lib/examples/base_widgets/skeleton.dart](../../../../docs/lib/examples/base_widgets/skeleton.dart) | [96](../../../../docs/lib/examples/base_widgets/skeleton.dart#L96) | 1 | disabled |
| [docs/lib/examples/base_widgets/table_notes.dart](../../../../docs/lib/examples/base_widgets/table_notes.dart) | [70](../../../../docs/lib/examples/base_widgets/table_notes.dart#L70) | 0 | — |
| [docs/lib/examples/base_widgets/table_stock.dart](../../../../docs/lib/examples/base_widgets/table_stock.dart) | [67](../../../../docs/lib/examples/base_widgets/table_stock.dart#L67)、[72](../../../../docs/lib/examples/base_widgets/table_stock.dart#L72)、[78](../../../../docs/lib/examples/base_widgets/table_stock.dart#L78)、[106](../../../../docs/lib/examples/base_widgets/table_stock.dart#L106) | 0 | — |
| [docs/lib/examples/base_widgets/textarea.dart](../../../../docs/lib/examples/base_widgets/textarea.dart) | [41](../../../../docs/lib/examples/base_widgets/textarea.dart#L41) | 1 | — |
| [docs/lib/examples/base_widgets/validation.dart](../../../../docs/lib/examples/base_widgets/validation.dart) | [107](../../../../docs/lib/examples/base_widgets/validation.dart#L107)、[120](../../../../docs/lib/examples/base_widgets/validation.dart#L120) | 0 | — |
| [docs/lib/examples/base_widgets/watermark.dart](../../../../docs/lib/examples/base_widgets/watermark.dart) | [31](../../../../docs/lib/examples/base_widgets/watermark.dart#L31) | 0 | — |
| [docs/lib/examples/cores/bars.dart](../../../../docs/lib/examples/cores/bars.dart) | [64](../../../../docs/lib/examples/cores/bars.dart#L64) | 0 | — |
| [docs/lib/examples/cores/changes.dart](../../../../docs/lib/examples/cores/changes.dart) | [49](../../../../docs/lib/examples/cores/changes.dart#L49)、[50](../../../../docs/lib/examples/cores/changes.dart#L50)、[55](../../../../docs/lib/examples/cores/changes.dart#L55) | 3 | disabled |
| [docs/lib/examples/cores/checkpoint.dart](../../../../docs/lib/examples/cores/checkpoint.dart) | [53](../../../../docs/lib/examples/cores/checkpoint.dart#L53)、[59](../../../../docs/lib/examples/cores/checkpoint.dart#L59) | 0 | disabled |
| [docs/lib/examples/cores/directions.dart](../../../../docs/lib/examples/cores/directions.dart) | [53](../../../../docs/lib/examples/cores/directions.dart#L53) | 0 | — |
| [docs/lib/examples/cores/document.dart](../../../../docs/lib/examples/cores/document.dart) | [30](../../../../docs/lib/examples/cores/document.dart#L30)、[31](../../../../docs/lib/examples/cores/document.dart#L31)、[32](../../../../docs/lib/examples/cores/document.dart#L32) | 3 | — |
| [docs/lib/examples/cores/draft.dart](../../../../docs/lib/examples/cores/draft.dart) | [44](../../../../docs/lib/examples/cores/draft.dart#L44)、[69](../../../../docs/lib/examples/cores/draft.dart#L69) | 1 | disabled |
| [docs/lib/examples/cores/fields.dart](../../../../docs/lib/examples/cores/fields.dart) | [62](../../../../docs/lib/examples/cores/fields.dart#L62) | 1 | — |
| [docs/lib/examples/cores/find.dart](../../../../docs/lib/examples/cores/find.dart) | [65](../../../../docs/lib/examples/cores/find.dart#L65)、[71](../../../../docs/lib/examples/cores/find.dart#L71)、[77](../../../../docs/lib/examples/cores/find.dart#L77) | 0 | disabled |
| [docs/lib/examples/cores/inline.dart](../../../../docs/lib/examples/cores/inline.dart) | [39](../../../../docs/lib/examples/cores/inline.dart#L39)、[43](../../../../docs/lib/examples/cores/inline.dart#L43) | 2 | — |
| [docs/lib/examples/cores/manual.dart](../../../../docs/lib/examples/cores/manual.dart) | [28](../../../../docs/lib/examples/cores/manual.dart#L28)、[76](../../../../docs/lib/examples/cores/manual.dart#L76)、[80](../../../../docs/lib/examples/cores/manual.dart#L80) | 2 | — |
| [docs/lib/examples/cores/presence.dart](../../../../docs/lib/examples/cores/presence.dart) | [25](../../../../docs/lib/examples/cores/presence.dart#L25) | 1 | — |
| [docs/lib/examples/demo_panel.dart](../../../../docs/lib/examples/demo_panel.dart) | [26](../../../../docs/lib/examples/demo_panel.dart#L26) | 0 | disabled |
| [docs/lib/examples/div/performance.dart](../../../../docs/lib/examples/div/performance.dart) | [191](../../../../docs/lib/examples/div/performance.dart#L191) | 0 | — |
| [docs/lib/examples/scroll/performance.dart](../../../../docs/lib/examples/scroll/performance.dart) | [277](../../../../docs/lib/examples/scroll/performance.dart#L277) | 0 | disabled |
| [example/lib/src/examples/ide/chrome.dart](../../../../example/lib/src/examples/ide/chrome.dart) | [96](../../../../example/lib/src/examples/ide/chrome.dart#L96) | 0 | semanticLabel |
| [example/lib/src/examples/ide/panels.dart](../../../../example/lib/src/examples/ide/panels.dart) | [57](../../../../example/lib/src/examples/ide/panels.dart#L57)、[209](../../../../example/lib/src/examples/ide/panels.dart#L209) | 0 | — |
| [example/lib/src/examples/ide/preview.dart](../../../../example/lib/src/examples/ide/preview.dart) | [45](../../../../example/lib/src/examples/ide/preview.dart#L45) | 0 | — |
| [example/lib/src/pages/dafeiyu_ui.dart](../../../../example/lib/src/pages/dafeiyu_ui.dart) | [144](../../../../example/lib/src/pages/dafeiyu_ui.dart#L144)、[151](../../../../example/lib/src/pages/dafeiyu_ui.dart#L151)、[324](../../../../example/lib/src/pages/dafeiyu_ui.dart#L324)、[336](../../../../example/lib/src/pages/dafeiyu_ui.dart#L336)、[826](../../../../example/lib/src/pages/dafeiyu_ui.dart#L826)、[838](../../../../example/lib/src/pages/dafeiyu_ui.dart#L838)、[850](../../../../example/lib/src/pages/dafeiyu_ui.dart#L850)、[862](../../../../example/lib/src/pages/dafeiyu_ui.dart#L862)、[874](../../../../example/lib/src/pages/dafeiyu_ui.dart#L874)、[891](../../../../example/lib/src/pages/dafeiyu_ui.dart#L891) | 0 | disabled |
| [example/lib/src/pages/drawer.dart](../../../../example/lib/src/pages/drawer.dart) | [65](../../../../example/lib/src/pages/drawer.dart#L65) | 0 | — |
| [example/lib/src/pages/editor.dart](../../../../example/lib/src/pages/editor.dart) | [104](../../../../example/lib/src/pages/editor.dart#L104) | 0 | disabled |
| [example/lib/src/pages/example_page.dart](../../../../example/lib/src/pages/example_page.dart) | [26](../../../../example/lib/src/pages/example_page.dart#L26) | 0 | semanticLabel |
| [example/lib/src/pages/input.dart](../../../../example/lib/src/pages/input.dart) | [147](../../../../example/lib/src/pages/input.dart#L147) | 0 | disabled、semanticLabel |
| [example/lib/src/pages/large_editor.dart](../../../../example/lib/src/pages/large_editor.dart) | [67](../../../../example/lib/src/pages/large_editor.dart#L67) | 0 | — |
| [example/lib/src/pages/pelican_bike/index.dart](../../../../example/lib/src/pages/pelican_bike/index.dart) | [317](../../../../example/lib/src/pages/pelican_bike/index.dart#L317) | 0 | semanticLabel |
| [example/lib/src/pages/rich_text.dart](../../../../example/lib/src/pages/rich_text.dart) | [45](../../../../example/lib/src/pages/rich_text.dart#L45)、[203](../../../../example/lib/src/pages/rich_text.dart#L203) | 0 | semanticLabel |
| [example/lib/src/pages/style_transition/dialog.dart](../../../../example/lib/src/pages/style_transition/dialog.dart) | [81](../../../../example/lib/src/pages/style_transition/dialog.dart#L81) | 0 | — |
| [example/lib/src/pages/style_transition/element_dialog_content.dart](../../../../example/lib/src/pages/style_transition/element_dialog_content.dart) | [62](../../../../example/lib/src/pages/style_transition/element_dialog_content.dart#L62)、[63](../../../../example/lib/src/pages/style_transition/element_dialog_content.dart#L63) | 0 | — |
| [example/lib/src/pages/style_transition/index.dart](../../../../example/lib/src/pages/style_transition/index.dart) | [51](../../../../example/lib/src/pages/style_transition/index.dart#L51)、[57](../../../../example/lib/src/pages/style_transition/index.dart#L57)、[63](../../../../example/lib/src/pages/style_transition/index.dart#L63)、[99](../../../../example/lib/src/pages/style_transition/index.dart#L99) | 0 | disabled |
| [example/lib/src/pages/style_transition/messages.dart](../../../../example/lib/src/pages/style_transition/messages.dart) | [75](../../../../example/lib/src/pages/style_transition/messages.dart#L75)、[83](../../../../example/lib/src/pages/style_transition/messages.dart#L83) | 0 | — |
| [packages/android_ui/example/lib/src/examples/button_variants.dart](../../../../packages/android_ui/example/lib/src/examples/button_variants.dart) | [89](../../../../packages/android_ui/example/lib/src/examples/button_variants.dart#L89) | 0 | withRipple |
| [packages/android_ui/test/android_button_test.dart](../../../../packages/android_ui/test/android_button_test.dart) | [132](../../../../packages/android_ui/test/android_button_test.dart#L132)、[228](../../../../packages/android_ui/test/android_button_test.dart#L228)、[244](../../../../packages/android_ui/test/android_button_test.dart#L244)、[270](../../../../packages/android_ui/test/android_button_test.dart#L270) | 0 | event、autofocus、block、semanticLabel、withRipple |
| [packages/android_ui/test/src/components/basic/button_test.dart](../../../../packages/android_ui/test/src/components/basic/button_test.dart) | [28](../../../../packages/android_ui/test/src/components/basic/button_test.dart#L28) | 1 | withRipple |
| [packages/benchmarks/lib/particles.dart](../../../../packages/benchmarks/lib/particles.dart) | [215](../../../../packages/benchmarks/lib/particles.dart#L215)、[257](../../../../packages/benchmarks/lib/particles.dart#L257) | 0 | semanticLabel |
| [packages/core_widgets/test/base_widgets_test.dart](../../../../packages/core_widgets/test/base_widgets_test.dart) | [16](../../../../packages/core_widgets/test/base_widgets_test.dart#L16)、[17](../../../../packages/core_widgets/test/base_widgets_test.dart#L17) | 0 | disabled |
| [packages/core_widgets/test/imports_test.dart](../../../../packages/core_widgets/test/imports_test.dart) | [71](../../../../packages/core_widgets/test/imports_test.dart#L71) | 1 | — |
| [packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart) | [43](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L43)、[45](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L45)、[46](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L46)、[66](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L66)、[101](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L101)、[146](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L146)、[147](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L147)、[152](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L152)、[214](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L214)、[233](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L233)、[257](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L257)、[281](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L281)、[298](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L298)、[326](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart#L326) | 9 | event、block、disabled、selected、autofocus、semanticLabel、focusNode |
| [packages/core_widgets/test/src/base_widgets/basic/button_focus_test.dart](../../../../packages/core_widgets/test/src/base_widgets/basic/button_focus_test.dart) | [26](../../../../packages/core_widgets/test/src/base_widgets/basic/button_focus_test.dart#L26)、[74](../../../../packages/core_widgets/test/src/base_widgets/basic/button_focus_test.dart#L74) | 2 | focusNode |
| [packages/core_widgets/test/src/base_widgets/basic/button_keyboard_test.dart](../../../../packages/core_widgets/test/src/base_widgets/basic/button_keyboard_test.dart) | [27](../../../../packages/core_widgets/test/src/base_widgets/basic/button_keyboard_test.dart#L27) | 0 | focusNode、disabled、event |
| [packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart) | [16](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L16)、[37](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L37)、[67](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L67)、[93](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L93)、[110](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L110)、[114](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L114)、[138](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L138)、[142](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L142)、[143](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L143)、[144](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart#L144) | 4 | disabled、block |
| [packages/core_widgets/test/src/base_widgets/basic/card_test.dart](../../../../packages/core_widgets/test/src/base_widgets/basic/card_test.dart) | [54](../../../../packages/core_widgets/test/src/base_widgets/basic/card_test.dart#L54)、[148](../../../../packages/core_widgets/test/src/base_widgets/basic/card_test.dart#L148)、[191](../../../../packages/core_widgets/test/src/base_widgets/basic/card_test.dart#L191) | 3 | focusNode |
| [packages/core_widgets/test/src/base_widgets/basic/loading_test.dart](../../../../packages/core_widgets/test/src/base_widgets/basic/loading_test.dart) | [12](../../../../packages/core_widgets/test/src/base_widgets/basic/loading_test.dart#L12) | 0 | — |
| [packages/core_widgets/test/src/base_widgets/data/list_tile_test.dart](../../../../packages/core_widgets/test/src/base_widgets/data/list_tile_test.dart) | [150](../../../../packages/core_widgets/test/src/base_widgets/data/list_tile_test.dart#L150)、[179](../../../../packages/core_widgets/test/src/base_widgets/data/list_tile_test.dart#L179) | 2 | focusNode |
| [packages/core_widgets/test/src/base_widgets/forms/button_group_test.dart](../../../../packages/core_widgets/test/src/base_widgets/forms/button_group_test.dart) | [37](../../../../packages/core_widgets/test/src/base_widgets/forms/button_group_test.dart#L37) | 1 | — |
| [packages/core_widgets/test/src/base_widgets/forms/input_test.dart](../../../../packages/core_widgets/test/src/base_widgets/forms/input_test.dart) | [124](../../../../packages/core_widgets/test/src/base_widgets/forms/input_test.dart#L124) | 0 | event |
| [packages/core_widgets/test/src/base_widgets/forms/radio_test.dart](../../../../packages/core_widgets/test/src/base_widgets/forms/radio_test.dart) | [55](../../../../packages/core_widgets/test/src/base_widgets/forms/radio_test.dart#L55)、[79](../../../../packages/core_widgets/test/src/base_widgets/forms/radio_test.dart#L79) | 0 | focusNode |
| [packages/core_widgets/test/src/base_widgets/navigation/layout/app_bar_test.dart](../../../../packages/core_widgets/test/src/base_widgets/navigation/layout/app_bar_test.dart) | [221](../../../../packages/core_widgets/test/src/base_widgets/navigation/layout/app_bar_test.dart#L221) | 1 | — |
| [packages/core_widgets/test/src/base_widgets/overlays/dropdown_test.dart](../../../../packages/core_widgets/test/src/base_widgets/overlays/dropdown_test.dart) | [80](../../../../packages/core_widgets/test/src/base_widgets/overlays/dropdown_test.dart#L80)、[151](../../../../packages/core_widgets/test/src/base_widgets/overlays/dropdown_test.dart#L151) | 2 | — |
| [packages/core_widgets/test/src/base_widgets/overlays/menu_bar_test.dart](../../../../packages/core_widgets/test/src/base_widgets/overlays/menu_bar_test.dart) | [191](../../../../packages/core_widgets/test/src/base_widgets/overlays/menu_bar_test.dart#L191) | 1 | focusNode |
| [packages/core_widgets/test/src/base_widgets/overlays/notice_test.dart](../../../../packages/core_widgets/test/src/base_widgets/overlays/notice_test.dart) | [120](../../../../packages/core_widgets/test/src/base_widgets/overlays/notice_test.dart#L120)、[252](../../../../packages/core_widgets/test/src/base_widgets/overlays/notice_test.dart#L252)、[289](../../../../packages/core_widgets/test/src/base_widgets/overlays/notice_test.dart#L289) | 2 | focusNode、semanticLabel |
| [packages/core_widgets/test/src/base_widgets/overlays/popup_menu_test.dart](../../../../packages/core_widgets/test/src/base_widgets/overlays/popup_menu_test.dart) | [245](../../../../packages/core_widgets/test/src/base_widgets/overlays/popup_menu_test.dart#L245) | 0 | — |
| [packages/core_widgets/test/src/base_widgets/overlays/tooltip_test.dart](../../../../packages/core_widgets/test/src/base_widgets/overlays/tooltip_test.dart) | [20](../../../../packages/core_widgets/test/src/base_widgets/overlays/tooltip_test.dart#L20) | 0 | focusNode |
| [packages/core_widgets/test/src/cores/component/app_test.dart](../../../../packages/core_widgets/test/src/cores/component/app_test.dart) | [61](../../../../packages/core_widgets/test/src/cores/component/app_test.dart#L61)、[91](../../../../packages/core_widgets/test/src/cores/component/app_test.dart#L91)、[105](../../../../packages/core_widgets/test/src/cores/component/app_test.dart#L105) | 3 | — |

## 7. 复查时不要遗漏的类型关系

- [导入边界](../../../../packages/core_widgets/test/imports_test.dart#L71) 当前证明 Button 是 Div。未来若获准改变此关系，改为证明 Button 是 StatefulWidget，实际构建的交互节点是 Div；不要改弱同文件的层级检查。
- [元素工厂测试](../../../../packages/core_widgets/test/src/cores/component/app_test.dart#L7) 目前自定义 Element 注册交互监听，不能只改类名。要保留挂载、参数更新、计数、点击、销毁和只允许一次初始化的语义。
- `find.byType(Button)` 找到的将是声明节点，不再是 DivElement。区分读取声明、读取 State、读取实际 RenderDiv、读屏语义、测热区五种需求。不能把所有 finder 一律换成 `find.byType(Div).first`。
- 本表不包含 Markdown 中的 Dart 片段。发布前检索 `ButtonElement`、`ButtonFactory`、`ButtonThemeData`、`Tokens.button`、`withRipple` 和回调类型，并检查实际编译的 docs/lib 预览。
- 行号变化先重跑定位，不以此表作为对旧提交的补丁。下一个检查步骤见[分阶段验收](04-migration.md)。
