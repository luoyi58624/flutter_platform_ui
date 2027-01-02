# 组件精简记录

基线为 bb114df5（Checkbox 和 Slider 重构之后），以当前 Button、IconButton、Radio 为实现参考。旧的平台方案只作历史资料，冲突时以当前约定和代码为准。

需要改调用点时直接看[按组件分组的迁移说明](#已迁移使用方式)；定位平台代码时看[工厂对照表](#从业务组件追到具体实现)。

## 迁移约束

- 公共组件近似接口，业务参数只减不加。不要取各端原参数的并集。保留的参数尽可能在所有平台生效；平台专属配置由端内主题继承表达，不向公共 Widget 加开关。
- 需要替换行为或结构才由 Components 创建对应 State。工厂不接受 widget、context 或业务值。公共 State 处理模型、交互、语义和生命周期，平台只处理真实差异；不新增注册表、Provider 或另一层相同职责的 State。
- 单纯样式差异走既有 Style 和 token。继承默认布局，实例覆盖在最后。避免在一端写死另一端的尺寸、颜色、手势或动效。保留真正的端专属控件。
- 删除已经由公共声明代替的品牌 Widget、typedef、转发构造器和只传递参数的壳。仓库内使用点、示例、说明和已有测试一起改。不能通过删除行为、弱化断言、生成源码、合行或换目录达成指标。

## 从业务组件追到具体实现

先查 `core_widgets/lib/src/components/app/components.dart` 中的 `createXxxState()`，再看对应平台 `lib/src/app/index.dart` 中的覆写。34 个工厂按实际覆写分组如下。**共用**表示沿用公共工厂，并不表示组件不可用或不能读取平台主题。`Android`、`Ios`、`Win` 表示返回以该前缀命名的 State，例如 `AndroidButtonState`。

| 公共组件 | Android | iOS | Windows |
|---|---|---|---|
| `Button`、`ButtonGroup`、`Checkbox`、`ContextMenu`、`DatePicker`、`IconButton`、`Input`、`ListTile`、`Menu`、`PopupMenu`、`Progress`、`Radio`、`Slider`、`Switch`、`Tabs`、`TimePicker`、`Tooltip` | Android | Ios | Win |
| `AppBar`、`BottomTabBar`、`Divider`、`FloatingToolbar`、`FormItem`、`Picker` | Android | Ios | 共用 |
| `GroupBox`、`InputNumber`、`MenuBar`、`Select`、`Table`、`Tree` | Android | 共用 | Win |
| `Card`、`Dialog`、`Tag` | Android | 共用 | 共用 |
| `Badge` | 共用 | Ios | Win |
| `Form` | 共用 | Ios | 共用 |

以 `Button` 为例，默认工厂返回 `DefaultButtonState`，三端分别从 `ButtonState` 继承。不是每个组件都需要空的默认子类：`ListTileState` 自身已有完整实现，默认工厂直接返回它。只有交互、结构或绘制真的不同才覆写工厂。

- 改公共行为时，检查基类是否已经统一处理绑定、键盘、指针和读屏动作。平台覆写不应绕过禁用、取消事件或卸载后的检查。
- 改默认值时，检查当前端自己的预设。比如 `IconButtonThemeData` 的 `size` 是热区尺寸，`iconSize` 是图标尺寸。Android 的波纹参数留在 `AndroidIconButtonThemeData`，局部只指定公共字段时保留当前端其余配置。
- 表单分组、排版、纯布局组件等没有必要为了对齐目录再创建工厂。像 `RadioGroup` 只管理选中值，真正绘制圆点的是 `Radio`。

## 核算

只统计 core_widgets、android_ui、ios_ui、win_ui 的 lib/src/components 下手写 Dart。按 Git 树读取每个文件，以 splitlines() 计算物理行。生成文件、测试、示例和文档单列。配套改动在 lib 其他目录的净增长计回；也对照忽略空行、整行注释后的实现行。

| 范围 | 起始行数 |
|---|---:|
| core_widgets | 24,333 |
| android_ui | 7,028 |
| ios_ui | 8,824 |
| win_ui | 14,741 |
| 合计 | 54,926 |

手写实现 451 个文件；其中非空非整行注释 45,332 行。另有生成文件 325 行。目标净减至少 18,309 行。

### 构造声明核查

- 仅把单一、不可变的字段初始化与对应构造参数写在同一个位置。保留普通构造函数处理非 const 初始化、有元数据和生成器约束的声明。
- 对照 f32de441，114 个构造声明去重。解析四个组件目录内 634 个类，逐类比较父类、各构造器及静态方法的参数类型、名称、位置、必填、默认值和 const 标记；本批无差异。此项不代替行为验证。

### 中途复核（0ac5f8b7）

- 基线和当前版本分别通过 Dart 分析器的导出命名空间核对，按定义所在包去重，不重复计各端再导出的公共组件。范围为四个 components 目录及迁移关联的 cores/menu、cores/progress。只计有公开构造器的具体 Widget，排除内部、保护、仅测试入口。
- 公开 Widget 数：226 → 166。其中基础 68 → 68、Android 31 → 4、iOS 51 → 33、Windows 76 → 61。移除的是重复入口，平台实际的交互继续由对应 State 执行。
- 每个 Widget 各构造器内同名的命名参数只计一次，包含 key：2,429 → 1,421。AppBar.buildToolbar 从静态方法改为同名构造器，原参数沿用。对照原构造器和同名静态方法，没有新业务参数。这个比率不能用来宣称实现代码也减少了三分之一。
- 组件目录：451 → 399 个文件，54,926 → 48,837 行，非空非整行注释 45,332 → 40,205 行。四个 lib 的其他手写 Dart 净增 234 行，扣回后净减 5,855 行。对照四个 lib 的非空非整行注释总量，94,128 → 89,223 行。生成文件未计入。

### 八小时复核（a2dd02ef）

- 同一份组件清单：基础 22,204、Android 5,674、iOS 7,450、Windows 13,178，合计 48,506 行，399 个文件；非空非整行注释 39,891 行。四个包 lib 合计 110,799 行，其余目录净减 10 行。另把 benchmarks/lib 适配增加的 6 行扣回，合计净减 6,424 行。距离目标还差 11,885 行。
- 仍按组件范围，公开 Widget 226 → 164，构造器命名参数按组件去重 2,429 → 1,399。从 Dart 库导出表再向外检查，包含 windows、presentation、平台菜单和底层导出在内，四包公开的可直接构造 Widget 总计 279 → 208，命名参数 2,972 → 1,852。两次统计范围不同，不能相加。对照组件全部原始入口，未新增 Widget 及业务命名参数。
- 逐入口检查有一处形态变化：AppBar.buildToolbar 以前构建内容，再由外层 AppBar 接收 key、style、scrolledUnderStyle、statusBarScrim 和 ignoreStatusBar；合成同名构造器后直接沿用这些外层参数。没有新字段。State 的工厂和端内主题子类不是业务参数，单独复核。
- 补充行为检查：Windows 旧确认动作不能再退出父页面；iOS 连发按钮不能覆盖刚重置的表单；日历退出年份层后不能因重复激活又提交日期。以上三处均先复现错误再修复。

### 最后核对（bb114df5 → e989610e）

**没有达到手写源码净减三分之一的目标。** 下表按上面的 Git 树口径分开计算。并行改动以对应提交和其父提交的逐文件差值核算，不包括未提交的工作区。

| 手写组件目录 | 基线 | 本轮增减 | 并行增减 | 分支实数 |
|---|---:|---:|---:|---:|
| core_widgets | 24,333 | −2,336 | +225 | 22,222 |
| android_ui | 7,028 | −1,370 | 0 | 5,658 |
| ios_ui | 8,824 | −1,487 | 0 | 7,337 |
| win_ui | 14,741 | −1,627 | +1 | 13,115 |
| 合计 | 54,926 | −6,820 | +226 | 48,332 |

- 组件文件 451 → 396 个；去掉空行和整行注释后 45,332 → 39,762 行（本轮 −5,751，并行 +181）。组件生成文件仍为 325 行。没有把调用点或测试的删改算进组件降幅。
- 四个包 lib 其他目录本轮再净减 133 行，benchmarks/lib 适配增加 6 行。**本轮全口径净减 6,947 行，相对组件基线 12.65%，距 18,309 行还差 11,362 行。** 仅看四包 lib 全部手写 Dart，包含并行提交是 117,229 → 110,503 行。除生成文件外，测试、示例与文档工具 Dart 本轮分别净增 2,156、110、282 行。
- 并行提交 33e02bdf、4a4765b1 分别添加 Button 与 Checkbox / Slider 的 raw 入口；四个波纹示例提交 4c80e133、85272b1d、6f717ab4、09ca2218 不影响组件行数。以上 6 个提交均不归入本轮。

**公开入口**沿用前述导出表口径。后两列按组件去重计命名参数，不是源代码行数。基线与本轮比较时剔除并行提交的 raw 构造。

| 定义包 | 具体 Widget 基线 → 现在 | 参数基线 → 本轮 | 含并行提交 |
|---|---:|---:|---:|
| core_widgets | 68 → 68 | 712 → 613 | 615 |
| android_ui | 31 → 4 | 398 → 25 | 25 |
| ios_ui | 51 → 31 | 558 → 251 | 251 |
| win_ui | 76 → 60 | 761 → 485 | 485 |
| 合计 | 226 → 163 | 2,429 → 1,374 | 1,376 |

- 本轮按组件统计少了 1,055 个命名参数（43.43%）。同一组件的重载复用同名参数不再计数。分支多出的两个是 Slider 的 builder 和 trackHeight。再把 windows、presentation 和底层出口等都算入，实际分支是 279 → 207 个具体 Widget，2,972 → 1,829 个命名参数。
- **实现接口有变化**：Components 的无参工厂从 7 个变为 34 个。相对起点，四包导出表增加 17 个 State 和 15 个平台主题类，用于接管原有实现及承接平台专属配置；同时有 93 个旧类型不再导出。不要把业务 Widget 参数减少理解为实现层没有新增符号。
- 表格按可变行高和固定列做视口布局，树按可见项维护键盘与选中，输入保留组字、选区和撤销，Windows 与 iOS 保留端内独有的控件。未把这些行为换成简版、改成生成代码或移动到统计目录外来补足差额。

**复核范围**：模型写回修正后复跑 69 项绑定、分组、编辑、确认、分页和异步操作。用包含本地改动的隔离副本另核对了示例与表单，分批检查有重叠，不累加成全量覆盖率。静态分析未新增诊断；实际工作区的滚动实验还保留 AppBar、Scaffold 两个未用导入。导入边界检查在波纹示例的 page.dart、ripple.dart、m2_adapter.dart 和 ripple_demo_test.dart 上报告直接引入 Flutter widgets；不修改并行示例和检查规则。

## 已迁移使用方式

### 按钮、标签与图标

- Button 已有的 `flat / outline / text` 在 Windows 区分实色、描边、文字，语义色不再只认 primary，普通 Win7 按钮仍走 Aero。iOS 描边按平台预设，文字和描边不再加载 iOS 26 玻璃。该项未变更公共 Button 声明和默认版。
- 按钮组取消 `inheritTheme` 和外层 `semantics`，选择栏的 tabBar 角色交由 Tabs 自己声明。只有单选保留页签、导航实际使用的自绘行；多选数量下限使用 min。默认、Android、Windows 统一由原有 RenderFlex 绘制共用边，平台只给边框样式；删除 Android 为每条接缝创建的 Stack、定位和 Div，不修改波纹扩展。
- Option 的标签、业务值和禁用标志直接声明在 ButtonGroup 所在文件。移除没有独立使用者的 LabelModel；disabled 只有启用和禁用两种有效状态，省略即 false。仍按三项内容判断相等，未给 value 时保留下标回退。
- ButtonGroup.multi 和 CheckboxGroup 按不同业务值计数。重复的列表项不再吃掉可选数量或绕过最小数量，用户改值时保留列表/集合类型和顺序。共用一次去重索引，模型变化或父级重新传入选项即失效。组内项身份计算 idAt 改为私有，保留 activateItem 作为索引激活入口。
- 利用并行提交 33e02bdf 已有的 Button.raw：Windows 命令按钮和命令链接、基础工具栏返回键、Windows 与 iOS 输入框的清除操作复用它提供的事件、焦点与读屏激活。删除手工回查 context.widget 的类型转换。显式装饰 Div 的波纹和分组项仍沿用原节点，不改动波纹或手势的挂载位置。
- iOS 行侧滑与通知关闭、Windows 组合框清除和展开使用已有 Button.raw。行复用、删除命令被禁用或整行卸载后，旧的自定义读屏动作不再执行删除；保留侧滑的触感反馈、键盘快捷键、关闭手势以及组合框的事件隔离。
- Tag、Tag.toggle、TagGroup 和 TagGroup.closable 由同一套模型处理。移除 Tag.builder 和 AndroidTagGroup 别名；类型、变体、关闭按钮读屏名称移入 AndroidTagThemeData。各端都能用 closeIcon 指定关闭内容。
- Tag、Tag.toggle：独立标签传 onClose 即提供删除操作，删除重复的 closable 开关。TagGroup.closable 仍以列表值决定可见项并统一管理数量限制。关闭与主体激活时复查当前挂载和门禁，旧读屏操作不能再次触发。
- Tag.toggle 构造函数不变。仅修改选中状态写 state.selected = next，不再另设 TagState.toggle()；需要执行主体回调用 press()。已卸载标签忽略迟到的赋值。局部 Tokens.tag 的主体和关闭配置不再被承载它的 style 遮住。
- Icon：移除 fill / weight / grade / opticalSize，改用已有的 Style.fontVariationSettings（FILL / wght / GRAD / opsz）；fontWeight、textDirection 分别走 style.fontWeight、style.direction。字体图标未指定轴时仍隔离正文可变轴与字重，保留 size、color、按方向镜像及缩放。PlatformIcons 不再要求实现组件从未读取的 forward、menu、search、add。
- WinIcon 和 WinStockIcon 保持原来的枚举、构造与读屏名称。内置静态轮廓以标准 SVG 路径数据替代逐帧逐点造型，颜色、线宽、小尺寸简化和渐变随绘制环境计算；仅 16 / 32 格几何数据在内部复用。win_ui 对原有锁定依赖 path_parsing 1.1.0 作直接声明，没有新增锁文件条目。
- 旧的 LevelType 只剩定义和转导，四个组件包没有任何组件读取这套 xs / sm / md / lg / xl 枚举，移除它和重复的序列化入口。Style 的断点、实际命中的 removeHitPadding 和 ThemeType 均不变。

### 表单、输入框与数字编辑

- 表单：AndroidForm、IosForm 和相关状态统一使用 Form、FormState。AndroidFormItem、IosFormRow 改用 FormItem。紧凑模式只在 Android 的输入主题配置，不给 FormItem 追加参数。
- iOS 表单：保留 IosFormSection；表单行内直接放输入框，不再通过 IosTextFormFieldRow 转发一套参数。原 prefix 用 label，prefixWidth 用 labelWidth，说明文字直接和控件组合。校验、焦点、提交与重置仍由表单处理。
- iOS 表单分区：IosFormSection 直接复用 IosListSection 的分组与布局，只在外层保留字段焦点组；不再用一套重复的字段和构造分支重新拼装列表。列表 dividerInset 仍是构造参数，不再作为表单可读的配置。
- FormItem 的标签和错误文字只从 Tokens.formItem 所在的 FormItemThemeData 读取。原 labelStyle、errorStyle 从组件构造函数移除，整行的 style 和字段布局仍由 FormItem 指定。
- 表单紧凑度仅 Android 使用。移除 FormItemThemeData.compact，表单标签、错误留白和输入框统一读 AndroidInputThemeData.compact，不再让示例为三个输入框重复设置同一个值。FormItemState 的主题只在 buildDefaultStyle 读取，去掉中转字段和 getter。同步表单 README 中已失效的标签及错误样式写法。
- Input、InputNumber 取代 AndroidInput、AndroidInputNumber、IosTextField、WinInput、WinNumberBox。原有输入框的局部附件使用 themeData 传平台主题，公共 InputThemeData 只负责输入、占位和光标样式。Android 的 filled、compact 移到 AndroidInputThemeData。Android 密码显隐必须显式设置 obscureText，切换实现后也不会变成普通明文输入框。
- 多行编辑只用 minLine 和 maxLine：固定三行写 Input.textarea(minLine: 3, maxLine: 3)，仅传下限则自动增高。去掉 rows、autosize 和输入框上重复转发的 onTapDown、onDoubleTap、onLongPress；底层 Editable 不变。
- 搜索和密码字段直接用 Input。iOS 搜索框使用 inputConfiguration: const .new(inputAction: .search, autocorrect: false)，placeholder 由调用者本地化。Windows 密码输入始终声明 obscureText: true；原允许按住查看的开关改为 themeData: WinInputThemeData(allowReveal: true)，不再隐式允许查看。
- 输入框的占位与光标样式不再同时从构造参数和主题读取，统一写入 themeData。数字框只保留与数值编辑相关的事件，方向键仍交给 onKeyEvent，使用数字键盘。Windows 文档编辑器不再转发单行表单的限制与回调；换行使用 style.softWrap，默认纯文本关闭、富文本开启。
- 输入附件：AndroidInputThemeData 的 prefix 和 suffix 直接接受 IconData、文字和混排，删除重复的 prefixIcon、suffixIcon。Android 和 iOS 连续编辑、选区移动复用当前附件行；iOS 与 Windows 清除操作在读屏回调实际执行时重新核对是否可写，避免切换只读或禁用之后旧动作仍清空模型。
- 密码查看状态属于当前编辑文档，不属于输入框的 key。Android 点击显示、Windows 按住查看仍是两种行为；两端在原有 replaceDocument 入口先结束查看。两个回归用例均先复现了同值 FormState.reset 后仍显示的错误，修复后连同组字、焦点、模型更新和键盘交互共 9 项通过。
- InputNumberState 只用 stepBy(1) / stepBy(-1) 做单步调整，删除完全转发的 increase / decrease。按键、外部调用、Android 附件和 Windows 连发按钮在组字、只读、禁用、卸载时统一拒绝步进。原先方向键不会打断候选，但经步进按钮会清掉它；已补同一输入回合的回归检查。

### 模型绑定、复选、单选、开关与滑块

- ModelValueMixin.setValue 统一拦截卸载后的迟到写入，不写旧模型，也不触发 onChanged。保持 value 重建静默、外部 modelValue 同步和换绑时的订阅转移。
- ModelValueMixin 写回模型时若触发同步修正，不再在新值通知后重放旧请求。例如用户请求 1，模型监听器将它校正为 2，onChanged 只收到 2。内部同步期间再改值也不回写旧值；没有增加绑定参数。
- RadioGroup 和 CheckboxGroup 的构造参数 value / modelValue / onChanged 不变。去掉 State 上额外的 modelValue 读写别名：读取 group.value，单选及整组写入 group.setValue(next)，复选单项明确调用 group.toggleElement(item)，即便 item 本身是列表也不会被解释成一批选项。单选的 required: false 再次选择同一项仍清空。全选在组内按实际 T 去重并转换，复选框和分组像单选一样共享组件库，不再单独转发 index.dart。
- CheckboxGroup 和 RadioGroup 一样直接交出持有模型的 State，删除 CheckboxGroupScope 和 state.scope 两层转交。CheckboxGroup.of / maybeOf 仍按成员订阅，显式声明旧类型的调用改用 CheckboxGroupState。标签、复选、Select 读取同一套上下限和成员索引，已卸载分组拒绝旧回调。29 项分组、表单、同帧限制、列表快照和标签焦点检查通过。
- CheckboxGroup.of(context).setValue([…]) 可直接传列表字面量。未标注泛型时按组内实际的 T 转换，错误元素在写入前拒绝，不污染原模型、不触发回调；原本就是 List<T> 时直接使用。
- Checkbox.table 只服务表格的受控选择列，标记为包内构造，不作为业务表单的第四种绑定方式。普通独立复选继续用 Checkbox.toggle，表格仍由控制器裁决写入、支持 Enter 和空格，不改变半选和读屏行为。
- Windows 多列单选与横向选择栏直接共用一层状态，去掉转发用的 Widget 和每行额外的分组订阅。仍由公共 RadioGroup 负责表单、互斥、键盘和增量刷新。
- SwitchState 已确认值直接读 value，不再绕经 checked。Switch 的局部 themeData 归入 style.vars 的 Tokens.switchControl；去掉仅为包裹交互节点而暴露的 itemBuilder，平台反馈仍用原有 buildFeedback。默认、iOS、Windows 与 Fluent 分别指定轨道和滑块，绘制和拖动使用同一份尺寸。Android 保留 M2、M3 各自的行程与波纹。Checkbox 和 Switch 传 style 不再隐式移除内置标记；完全自绘使用 builder。
- 单选组与开关均用现有 mounted 检查拦住卸载后的调用。用原有操作测试先复现了分组卸载后 setState、未变值重建、独立开关残留的读屏回调多调一次 onChanged，再验证修复；单选组仍仅让新旧两项和完整订阅者响应改选。
- Slider 的主题与 Switch 一样：局部尺寸、颜色和动效走 style.vars 中的 Tokens.slider，不再暴露另一个同义的 themeData 参数。iOS 18/26 和 Win7/10、局部 Fluent 各自给出预设；经典游标照旧按设备像素比计算。默认和 iOS 端点补上已有的数值提示，Windows 与 iOS 补齐缓冲段和刻度；定制 builder 返回空样式仍然只留下交互。
- 普通 Slider 的绘制 builder 在 SliderThemeData 上配置。SliderStyle 不再转发 minHeight、trackHeight、settleDuration、settleCurve，交互高度、轨道厚度和吸附动效由 Tokens.slider 决定。并行提交 4a4765b1 的 raw / rawRange 是例外，由实例传绘制函数和轨道厚度。端点的实际占位仍由平台确定，保留 Windows DPI 与 Android M3 的窄长端点。
- Slider 的单值和双端点都从 value 取已提交结果，删除重复的 values；previewValues 只供端内绘制，业务预览读 previewValue。步长和显式刻度共用中点选择：0.15 在 0.1 与 0.2 之间选 0.2，低于中点仍向下。旧读屏动作不能跨模型或卸载后提交。新增两项先复现再修复，四端共 22 项交互通过。
- IosStepper 的两侧操作复用 Button.wrapEvent 和现有语义字段。长按只从上一次确认写入的值继续；替换模型、外部回填或表单 reset 后，定时器和松手事件都不能覆盖新值。
- IosStepper 步长不再截断到固定 14 位有效数字。实测 123456789123456 增一曾跳到 123456789123460，修复后只前进一档，连续小数步进仍在上限停止；换绑后旧读屏动作不写新模型。连发、移出取消、跨侧和环绕等 4 项通过。

### 选择框、滚轮与日期时间

- Select 取代 AndroidSelect 与 WinComboBox。单选、多选都走同一个 SelectState，平台负责默认触发器、候选外观和快捷键。Android 的局部紧凑和错误状态用 Tokens.input，Windows 单选的前导图形用原有 style.iconSize，不再单独传 selectedLeadingWidth。
- Select 的面板宽度、最大高度、候选行高不再单列参数，改读 panelStyle.width、panelStyle.maxHeight、optionStyle.minHeight。删除 icons 和 triggerBuilder：由当前 Components 选图标，平台 State 的 buildDefaultTrigger 负责触发器。Android 搜索示例用已有输入主题配置前缀，键盘和组字仍交给选择器。
- 选择器：删除 Select 和 Select.multi 的 transition，默认动效直接由各端 SelectState 决定。默认端和 Windows 也按字段读取 Tokens.select 与实例 style。面板随当前候选重建，移除手动版本号和帧尾通知。已被过滤掉的旧行不能提交，结束搜索模式不再残留过滤。
- Picker 取代 AndroidPicker、IosMultiPicker，保留独立列和级联两种数据源。标题统一传 columnLabels，滚轮的局部主题用 Tokens.picker，不再重复传 Picker.themeData。iOS 仍使用停稳提交的滚轮；多列选中带由 IosPickerThemeData.selectionOverlay 控制。
- Picker 不再同时接受 `labelStyle / itemStyle` 和同名 token；统一使用 `Tokens.picker`。iOS 内嵌时钟、日期和时长滚轮的行高、选中带、时制与时间文案读取现有 `IosPickerThemeData`，时刻和时长共用一个表单 State，时长不显示 AM/PM。正文、示例和调用点已同步。
- Picker、IosPicker：去掉重复的 itemExtent。通过 Tokens.picker 的 PickerThemeData.itemStyle.minHeight 指定最小行高，字号放大时仍能撑开。单列和级联共用选项转滚轮逻辑，单列继续绑定单值，多列仍绑定合法路径。PickerResolution、PickerOptionState、TimePickerResolution 是同字段只读记录，解析结果中的列表仍不可写。
- iOS：普通滚轮不再为没有单位的列额外嵌套 Row。默认选中带由滚轮自己渲染，替换它用 IosPickerThemeData.selectionOverlay；日期时间的 dateLabelBuilder 改用已有的 formatDate。IosColorWell 的 defaultColor 和 diameter 分别用 style.iconColor、style.iconSize。
- SelectOptionState 与 PickerOptionState 一致，用只读记录表示单个选项的渲染状态。两类字段的触发器、选项样式和弹层构建只供 State 覆写，标为 protected；Android 的日期和时间 State 也直接读 widget，共用触发器和确认布局，不再把 State 自己传进静态方法。
- DatePicker、TimePicker 统一确认式字段；保留内嵌的 IosDatePicker、IosTimePicker 及倒计时滚轮。iOS 面板使用 IosPickerThemeData，Windows 的 today、firstWeekday 使用 WinPickerThemeData。确认式字段把 minuteInterval、secondInterval 改为 minuteStep、secondStep，内嵌滚轮沿用原单位。确认、取消文字由实例优先，未传时使用各端默认值。
- TimePicker 省略 secondStep 显示时分，原 showSeconds: true 改为 secondStep: 1；已经指定秒步长时只保留步长。60 是有效步长，显示仅含 00 的秒列，不等同于隐藏。内嵌 IosTimePicker 对应 secondInterval，IosTimerPicker 的 hm / ms / hms 模式仍决定计时单位。
- Picker 的按键选择跳过禁用项，不再复制所有可用值。TimePicker 按时、分、秒的可用刻度块直接换算边界，保持微秒精度和非整除步长；基础、iOS、Android 的 26 项交互和解析检查通过。Android 表盘加减键直接使用公共 IconButton，热区、键盘、读屏、禁用和波纹都取当前平台的实现，未改波纹扩展。
- 日历：WinCalendar / WinRangeCalendar 不再声明 today、firstWeekday、rowHeight、foreground、accent。改在祖先的 Tokens.picker 配 WinPickerThemeData，格子行高、文字色、强调色分别取 itemStyle.height、color、onSelected.bgColor。WinUniformGrid 排列固定月/年格与日期；保留每月 42 格缓存、键盘和拖选。IosCalendar 的 weekStart 及翻月与星期文案移回 IosPickerThemeData；Android 与 iOS 由基础 Calendar 同步外部日期，不再为选日记录额外修订号。
- Calendar 和 WinCalendar 的旧年份激活只属于原网格；换层、翻月或重新限定日期后不得把旧回调当成确认。iOS 禁用时命中与读屏复用同一条件。

### 列表、树与分组布局

- Badge 统一用 value、hidden、isDot、bgColor。零值显隐和颜色沿用各平台习惯。Divider 只负责线段、内容与间隔，两端或单边留白均使用 Padding，避免把 iOS 的 endIndent 搬到公共参数里。
- Divider 去掉重复表达外部布局的 size、indent。预留高度用 SizedBox + Center，缩进用 Padding，带内容时也可直接指定 style.padding。线段和内容的间隔用 Flex.spacing。Divider 的线宽、间隔和 Badge 的背景色、零值开关统一在公共 State 处理显式值，各端只给默认值。
- GroupBox 去掉重复的 themeData 参数，分区主题仍可用 Tokens.groupBox 覆盖。Windows 的 background、padding 使用标题的 bgColor 和正文的 padding 表达。
- GroupBox 去掉 titleStyle、contentStyle 两个重复的 Widget 参数。标题、正文与分隔线统一读 Tokens.groupBox 的 GroupBoxThemeData，公共 State 先合并祖先与实例，Windows 不再重新合并一次。分组外框仍用 style；Android 标题颜色、Windows 嵌在边线中的标题和输入焦点布局保留。内部 DialogUnits 统一配置查找、字体、页面设置与打印对话框的分组标题底色，去掉四个窗口中跨布局传色。窄屏编辑、字体草稿、查找替换、打印校验和取消等 10 项操作通过。
- ListTile、ListGroup 统一所有平台。组间距未指定时由平台决定。原 itemBuilder 仅在平台内部挂载波纹，Windows compact 用行样式，iOS 的文字尾注用 trailing，复合内容直接组合标题与尾件。
- ListTile 删除逐行重复的 spacing、leadingWidth，按组间距和空前缀占位统一由 ListGroup 配置；刷新示例按组设置一次，Android 设置页说明修正为现有的方向内缩，iOS 导航箭头不另设 size。列表行焦点与读屏、尾部独立点击、折叠行和刷新取消/切换物理操作共 14 项通过。
- iOS 展开行使用 Flutter 现成的 ExpansibleController，移除 IosExpansionTileController 和 additionalInfo（徽章直接组合到 title）。IosTabScaffold.controller 改用 ValueNotifier<int>，不再需要 IosTabController；通过 value 切换，负数、越界和禁用下标统一回到第一项可用页。骨架屏和标签正文用 Visibility 保留隐藏子树、停止动画并排除焦点。
- Windows 列表、网格和拖动列表共用一套定高虚拟视口，恢复焦点时校验反查结果的业务值。WinListSource 的 itemCount、itemAt 仍是同名构造参数，读取统一用 length 和 [index]。搜索建议按行缓存内容，保留组字、历史回填和旧候选失效检查。
- WinSelectionItem 与 WinListBox 一样在回调前核对当前项目，失效的读屏、单双击或右键动作不再选择或打开旧文件。保留首击立即确认、第二次按下打开与右键菜单坐标。
- Tree 统一使用 TreeController、TreeEvent。展开箭头从 Components.icons.treeExpand 读取，截断提示在平台 State 构建。Android 默认整行点开，Windows 默认首击选中、双击展开。用父约束定高，Windows 的 active、rowHeight 使用 WinTreeThemeData。
- 树的 RenderTreeRow 挂载和复用时直接读取当前 TreeRow，不再复制和传递两套配置。保留按页测宽、分支平移和离屏宽度缓存；展开与收起由行暴露给读屏，去掉已经被 ExcludeSemantics 隐藏的箭头语义。
- TreeState 和 TreeController 直接共用节点索引与视口登记，不再经 TreeViewAttachment、TreeProjectionChange 转发。行上的右键、延迟单击、悬停、读屏选择与展开都对照当前索引项和可见性，避免在节点移除后写入已不存在的 selectedKey，或在换控制器后操作另一棵树的同键节点。
- Card 统一卡面焦点、禁用、选中和区域语义，取消 inheritTheme。原 AndroidCard 的点击使用 event.onTap，variant 和 loading 收到 Tokens.card 的 AndroidCardThemeData，普通 Style 覆盖仍然有效。顶栏和底栏不再借用卡片绘制。

### 表格、列与控制器

- Table 取代 AndroidTable 和 WinDetailsView。移除 icons 及 checkboxBuilder、expandButtonBuilder、sortHeaderBuilder；应用图标和平台 State 负责标记、热区和反馈。每张表仍可指定读屏文案和未排序标记。显式 TableStyle 保留整套外观，调整平台预设使用 Tokens.table 的 AndroidTableThemeData 或 WinTableThemeData。
- 表格单独保留一个排序状态 `sortState`，方向、排序列分别取其 ascending、columnKey。没有内置渲染方的 TableTagOption / tagOptions 已删，业务状态列直接在 slotBuilder 里匹配原始值；排序和列缓存兼容原有格式。
- TableColumn 用 initialSortAscending 一处声明表头排序：不传关闭，true 首次升序，false 首次降序；删除 sort 开关。TableHeaderCellScope 只检查 toggleSort != null 和 ascending != null，分别取代 sortable 和 sorted。保留程序排序、清除、服务端回调和自定义比较器，TableStyle.sort 的图标样式不变。
- 序号列 index 只接收起始整数，定制内容使用既有的 slotBuilder。移除纯转存的 sortField，远程字段可用列 key 或由请求层映射；普通列宽下限、对齐及调宽属性直接读列声明，不再重复提供控制器查询。
- TableColumn.title 负责表头内容；格式化和自定义组件都从 slotBuilder 返回，不再同时提供 headerBuilder、formatter。TableSort 只保留列身份和方向两项记录。控制器用非空 id 显式启用列配置缓存，取消 cacheEnabled；切换 id 不删除存档。修复恢复列序时丢失同名列、手动取消固定后再次变回固定的问题。清空尺寸用空映射，批量更新保留数据、行列和排序等联动项。
- 表格序号只在 Table 行内按绝对序号绘制。删去未导出的编辑器多行模式、相对行号、快照回调及成组的配置转发，保留单行 RenderBox。普通行共用控制器已按真实序号范围测好的宽度，局部排版变化或系统字体替换才重测。
- TableController 的 summaryBuilder、rowStyleBuilder、headerCellBuilder、rowResizable、columnReorderable 只在初始化时设置，不再重复提供 setter 和 update 参数。数据、行键、固定行、焦点、空态、排序和尺寸仍能动态更新。分组换序、固定和显隐共用列身份索引，批量换行键与数据不会用新键查询旧数据。表头作用域只保留由列下标推导的 isGroup；原 sorted、sortable 分别检查 ascending、toggleSort 是否非空。
- TableController 的 data、columns、columnWidths、rowHeights、localSort、sortRequired 批量和单项替换都用 update(...)，去掉六个原样转发的 setter。当前行、勾选、展开按 currentRowKey、selectedRowKeys、expandedRowKeys 写，行对象仍可读，不再另设三个同义行对象 setter。单行命令照旧，列宽行高改一项不复制整张映射。换数据或换控制器时，旧行上延迟到达的单击、双击和右键都不能提交给新记录。
- TableColumn 的序号列沿用 align，去掉重复的 indexTextAlign；需要标题不同对齐时用 headerStyle.textAlign。分组和叶子共用表头，过期的排序命令不再改动换绑后的控制器。TableController.update 先检查列键、行高与列宽，不再分多步写入缓存，当前行按最终展示次序补位。
- TableColumn.headerAlign 合回 headerStyle.textAlign，分组表头和可排序表头共用这个方向。TableStyle 直接用 table.border、圆角和阴影，不再传 border 开关及 frame；currentRow: null 替代 highlightCurrentRow: false。移除表格本身从不读取的 loading、loadError，异步状态由 emptyBuilder 返回的内容自行决定。已同步示例与生成的 copyWith；基础、Android 和 Windows 共 23 项表格行为检查通过。
- TableController 不再并列提供完全相同的 clearSelection() 和 unselectAll()，统一使用后者。传 where 时只增减本页匹配行，不传条件取消时包括隐藏与跨页键。批量选择和展开行快照分别共用计算，查询计数只保留列规则和最近一次外部条件，不再不断累积旧闭包。12 项选择、受控撤销、翻页与编辑操作检查通过。
- 表格视口：绝对槽位交给 Flutter 的 updateChildren 按行列业务键复用；滚动只处理进入和离开窗口的元素。删除 _RowExtents 的重复测量表，ExtentIndex 统一估算、显露和前缀查询。解析列时保留共享祖先路径和顶层位置，不再让同名列的字符串键决定拖拽所属分组。

### 应用栏、导航、分页与滚动

- 顶栏：AndroidAppBar 和 IosNavigationBar 合并到 AppBar.buildToolbar，原有自定义内容仍用 AppBar(child: ...)。不必传 context 或再包一层 AppBar。iOS 的 middle、trailing 分别对应 title、actions；本地化读屏名和 Material 投影、遮罩由已有 Tokens.appBar 下的对应平台主题处理。
- 删除纯转发的 IosPageScaffold。用公共 Scaffold 的 appBar、body、footer 和 style.bgColor，不再重复一套 navigationBar、child、bottomBar、backgroundColor。移除既不布局也不绘制的 sidebar 和 hasSidebar，实际分栏仍由 IosNavigationSplitView 提供。
- 普通页签统一为 Tabs；tabBuilder、stripBuilder、tabStyleBuilder 改由平台在 TabsState 中实现。minTabWidth、maxTabWidth、minTabHeight 由 tabStyle 的同名尺寸（去掉 Tab）表达。Tokens.tabs 对应单项外观，容器样式用 style。AndroidTabsThemeData 控制溢出箭头和指示条，IosTabsThemeData 控制越界滑选。WinDocumentTabs 继续负责加页、关闭和拖放，直接使用同一套 TabsState。
- BottomTabBar 统一使用 selectedIndex、children、onChanged。导航项目的装饰交给 BottomTabBarState，公共 Widget 不再传 itemBuilder。iOS 底栏与固定页签共用 IosTabsThemeData 的越界跟随能力，分别读取各自的 token，颜色由 itemStyle 控制，不再从 IosTabScaffold 重复转发。
- Windows 导航：WinNavigationView.items 使用 SelectOption，title / icon / badge 改 label / leading / trailing。移除 paneFooter、paneColor、WinNavigationTile.style。侧栏用 ButtonGroup 的焦点显露，WinNavigationTile 继承 WinCommandLink，不再复制整行激活与读屏。
- 分栏的虚拟侧栏和详情共用业务键索引、选择与定位，不再二次转发给 IosSidebar。单独的列表用 IosScrollView + ListTile；分栏返回名称读取已有的 IosAppBarThemeData.backButtonLabel。横竖窗口切换仍移动原详情和滚动状态。
- iOS 标签页使用 IosTabController 作为唯一索引来源，保留重选、禁用回退和独立路由，去掉重复初值、页面与底栏样式及透传的 Navigator 参数。分页视口用 PageDriver 指定首屏，圆点继承前景色；精简两种滚动视图与 RawScrollbar 的 SDK 转发，保留实际的吸顶、刷新、拖动和控制器。
- IosPageView 只保留 .builder，传 itemCount 与 itemBuilder。已有列表可以按下标返回原页面；指示器、PageStorage 的恢复行为和外部 PageDriver 不变。
- IosSliverScrollView：把滚动内容统一放到 slivers，不再提供同时也能写在列表里的 refreshControl、navigationBar 参数。按下拉刷新、吸顶标题、正文的顺序传入现有组件，滚动条仍使用视口实际绑定的控制器。
- IosScrollView 直接继承 Scroll，把 scrollKey 换成已有 key，折叠栏仍由视口 builder 绘制，滚动、刷新和恢复都使用原 ScrollState。Scroll 每次构造视口只取一次子项，避免大标题重复拼装。Sliver 下拉刷新由停靠动画状态决定任务进度，不再额外 setState；指示器统一在构建时同步时钟。19 项滚动、刷新、分栏和示例交互检查通过。
- IosPageRoute 直接使用路由的两条动画，移除仅转发进度的 IosPageTransition、IosFullscreenDialogTransition 和未消费的 allowSnapshotting 构造参数。普通与全屏的切换仍由 fullscreenDialog 决定，同键 IosPage 被替换时标题、保活、全屏和侧滑都跟随新的页面。
- IosToolbar 从 style.padding 读取内边距，不再另包 Padding；溢出分组与命令一一保存，滑选、读屏和键盘共用按钮激活逻辑。IosContentUnavailableView.search 只接收 query、actions、key，自定义内容走普通构造器；去掉空态的 padding 与 IosLabel.spacing。

### 菜单、对话框、通知与进度

- 提示：AndroidTooltip、IosTooltip、WinTooltip 统一使用 Tooltip。复用 Popup 和 TooltipThemeData，树预览、滑块、命令按钮和 IconButton 直接使用同一入口，不再逐个转发消息、触发方式或弹层控制参数。
- Menu、PopupMenu、ContextMenu、Dropdown 不分品牌入口。WinPopupMenu/WinContextMenu 的 items、getItems 分别改为 menus、getMenus，IosContextMenu.actions 改为 menus，IosMenuAnchor 改为 PopupMenu。统一使用 MenuItem(title: …)；iOS 危险命令通过现有 style 设系统红。行装饰、默认样式和助记线由各端 MenuState 提供；显式系统菜单和收纳面板不叠加应用的行效果。
- MenuBar 复用公共弹层、键盘与业务键索引，移除 MenuBarItemState 和三份相同的面板工厂。itemStyle、menuStyle 通过现有 Tokens.menuBarItem、Tokens.menu 设置；Windows 的 compact、globalShortcuts、accessKey 迁入 WinMenuBarThemeData。
- 菜单：Menu 不再传 desktop、accessKey、backIcon，由已有 MenuState 覆写决定交互和返回标记，Windows 顶层助记键仍可经 WinMenuBarThemeData 配置。去掉 PopupMenu.menuBuilder 和 PopupMenuItemsBuilder，外壳用 popupBuilder，数据走 menus / getMenus；Android 更多菜单直接提供 style。ContextMenu 去掉 popupBuilder，triggers 省略即右键/长按。MenuBar 移除 viewportPadding 和 transition；各菜单入口不再透传 hoverIntent，显式控制延迟仍可直接使用 Menu。
- 对话框：统一用 Dialog.show 和 Dialog，旧 placement 直接用已有 alignment。标题、正文和底部按钮留白转为平台布局职责，Material 2/3 共用一份计算。确认和取消沿用 DialogActions.of；定制停靠、根导航器、遮罩名称和路由设置直接交给 Dialog.show，不再由 AndroidDialogConfirm.show 重复转发。仍支持异步否决、焦点恢复和独立的系统警告框或可拖动窗口。
- IosAlertDialog.show 负责确认、取消、异步检查和破坏性操作。自定义 IosAlertDialog 只接受标题、内容和 actions，不再接收与自定义按钮互斥的确认参数。Android 确认与取消仍共用 DialogActions，按钮就地读取同一份加载状态。
- iOS 的居中弹窗、轻量底部弹窗和 Sheet 由各自的 show 捕获发起位置的主题、方向与减少动画设置。直接 push 路由不再手工传入 themes、textDirection 和 reduceMotion。
- iOS 的两个自定义弹层 show 不再重复转交 barrierColor、maxWidth、requestFocus，IosSheet.show 不再重复转交 topGap。底层路由构造仍支持这些设置，文档写明直接 push 与 show 的环境捕获差异。原有的版本宽度、停靠位置、标签、过渡曲线和取消结果不改。
- 抽屉统一调用 Drawer.show。原有三种滚动交接、弹簧、遮罩和返回行为不变。Dialog 和 Drawer 在 push 前复用端内遮罩默认值，Android 的侧边宽度、底部面板和圆角来自同一份计算。
- NoticeController.bottom 共用底栏、键盘、安全区避让和高度登记。去掉 AndroidMessage 的额外面板 Widget 和 AndroidToast 空的版本文件；没有动作的穿透通知不参加焦点遍历。iOS 提示与横幅分别由自身类型分组，自定义分组仍使用 Notice.show。
- Notice 由已有 OverlayEntry 的挂载通知直接开始计时和清理，不用另挂 _NoticeHost 及其 State。删除没有调用方的内部 OverlayTransitions.forward，保留动画登记、退场完成和整棵浮层卸载等待。基础通知和 Android、iOS 的替换、关闭、键盘避让、动作失效等 20 项检查通过。
- AndroidToast.show 移除与 Tokens.toastAlignment 重复的 alignment，单次位置写在 style.vars，正文对齐与浮层位置仍分开。已同步两个调用点和说明，底栏与消息高度监听不变。
- 条形与圆环统一为 Progress 和 Progress.circle，去掉 AndroidProgress、IosProgressView、WinProgressBar 和 WinProgressRing。旧的 0–1 比例使用 max: 1；尺寸、是否描边沿用 style，额外名称由父级 Div.semantics 给出。默认百分比按同一份完成量归一化。删除无业务调用的 fillEndOffset、fillBorder 和 shape 构造参数，刷新箭头移回刷新控件，不再透传 foregroundPainter。
- WinTeachingTip 直接使用 WinFlyout 的窗口和焦点域。原 flyoutKey 改用组件自己的 key，不再套一层 StatelessWidget 和手动释放 FocusScope 节点。WinDraggable 去掉未使用的 feedbackOffset 和重复的 onDragEnd 转发；成功、取消分别使用既有 onDragCompleted 和 onDraggableCanceled。

### 文字、选区、预览与颜色

- 标题与行内修饰类、按钮和单选的已有主题、树与表格的事件声明改用 Dart 主构造。已通过项目生成器复核字段合并，Radio 的 style 仍按字段合并；构造参数及必填性不变。混排选择、软换行复制与点击保留检查通过。
- Windows 的 WinTextBlock 改用 Text；需要选区时外包 SelectionArea。外接 controller 和 contextMenuEnabled 原样交给选区，文字和选区均从 core_widgets/cores.dart 导入，不向公共 Text 添加选择参数。
- 移动选区栏只保留 FloatingToolbar 的 items、isAbove、style、actionStyle，删除 AndroidFloatingToolbar 和 IosTextSelectionToolbar。更多按钮、溢出的菜单样式和滑选或锚定行为由同一个平台 State 给出；选区命令与系统文本处理仍由原宿主决定。
- iOS 放大镜由 IosSelectionStyle.magnifierBuilder 直接绘制 RawMagnifier，移除 IosMagnifier Widget 与转发参数。选区宿主仍负责命中穿透、采样位置和松手退场；独立定制镜面内容或放大倍率可直接用 RawMagnifier。iOS 18/26 真实长按拖选、行尾采样、复制、受限输入等 6 项操作通过。
- Preview 的双击和滚轮各保留一个参数：原 enableDoubleTap: false 改用 doubleTapScale: 1，enableWheelZoom: false 改用 wheelZoomSensitivity: 0。手势、翻页时钟和矩阵由 State 直接持有。animateToPage 返回实际动画的 Future，换控制器也会结束旧动画。
- Preview 在捏合和松手翻页之间共用同一段弹簧驱动。手指数变化时只换算一次局部锚点，变换矩阵原地平移缩放。两指重合不会产生零缩放，清空或移除操作项会取消原有单击和指针；空列表不接收缩放。先在旧实现复现两处交互错误，修改后含重挂在内的 31 项行为检查通过。
- Preview 和 WinZoomView 都直接用已有的 Transform.matrix，组合平移、旋转和缩放，不再创建 Matrix4 中间对象或用多层 Div 分开变换。Windows 视口保留紧约束，不把原始尺寸小于视口的内容放大；窗口关闭后忽略旧工具栏命令。31 + 5 项交互通过。
- Watermark：去掉颜色、字号、字重、字体四个重复参数，统一通过已有 style 指定水印文字；正文需要外框样式时由外面的 Div 设置。移除水印外围多余的 Div，点击仍然交给正文，等值内容不重新绘制。
- Windows 颜色：光谱高度由外部 SizedBox 或父约束决定；色板仍可配置列数和色块大小，间距跟随控件本身。焦点由已有 Focus 管理，旧读屏命令不得在色板重排、缩短、禁用或卸载后串选颜色。
- 颜色编码统一使用现有 ColorExt，移除 IosColorPicker.hex、WinColorPalette.hex。输入或显示不带井号的 RGB 用 color.toHex(hasLeading: false)，透明色用 color.toHex(hasAlpha: true)，原界面的大写字母保持不变。底部导航点击与辅助操作共用 Button 事件和语义。
- 跨平台读屏：月历、iOS 滚轮/色板/翻页、Windows 导航不再把整个 Div 从语义树排除。只隐藏会重复播报的后代；色板键盘与读屏共用下一色值及边界判断。表单错误退场仍排除过期内容。

### Windows 命令与桌面控件

- Windows 命令按钮和菜单按钮的尺寸只由 style 决定，命令语义由 Button.raw 提供。WinMenuButton 与 WinDropDownButton、两种分割按钮共用同一弹层和键盘状态，不再另挂一套开合逻辑。去掉没有调用点的单独定位及按住连发计时参数，保留短按、长按、取消的时序。
- Windows 快速操作把 toggled 合并到 WinCommandButton 的语义节点；大磁贴不再把题注读两遍，角标和实时内容保留。移除重复的展开、对齐与留白包装，由已有的命令按钮样式负责。
- WinCommandBar.commands 直接放 WinCommandButton，移除 WinBarCommand 和每次重新构造按钮的中转。图标命令的 label、icon 分别改为 tooltip、child；收纳到菜单时沿用按钮的禁用、选中和回调，纯文字按钮也不重复显示。
- Windows 工具带的手柄与整行同高，移除 gripHeight；命令栏从外层高度和各按钮已有的 style.width 计算整项收纳，移除 extent；评分由父级约束尺寸，不再设 size。评分读屏操作取当前分数和步长，卸载后不提交。12 项跨行拖放、键盘、锁定、命令收纳和评分检查通过。
- WinCommandLine 删除 color、fontSize，不再用两个字段和两个 getter 缓存输入样式。提示符和命令正文共用 Tokens.input 与祖先文字样式，命令窗口在外层设置一次输出和输入的颜色。通过历史回退、组字、Tab 补全、中断、示例清屏和窄屏长路径操作检查。
- WinSimpleComboBox：高度交给外层约束，输入错误使用 Tokens.input 的 WinInputThemeData.error。列表回收或重排后旧行命令失效。
- Windows 单条提示使用已有的 WinMessageBox.show（默认只有确定），移除 WinDialog.alert。确认和输入仍走各自的返回类型。复用 Dialog.show 捕获的主题和路由的关闭规则，退场期间不再把重复的确认、取消或关闭操作交给下层路由。
- WinHistoryChart 只保留 divisions 表达网格数（0 隐藏），不再同时维护 showGrid。指针、选择或重绘相关的旧行为不能靠删功能换行数。

### 示例与交互核对

- Android 画廊 25 个文件、70 项交互检查通过。清理两处迁移遗漏：搜索输入不再用已移除的 AndroidINPUT 作为精确匹配词；父菜单与子菜单都使用 Menu，先断言共两层，再用排序命令所在的父层核对展开方向。保留原有组合输入、排序与焦点断言。
- 根目录示例的单选查找改为能同时识别 Radio<String> 和独立 Radio 的类型判断，按钮交互在 App 下只定位按钮内的 Div。示例交互 23 项通过，不动 /button 的滚动实验。子项 preventDefault 取消按钮组和页签的点击但不影响后续键盘提交；Windows 侧栏读屏使用 Button.wrapSemantics，已卸载的入口不再切页。上述导航、按钮组交互 21 项通过。
