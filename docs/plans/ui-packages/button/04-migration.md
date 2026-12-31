# 如果要改 Button，逐项怎么证明没把行为改坏

[范围和确认项](00-scope.md) · [组件差异](02-families.md) · [全部直接构造位置](03-button-uses.md) · [六组实测](05-probe.md)

**这里是对现有实现的验收要求，不是批准书。** 先核实本次目标：只验证示例、只迁移 Button，还是删除旧品牌声明并全量替换。三者涉及的文件和 API 不同。不能从一份草案推断用户授权了另一份。以下不规定必须保留两套入口，也不默认允许删除旧入口。

## 1. 先拿调用代码和签名核对

现有未命名构造的逐参数对照，来自工作区解析结果。表中的 — 表示没有这个命名参数，不代表默认值为 false。onTap 显示为解析后的函数类型，源码使用 EventHandler。iOS 的 filled 是另一个具名构造，不是 bool 参数。

| 命名参数 | [Button](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L73) | [AndroidButton](../../../../packages/android_ui/lib/src/components/basic/button/index.dart#L11) | [CupertinoButton](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L16) | [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L13) |
| --- | --- | --- | --- | --- |
| `key` | `Key?` | `Key?` | `Key?` | `Key?` |
| `style` | `Style?` | `Style?` | `Style?` | `Style?` |
| `event` | `Event?` | `Event?` | `Event?` | `Event?` |
| `onTap` | `void Function(TapEventDetails)?` | `void Function(TapEventDetails)?` | `void Function(TapEventDetails)?` | `void Function(TapEventDetails)?` |
| `disabled` | `bool` = `false` | `bool` = `false` | `bool` = `false` | `bool` = `false` |
| `selected` | `bool?` | — | — | — |
| `block` | `bool` = `false` | `bool` = `false` | `bool` = `false` | `bool` = `false` |
| `autofocus` | `bool` = `false` | `bool` = `false` | `bool` = `false` | `bool` = `false` |
| `focusNode` | `FocusNode?` | `FocusNode?` | `FocusNode?` | `FocusNode?` |
| `semanticLabel` | `String?` | `String?` | `String?` | `String?` |
| `child` | `Object?` | `Object?` | `Object` 必传 | `Object` 必传 |
| `type` | — | `ThemeType?` | — | — |
| `variant` | — | `ComponentVariant` = `.base` | — | — |
| `loading` | — | `bool` = `false` | — | — |
| `minTapHeight` | — | `double?` | — | — |
| `primary` | — | — | — | `bool` = `false` |

- Base 参数共 11 个，包含 key。表中后五项不能从“全平台都要接入”推断为 Button 必须新增的参数。
- iOS 的普通及 filled 构造、Windows 的构造都要求非空 Object。Base 和 Android 的 child 是可空、可省略。若保留旧入口又直接套用 Base 的 `required super.child`，不能靠 required 保持非空要求；还要核对读 child 时的静态类型。
- 现有 Base 构造参数 selected 可空，继承来的 Div.selected 对外是 bool。声明、语义和样式三者不完全一样。若新 getter 改成可空，需查读取处的编译影响，尤其是用作 if 条件的代码。
- 如果决定只有一个公开 Button，先写出每个旧专属调用的目标代码，特别是加载、扩大热区、主题色、变体、强调操作和必填内容。**缺一项就不能宣称行为等价。** 没有目标写法时先问，不用臆造配置对象填空。

## 2. 每个阶段到底在哪个对象上发生

| 时机 | 现在 | 目标检查 |
| --- | --- | --- |
| main | [Components.instance](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L98) 首读会写入默认值，后续 set 抛错 | 明确先赋值再创建 App。单例只存一份，禁止模块初始化提前读取。不同安装场景用不同测试进程 |
| 应用进入树 | [App](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L41) 合并根样式。[ComponentProvider](../../../../packages/core_widgets/lib/src/cores/component/components.dart#L12) 才会建立局部作用域 | 平台对象负责决定实现。字号、明暗等变化不能靠换全局实例、换根 Key 或重新 runApp |
| 第一次挂载 | [Button.createElement](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L114) 调旧工厂或创建 ButtonElement | 由 Button.createState 访问 PlatformComponents.instance.createButtonState()。品牌方法无参、返回全新 State，不缓存或传递配置 |
| 构造内容 | [ButtonElement._bind](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L168) 绑定事件与语义，widgetStyle 在节点上求值 | State 从当前 widget 读声明，构造最终 Div。品牌在自己的 State 处理特有内容、样式或装饰。不能再次调用会分派的 Button |
| 重新构建 | 旧 Element.update 重新 _bind；样式来源可能随树改变 | 同位置、同类型、同 key 保留 State。重建后指针、键盘和语义只看到新声明。允许改变样式订阅，不替换焦点或状态 |
| 取消、失焦或禁用 | 由事件系统、焦点和反馈实现共同处理 | 取消待执行的空格与触摸提交，外观复位；禁用不再可点击。不能在额外 GestureDetector 再合成一次点击 |
| 移除 | 原监听器和动画由各自持有者释放 | 自己创建的监听、计时器、动画、滤镜按生命周期释放，外部 FocusNode 不由按钮 dispose；异步完成不更新已卸载 State |

**回归测试中要分清三件事**：验证组件声明看 Widget；验证平台分派看 State；测位置、颜色、语义或命中看对应的真实交互节点。旧测试读取 ButtonElement 的地方逐条确认目的。不可全局换成查找“第一颗 Div”；根样式、装饰、内容、额外热区都可能有 Div。

## 3. 先处理真正会断的代码

1. **冻结基线。** 重新核实 [19 处正式库内构造和外部位置](03-button-uses.md)。对每处标明是一般动作、定制热区、复用声明、还是品牌自身。重新搜构造引用、别名、类型判断、扩展接收者和 show/hide。若工作区已经迁移目录，先按符号定位，不拷旧文件。
2. **列出不可兼得项。** 用户已经要求 Button 不继承 Div；所以任意第三方把 Button 赋给 Div 的代码不可能原样兼容。Tag 关闭回调依赖这个关系；Table 展开回调主要读取参数。未确认怎样迁移公开回调，不允许顺带改两个签名。
3. **先收口直接依赖。** Android 图标按钮、消息关闭、日期和时间热区、Tag 回调共五个直接的 Button.withRipple 接收者，外加 AndroidButton 本体通过 decorate(Div) 间接使用。逐一证明保留事件与语义、最后接收者确实是 Div；不改波纹实现。
4. **排除递归。** 旧 AndroidButton、CupertinoButton、WinButton 的 build 都会创建 Base Button。先用测试验证候选平台 State 最后不会构造自身或再回公共入口，才能启用对应品牌。保留原入口时也必须明确哪个节点唯一拥有行为。若删除入口，先列全调用者的修改，不留“临时转发”。
5. **一次通过依赖边界。** 正式切断旧类型关系的提交必须同时处理仍引用 ButtonElement、ButtonFactory 的导出与测试，以及所有必须同改的调用。允许为前置步骤分别提交可独立编译的改动；不允许先提交坏掉的公共类型，让后续三个品牌逐步救回来。
6. **分端启用及验证。** 只在相应入口和回退方式确定后逐端接入。如果一端必须先改共享部件或其他包才能通过，先给出最小关联文件，不以“顺便统一”为由放大本次范围。

## 4. Base 必须守住的行为

正式源文件候选只有 [导出](../../../../packages/core_widgets/lib/base_widgets.dart#L4)、[button.dart](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L73)、[style.dart](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/style.dart#L23) 及获准的调用点。现成导出里有 ButtonElement 和 ButtonFactory；删它们属于公开 API 变化。不要改生成文件、Core 渲染节点、全局事件、选区、根组件或其他控件来逃避类型问题。

| 输入或动作 | 观察点与拒收条件 |
| --- | --- |
| 只有 onTap / 只有 event.onTap / 两者都有 | 统一走 [wrapEvent](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L121) 当前优先级；两者都有时只触发 event.onTap。原 Event 的其他钩子和显式 keyboardActivation 仍有效。无回调不补空点击 |
| 首按 Enter、小键盘 Enter、重复与抬起 | 首按一次，重复键不产生第二次默认激活。自定义 onKeyRepeat 与指针路径不受影响 |
| Space 按下、移动焦点、禁用、Esc、抬起 | 正常抬起激活一次，否则取消；变更回调后正常释放只走当前回调。重新聚焦时旧抬起不生效 |
| 触摸短按、滑出取消、滚动抢手势、指针取消 | 验证外观与回调分开；取消后不触发，松手不会再补一条手势。内容区域和内边距可点，Center 留白不响应 |
| selected 为 null / false / true | 普通按钮不声明可选；false 为可选未选；true 为已选。样式布尔值和可空读屏状态分别处理。点击不自切，不错误声明展开 |
| 图标、文字、自定义 child、空内容 | 验收 [wrapSemantics](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L131) 的角色、合并、label、enabled、selected、tap action。无点击或禁用没有读屏激活；读屏激活使用同一回调，不虚构真实坐标 |
| 普通布局、block、显式 width、紧约束 | 默认居中，宽高因子与显式尺寸按 [widgetStyle](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L193) 先后关系处理。block 默认占满，但不覆盖调用方宽度。受父级强制时核对实际命中 |
| style 为 null、空 Style、只有颜色 | 旧基础按钮使用显式 style **整份替换**。空样式不偷偷混入底色、按下效果和内边距；没有 style 才检查预设、子类默认与内置外观 |
| 同一常量控件，祖先增加、局部覆盖、移除主题 | 订阅上层变量而非消费自己的变量，兄弟互不污染。节点变成 State 后原先依赖 ButtonElement 的 StyleContext 读取必须改用合法上下文，不能读旧节点 |
| 没有样式和预设 | 旧 Base 最小高度 36、圆角 7、蓝底。示例没有默认外观，这不是同一个基线。若明确要移除，先列出原显示与受影响测试 |
| 表单、菜单、同一浮层内的触发器 | 点击保持原 tapRegion 与焦点约定。Tab 仍可离开；外部 FocusNode 可复用。不可把输入框光标重置归因于“平台切换需要重挂” |
| 两颗同时存在的普通按钮 | State 身份不同；更新 A 的 child 和 event 不影响 B，卸载后再挂得到新 State。不能让全局对象持有某颗按钮的引用 |

旧 [ButtonThemeData](../../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart#L13) 仍为 [ButtonGroup](../../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/button_group.dart#L50) 等提供高度、块高度、圆角、字体、图标、底色和描边。只有边框颜色时默认 1；宽度为 0 则关闭。主题不是工厂。决定是否保留通用主题前，应复查[实际读取点](03-button-uses.md)，明确每一项的替代位置。删一个按钮的主题读取不等于可以删除所有变量。

## 5. Android：视觉表面与实际热区不能混为一谈

读取 [AndroidComponents](../../../../packages/android_ui/lib/src/app/index.dart#L59)、[原 build](../../../../packages/android_ui/lib/src/components/basic/button/index.dart#L48)、[M2](../../../../packages/android_ui/lib/src/components/basic/button/m2.dart)、[M3](../../../../packages/android_ui/lib/src/components/basic/button/m3.dart)。以下是现状应保留的能力，不要求在 Base 增添参数。

- **版本与变体**：M2、M3 各测默认、显式语义色、flat、outline、text。M3 的 base 无 type 与指定 type 时不等价；表面算好后再合并实例样式。选中、悬停、禁用不能彼此覆盖。
- **普通热区**：IconData 先转成 Icon；内容保留原尺寸和继承色。只在真实表面挂一次 [withRipple](../../../../packages/android_ui/lib/src/commons/ripple/index.dart#L17)。选择波纹是示例配置，不代表正式公共 API 新增 ripple。
- **扩大热区**：minTapHeight 有值时，外层负责更大的点击与读屏范围，里层才是绘制、裁剪和波纹区域。内部只读外层 hover/focus/focusVisible/tap，不能再形成一个 Tab 停靠点。区域外边缘按下时，验证触发但不把背景和波纹拉长。
- **加载**：保持内容测量和可读名称，原实现用透明内容与 23 × 23 的前景环；disabled 或 loading 时均不得触发。检查加载颜色、内容替换、重复点和状态恢复。不单独造加载控件。
- **动画不得顺手改写**：[M2 波纹](../../../../packages/android_ui/lib/src/commons/ripple/m2.dart#L5) 从 .3 扩散，100 ms 淡入，250 ms 扩散；普通退出 300 ms，取消 75 ms。[M3 波纹](../../../../packages/android_ui/lib/src/commons/ripple/m3.dart#L18) 为带纹理的 450/375 ms 两段。保留按住、快速松开、取消、多触点、前景和裁剪；不动 shader、曲线或现有参考图。
- **示例事故单独复测**：波纹模式按下第一帧不能整颗额外跳到 0.7；无波纹时按原样变淡。显式传入的自定义按压效果不能被统一清空。不能把示例处理当成全局禁掉 Style.onTap 的理由。

## 6. iOS：先证明版本能读到，再谈玻璃

- [CupertinoComponents.of](../../../../packages/ios_ui/lib/src/app/index.dart#L39) 在仅 App 的用例已经失败，详见[两版实测](05-probe.md)。[ControlSkin.of](../../../../packages/ios_ui/lib/src/components/skin/index.dart#L32) 依赖它；[GlassSurface](../../../../packages/ios_ui/lib/src/components/skin/glass.dart#L55) 另查局部值。**两条路径是独立检查**。前者不抛错不能证明后者加载了透镜。
- [现有 State](../../../../packages/ios_ui/lib/src/components/basic/button/index.dart#L76) 已经有本地光源，不要再创建一个外层 StatefulWidget 来转发字段。默认和 filled 的外观选择不可因改声明而丢失。若复用 State，先确认新 Widget 静态类型如何访问原私有 _filled，不能对每个普通 Button 强转成 CupertinoButton。
- 18 的文字与实色、26 的中性与着色玻璃分别验证；高对比度、禁用、减弱动态效果、用户自定义渐变、圆角、滤镜各有影响。禁止用“iOS 就是玻璃”覆盖回退分支。
- 按下和移动时从局部坐标计算光源，仍转发用户原始回调一次。拖出、取消、滚动冲突后外观恢复。禁用或不追光时不丢用户事件。滤镜未加载、加载成功与卸载后异步返回均检查。
- 原顺序为版本表面、主题 actionTextStyle、实例 style。主入口只有 App 时也要验证来源。区分输入清除、ActionSheet 选项、iOS 18 对话框自定义操作与 iOS 26 显式按钮，不能每行再套玻璃。
- 本次调查不决定删除 CupertinoTheme 或局部 Provider。若目标变为删除，必须先把旧测试的版本、明暗、样式、导航和选区来源逐项列明，不能仅改 Button。

## 7. Windows：焦点、主命令、外观缓存各自验证

- [WinComponents](../../../../packages/win_ui/lib/src/app/index.dart#L85) 表示应用配置，[ControlSkin.of](../../../../packages/win_ui/lib/src/components/skin/index.dart#L19) 还依赖局部 WinFluent、明暗、对比度和强调色。只缓存读完后的外观值，不能把 BuildContext 放在单例。
- [WinButton](../../../../packages/win_ui/lib/src/components/basic/button/index.dart#L47) 的主次两份 Expando 分开。只缓存默认声明，用户 style 在外侧合并。两个相邻按钮分别改底色、边框、禁用和焦点，确保不会串样式。减弱动态效果不应永久污染下一次正常 transition。
- 7 / 10 / Fluent 与高对比度分别验证。原默认最小宽度为 Fluent 64、其他 92，实际高度来自 skin；测普通、block、图标和大字号。与同排菜单及分割按钮的边框在分数 DPI 下核对。
- primary 是外观选择，不抢全局 Enter。普通按钮、默认对话框动作、输入框回车、焦点移出和 Esc 必须分别跑。命令链接的整行、输入内小按钮、导航项不能自动变成对话框尺寸。
- Windows 的菜单栏、命令按钮、重复按钮、任务栏仍有独立职责；这个改造不能在公共 Button 上加全局快捷键或长按重复。

## 8. 哪些现有测试不能删，哪些缺口还要补

表中链接是**回归起点**，不是本轮已执行清单。路径链接到现有文件，补测优先靠近相应行为。增加全局安装测试时分开进程，不能为省事在同一进程重置正式单例。

| 范围 | 已有入口 | 接下来还要证明 |
| --- | --- | --- |
| 定义与依赖 | [imports](../../../../packages/core_widgets/test/imports_test.dart)、[app](../../../../packages/core_widgets/test/src/cores/component/app_test.dart) | 第 71 行旧 isA<Div> 断言需要按批准后的关系更换。第 316 行禁止核心层定义 Button 的约束留着。旧自定义 Element 的按下监听、更新和解绑要有行为对照 |
| Base 激活和样式 | [button_activation](../../../../packages/core_widgets/test/src/base_widgets/basic/button_activation_test.dart)、[button_style](../../../../packages/core_widgets/test/src/base_widgets/basic/button_style_test.dart) | 对照空样式、默认外观、受控选中、常量预设和子类默认；原始声明仍可检查 |
| Base 焦点与键盘 | [button_keyboard](../../../../packages/core_widgets/test/src/base_widgets/basic/button_keyboard_test.dart)、[button_focus](../../../../packages/core_widgets/test/src/base_widgets/basic/button_focus_test.dart) | 回调更新、取消、重复键、同组浮层、外部焦点及语义入口，同样适用于各平台 |
| 复合控件 | [tag](../../../../packages/core_widgets/test/src/base_widgets/basic/tag_test.dart)、[table](../../../../packages/core_widgets/test/src/base_widgets/data/table/table_test.dart)、[button_group](../../../../packages/core_widgets/test/src/base_widgets/forms/button_group_test.dart)、[picker_focus](../../../../packages/core_widgets/test/src/base_widgets/forms/picker/picker_focus_test.dart) | 关闭与主体隔离、行选择与展开、共享边和限选、确认取消焦点归还 |
| Android 实体 | [android_button](../../../../packages/android_ui/test/android_button_test.dart)、[button](../../../../packages/android_ui/test/src/components/basic/button_test.dart)、[button_press](../../../../packages/android_ui/test/button_press_test.dart)、[button_contrast](../../../../packages/android_ui/test/button_contrast_test.dart) | 对照普通声明和显式行为，尤其是放大热区底边、加载与调用者自定义按压效果 |
| Android 波纹 | [ripple](../../../../packages/android_ui/test/ripple_test.dart)、[ripple_actions](../../../../packages/android_ui/test/ripple_actions_test.dart)、[ripple_controls](../../../../packages/android_ui/test/ripple_controls_test.dart) | 初帧、持有、移动、取消、退出、键盘中心和同一视图只有一层反馈 |
| Android 调用方 | [icon_button](../../../../packages/android_ui/test/icon_button_test.dart)、[tag_accessibility](../../../../packages/android_ui/test/tag_accessibility_test.dart)、[message](../../../../packages/android_ui/test/message_test.dart)、[table](../../../../packages/android_ui/test/table_test.dart)、[date_picker_interaction](../../../../packages/android_ui/test/date_picker_interaction_test.dart)、[time_picker_interaction](../../../../packages/android_ui/test/time_picker_interaction_test.dart) | 按调用点逐条记录命中尺寸、事件次数和读屏结果 |
| iOS | [button](../../../../packages/ios_ui/test/button_test.dart)、[ios_app](../../../../packages/ios_ui/test/ios_app_test.dart)、[ios_skin](../../../../packages/ios_ui/test/ios_skin_test.dart)、[ios_sliding](../../../../packages/ios_ui/test/ios_sliding_test.dart)、[ios_input](../../../../packages/ios_ui/test/ios_input_test.dart)、[ios_overlays](../../../../packages/ios_ui/test/ios_overlays_test.dart) | 正确全局安装必须成功；未安装仍显错；跟手、玻璃、取消和键盘仍独立 |
| Windows | [controls](../../../../packages/win_ui/test/controls/controls_test.dart)、[actions](../../../../packages/win_ui/test/controls/actions_test.dart)、[fluent](../../../../packages/win_ui/test/controls/fluent_test.dart)、[theme](../../../../packages/win_ui/test/controls/theme_test.dart)、[navigation_view](../../../../packages/win_ui/test/controls/navigation_view_test.dart)、[task_dialog](../../../../packages/win_ui/test/controls/task_dialog_test.dart) | 主命令和焦点分离、外观缓存、显示缩放、编辑区域与窗口按键 |
| 示例 | [platform_button_test](../../../../example/test/src/pages/platform_button_test.dart) | 预览切换局部重挂，页面、计数和导航保留。不要把示例中的可写单例迁入正式库 |

## 9. 提交前对照实际差异，不按文档篇幅验收

- [ ] 本批用户确认过的调用、允许删除的名字、允许修改的文件能逐项列出。公开参数变化全部有对应的现有调用和目标代码；未知的不先动。
- [ ] 除明确允许的 ButtonState 和相应平台实现外，没有新增目标对象、备用包装、配置转发类、兼容工厂、私有平行体系或第二个全局存储。未批准的平台入口不加。
- [ ] 变更前后对同一交互统计业务回调次数、可操作语义节点、Tab 停靠点、按下与取消画面。视觉不一致先给同一时刻的对照，不去改已有波纹使测试通过。
- [ ] 重新检查源码、示例、预览、测试及基准。若承诺性能等价，提供相同构建模式、设备、样本量下的挂载、常规更新、按压和卸载测量；不能根据代码量或对象数量猜结论。
- [ ] 每次先跑命中改动的最小测试子集。限制 10 秒，记录 PID、启动时间、命令行和父子关系，超时只清理确认归属的进程并复查 flutter_tester。正式底层组件改造最后跑全量，不得用本次六个挂载试验代替。
- [ ] 复核暂存内容与 git diff --check。其他会话的文件不提交、不回退。更新本次实际变更、已验证与未验证行为，以及仍需决定的问题。
