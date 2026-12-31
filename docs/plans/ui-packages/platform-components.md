# 全部 UI 实现的替换方案

**2026-12-31 · 设计提案，尚未实施**

**基线**　`267bdf94`。范围包括 `core_widgets` 的 Core、Base、三个设计系统、两个包内示例、根示例、文档预览和基准。文中的“删除”“迁入”“改用”均指目标改动。现有 [按钮实验记录](platform-button.md) 可用于复现，里面的兼容建议不再作为本方案的实施要求。

## 先看结论

把一次平台选择放到 `main()`，把需要平台接管的组件放到 `createState()`，把持续变化的颜色、字号、焦点和动画留在各自原来的更新路径。**消除同一个控件的两份声明、两份状态和两套安装方式。** 迁移后的业务代码只使用一份公共声明。换设计系统时修改应用入口，组件调用保持相同。

全量替换的单位是**一项用户行为**。以搜索式选择框为例，焦点交接、查询、候选高亮、表单提交和弹层关闭只走一个 `SelectState<T>`。Windows 只改快捷键、面板和触发器，Android 只改自己有差异的部分。若仍然是 `Select → 平台 State → WinComboBox → Select`，迁移已经失败。即使加一个布尔值切断递归，也仍有两套所有者。

| 当前的重复 | 最终只留下 | 明确删除 |
|---|---|---|
| 全局实例、局部实现作用域、按钮示例自己的全局变量 | `Components.instance` 一处存储，`App` 一处根样式 | `ComponentProvider`、`_ComponentScope`、示例单例、运行中写实现的入口 |
| `Button extends Div`、`ButtonFactory`、`ButtonElement`、三端成品壳 | `Button`、可直接工作的 `ButtonState`、各端有实际差异的 State、最终 `Div` | 按钮专用 Element 分派、三份同义声明、过渡构造器 |
| 包装、继承、typedef 同时表示一个控件 | Base 的一个 Dart 类型，品牌包直接导出同一声明 | 同义前缀控件、别名、旧参数兼容分支、转发类 |
| 表单注册、值绑定、候选列表、路由在内外两层分别维护 | 已有模型、会话、控制器各一份 | 用来在壳和内部控件之间转发状态的监听、Key、回调 |
| 已经可以靠样式或既有 builder 完成的平台差异 | 原来的样式、渲染或行为入口 | 只返回父类结果的 State、只转发参数的工厂、重复默认值 |
| 真实的端专属功能 | 端包内的原生实现，例如窗口管理、Sheet 路由、系统文本命令 | 为凑三端对称而制造的空实现、通用参数袋和占位 API |

**接受的破坏**　删除旧类名、继承关系、旧参数名、按子树切换实现、同一实例运行中替换设计系统、旧 Widget 类型查找。仓库内全部调用同步切换。不提供旧导入门面、`@Deprecated`、双写、版本开关、自动兜底、迁移期双轨或第二套注册表。现有用户功能按下文逐项迁移，旧 API 失效不能成为漏掉某个行为的理由。

**不承诺提速。** 对裸 Button，现有 `ButtonElement` 已是 `DivElement`，切换后多了 State 与 Element。对原来套一层成品 Widget 的按钮，外壳可以消失。两者的性能基线不同。是否采用某个具体实现要看同功能下的实际代价。

### 阅读顺序

| 要解决的问题 | 直接阅读 |
|---|---|
| 唯一入口和局部配置 | [1. 包边界](#scope) · [2. 移除 Provider](#installation) · [3. 哪些要分派](#dispatch) |
| 普通控件、输入与提交 | [4. 按钮和热区](#button) · [5. 表单和编辑器](#forms) · [6. 选择和草稿](#pickers) |
| 大型控件与弹层 | [7. 数据与导航](#views) · [8. 菜单和路由](#overlays) |
| 旧名称具体去哪 | [9. 三端 314 个名称](#exports) · [Android](#android) · [iOS](#ios) · [Windows](#windows) |
| 怎样切换和验收 | [10. 调用方](#consumers) · [11. 实施顺序](#order) · [12. 验证](#checks) · [13. 删除检查](#removal) |

<a id="scope"></a>

## 1. 基线与硬边界

[工作区清单](../../../pubspec.yaml) 实际只有 `core_widgets`、`android_ui`、`ios_ui`、`win_ui` 四个 UI 包。`benchmarks` 独立计时。`packages/material2_ui` 没有受控的包源码或成员声明，M2/M3 在同一个 Android 包。没有另外三个需要凭空补齐的 macOS、Linux、Web 品牌包。运行平台、输入设备和选用的设计系统分别处理。

| 证据 | 当前事实 | 对替换的约束 |
|---|---|---|
| [Core 根入口](../../../packages/core_widgets/lib/src/cores/component/components.dart) | 首次读取也会锁住 `Components.instance`。`App` 限制根位置。`ComponentProvider.of` 却先读局部实现 | 必须在第一次读取之前完成选择。移除作用域时也要迁移它合并的样式 |
| [Base 入口](../../../packages/core_widgets/lib/base_widgets.dart) 与 [依赖测试](../../../packages/core_widgets/test/imports_test.dart) | Core 和 Base 在同一包。Core 不得经 import、export、part、条件导入绕回 Base | 组件 State 工厂放在 Base。Core 不认识 `ButtonState`、`TableState` 等控件类型 |
| [组件实验](../../../example/lib/src/pages/platform_button/button.dart) 与 [示例测试](../../../example/test/src/pages/platform_button_test.dart) | 工厂无参，每挂载一次产生一个 State。预览区通过对象身份主动重挂 | 只证明该预览可换。切掉按子树切换的产品需求后，正式组件无需平台 Key |
| [旧 Base 按钮](../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart) | 通过 `createElement` 注入，`_bind` 同步声明，部分语义可复用 | 要核对首挂、更新、焦点和读屏，不能只换工厂返回值 |
| [Android](../../../packages/android_ui/lib/android_ui.dart)、[iOS](../../../packages/ios_ui/lib/ios_ui.dart)、[Windows](../../../packages/win_ui/lib/win_ui.dart) | 同时存在别名、Widget 子类、外层组合、静态调用、渲染和路由类型 | 不能按前缀批量改名。以实际类型定义和调用约定为准 |

本次工作树用 `git grep` 对 Dart 文件检索 `ComponentProvider|Components\.instance|ButtonFactory|ButtonElement`，共命中 **141 个文件**，单独检索完整单词 `ComponentProvider` 命中 132 个。其中四包 lib 分别为 Core/Base 15、Android 10、iOS 4、Windows 13，四包 test 为 18、21、13、14，两个品牌 example 为 10、8，根 example 为 9，docs 为 6。数字包含导入、注释、测试和目标 API，只衡量上述四个词的影响面。仅改这些文件仍会遗漏前缀组件、旧构造参数、导出限制、类型断言和实际调用。

### 1.1 依赖与扩展归属

1. **Core** 继续只有 `Components`、`App`、`Div`、图标、滚动、选区、编辑、浮层、菜单等底层协议。`widgets.dart` 的 `ModelValue` 和 `PageDriver` 不接触品牌。`event.dart`、`style.dart` 聚合了 Base 配置，不能把它们当绕路入口。
2. **Base** 在现有 `src/base_widgets/` 内定义 `PlatformComponents extends Components`，由 `base_widgets.dart` 导出。把实验中的分派职责搬进来。保留一套可直接使用的基础实现，默认方法返回具体的 Base State。不要再有 `AbstractButtonState → CoreButtonState → 平台 State` 这类空层。
3. **端包** 的 `AndroidComponents`、`CupertinoComponents`、`WinComponents` 直接继承它。一个端包可以不覆盖某项，此时继承基础实现。没有该端成品的功能明确标成“基础呈现”，不要把可调用误报为已有该端风格。
4. **导入** 端包使用 Base 的公开类型。应用从所选端包的同名导出拿到公共控件，也可直接导入 Base。品牌包内的 State 若跨 Dart library 被工厂引用，放在端包 `src` 下并使用可见类名，根入口不转导。不能跨文件 import 私有 `_State`。保留既有合理的 `part`，不把整个包拼成一个 library。
5. **库内依赖** 工厂文件精确 import 具体 State 文件，控件只 import 所需的安装类型和自身依赖，避开从自己的聚合入口反向导入。声明间循环引用不应伴随顶层相互求值。工厂不能在顶层变量、类静态初始化、主题常量初始化时抢先读取单例。

### 1.2 唯一安装方式

以下代码给出目标契约，省略不相关方法。这个方案选择**使用 Base 的应用显式安装一次**。裸 Core 继续允许默认 `Components`。无品牌的 Base 程序显式安装 `const PlatformComponents()`，不依赖某个成品包。这样不会出现配置来自对象 A、组件来自另外一份默认对象 B 的情况。

```dart
// Base。只做类型收窄，唯一存储和 setter 都在 Core。
class PlatformComponents extends Components {
  const PlatformComponents();

  static PlatformComponents get instance {
    final value = Components.instance;
    if (value is PlatformComponents) return value;
    throw StateError('使用基础组件前，请在 main 中安装 PlatformComponents 或其子类。');
  }

  ButtonState createButtonState() => .new();
  SelectState<T> createSelectState<T extends Object>() => .new();
  TabsState<T> createTabsState<T>() => .new();
}
```

```dart
// 应用入口。其他设计系统只替换这一行安装声明。
void main() {
  Components.instance = const AndroidComponents(version: .m3);
  runApp(const App(child: MainApp()));
}
```

```dart
// 分别位于 Button 与 Select<T extends Object> 的类体中。
@override
ButtonState createState() => PlatformComponents.instance.createButtonState();

@override
SelectState<T> createState() => PlatformComponents.instance.createSelectState<T>();
```

- `PlatformComponents.instance` 是类型化的只读 getter，返回的对象和 `Components.instance` 恒等。没有第二个 setter、第二份缓存、reset 或“没注册就猜品牌”。如果要提前报告错误，在既有启动入口检查一次，不能把 `App` 改成依赖 Base 的容器。
- 端包内部可用文件级 `AndroidComponents get components => Components.instance as AndroidComponents`。前提是该代码由对应端的工厂或已明确安装该端的专属入口执行。禁止把这个 getter 转导到应用。**可以收窄全局实现，不能把公共 `widget` 强转回已经删除的品牌 Widget。**
- `App` 位于根视图，包住 `WidgetsApp`、`CupertinoApp` 或现有应用壳。根应用的 `App`、根样式、主 Navigator 各由一个位置安装。标签页的独立 Navigator 保留。注册不放进 `build`、路由、页面、`WidgetsApp.builder`，也不在遇到异常后再次写实例。
- 每个 isolate 一次。多个视图共享同一 isolate 时共用设计系统。普通 rebuild、热重载、GlobalKey 搬迁都不能被用作更换类型的机制。新预览实例按第 10 节处理。

<a id="installation"></a>

## 2. 移除 ComponentProvider 后，原来的职责逐一落地

删掉 `ComponentProvider` 时，最容易出错的是丢掉它同时承担的根样式合并、InheritedTheme 捕获与局部依赖通知。查找替换 `of(context)` 只能完成其中一部分。

| 现有读写点 | 迁移后的来源 | 要防止的错误 |
|---|---|---|
| `Components.style`、`App._rootStyle`、`ComponentProvider.build` | `App` 根部合并应用样式一次。局部色彩、字体、组件预设用已有 `Div(style: …)` | 局部反复铺整份品牌主题，清掉父级变量。漏掉 `onDark` 颜色、图标和选区补齐 |
| `ScrollState`、`EditableState`、Table 滚动条 | `Components.instance` 提供默认 physics、scrollbar、refresher、overscroll。仍把真正的视口 context 交给现有 builder | 误把品牌当设备。内外滚动、触摸和桌面输入仍走原 ScrollBehavior，实例配置优先 |
| 选区 host、文档选择、输入框右键、`styles/selection/menus.dart`、`FloatingToolbar` | 实现由 `Components.instance.selectionStyle` 与 `icons` 提供。颜色和可变样式仍从选区宿主读取 | 菜单和工具栏选到不同实现，禁用命令复活，Overlay 读取错误的背景和缩放 |
| `PlatformIcons.current` 在 Checkbox、Tree、Table、Select 的直接回退 | 先显式图标，再取 `Components.instance.icons`。只有 Core 默认 `icons` 自己决定设备回退 | Windows 运行 Android 主题时混入桌面箭头。禁止让 `PlatformIcons.current` 再反查 `Components.icons` 形成循环 |
| Android 的 `context.useM3`、`withRipple`、输入对比度、菜单前景色 | 设计版本、原始调色板读同一个 `AndroidComponents`。实际背景、交互色、明暗从局部 StyleContext 读 | 波纹 M2、表面 M3。把局部覆盖当作品牌基准，导致对比度计算错误 |
| `CupertinoApp → CupertinoTheme.build`、`CupertinoComponents.of`、`ControlSkin.of`、`GlassSurface` | 删除重复安装和局部版本入口。版本与选区行为在启动时指定。`CupertinoTheme` 继续传播文字、动态色和亮度，局部 `Div` 承载已有样式 | 只改 `of` 会让玻璃路径在找不到旧作用域时静默跳过。不能把 `selectionStyle` 命令构造器误当作普通颜色变量 |
| Win 的 `ControlSkin`、MenuStyle、Frame、Dialog、PropertySheet、Calendar、ColorPicker、InputFrame、TextEditor | 固定实现、默认语言与启动预设从 `WinComponents` 读取。动态样式跟随已有 `MediaQuery`、`ThemeModeProvider`、`WinFluent`、`Style.vars` 和输入主题 | 不能再用替换整个实例刷新强调色、标题栏和光标。`FrameScope` 与 `WinFluent` 仍需对应 context |

### 2.1 什么固定，什么继续动态

- **启动固定**　Android、Cupertino、Windows 或自定义类型。本方案也把 `AndroidVersion`、`CupertinoVersion`、Windows 的 `win7` 基准外观放在启动参数里。删除同一控件树无损跨版本切换。测试与画廊按版本独立启动。高对比度仍能在当前版本下压过玻璃、阴影或 Aero 装饰。
- **保留运行时变化**　亮度、窗口尺寸、文字缩放、RTL、强调色、高对比度、动画偏好、输入法、安全区、焦点可见性、悬停、按压、选中和禁用。这些值不能在工厂里取，更不能用平台 Key 触发重新挂载。状态色由已有的 Style 机制处理。明暗覆盖只改绘制属性时应检查没有额外布局。
- **Windows 偏好**　当前 `DesktopApp` 每次根据 `DesktopSession.prefs` 构造新 `WinComponents`。拆开之后，`prefs.accent` 更新主色变量，文字和图标跟随已有排版 Div，`caretColor/width/motionDuration` 走现有 `CaretStyle` 与输入主题，文本编辑器也要消费同一来源。标题栏着色由窗口框架读取当前窗口设置或已有局部样式，不能在通用 Button 上加字段。窗体激活、高对比度和可变强调色要共同参与决策。保留 `WinFluent` 的局部密度和弹层捕获。
- **不删局部行为作用域**　`Form`、`FormItem`、`RadioGroup`、`CheckboxGroup`、`ScaffoldScope`、`FrameScope`、各 Navigator 与选择、弹层会话解决的是身份、所有权与更新范围。删除 `_ComponentScope` 不能顺手把这些对象改成全局对象。
- **弹层与新路由**　原 `_ComponentScope` 是 InheritedTheme。移除后，全局实现天然一致，局部变量未必能穿过 Overlay 边界。用既有 Popup、Menu、Route 的主题捕获与样式传递，对比锚点和面板的配色、缩放、方向、语言、选区和 Fluent 密度。只传屏幕上实际需要的环境。不得重装另一个 App 或在每个浮层复制整棵局部状态树。

<a id="dispatch"></a>

## 3. 组件分派的判定方法

先沿调用链寻找**持有真实状态的位置**。同一个平台差异只选一个接入点。表里的“工厂”均指 `PlatformComponents` 的普通实例方法，没有注册表。

| 已有实现特征 | 处理方式 | 本仓库例子 |
|---|---|---|
| 端包需要参与挂载、值更新、焦点、动画、编辑或页面状态，并且已有合适的公共 State | 工厂直接返回该 State 子类，删除外层声明，复用已存在的生命周期 | Input、InputNumber、Switch、Select、Picker、Tabs、MenuBar |
| 端包必须改按钮、指示器或某个复合控件的整体结构，旧结构基于 Div 子类、包装或私有 State | 把真正的公共行为放进一个可复用 State，替换原分派。原有私有 State 可直接调整可见性 | Button、Checkbox、Radio、可交互 Card、AppBar、Tag、Table、Tree |
| 现有 builder、主题、样式足以表达全部差异 | 保持原 Widget 和 State，通过已有预设和插槽渲染 | Slider、Divider、纯样式列表行、进度绘制、部分 GroupBox |
| 真正状态在子节点，外层只换排版或装饰 | 将差异下沉到已有布局或那颗状态节点。若确实需要替换整段结构且没有扩展点，用一颗 State **替换**原壳，禁止外壳和工厂同时存在 | ButtonGroup 的 `_GroupBody`、BottomTabBar、PopupMenu、ContextMenu、ListTile |
| API 在挂载前执行或本身不挂载 | 继续在原位置做纯计算、调用已有路由和会话。平台只决定参数、内容或过渡 | Dialog.show、Drawer.show、Notice.show、Menu.popup、AppBar 首选尺寸、Calendar 日期计算 |
| 窗口、专用导航、平台交互模型与普通控件无对等物 | 保留真实专属组件，并改掉其内部旧调用 | Windows 工作区、iOS Sheet、Android 系统选区操作 |

### 3.1 Base 的 46 个公开 Widget 怎样处理

表中按当前声明归组，包含抽象类与作用域。右侧是本方案建议的最终责任。`Drawer` 和 `Notice` 为静态 API，在第 8 节单列。

| 当前声明 | 目标 |
|---|---|
| Button、Card、ListTile | 外壳与原基础控件合成一颗，只有结构和反馈确需变化的端提供 State |
| Checkbox、Radio、Switch、Tag、Input、InputNumber、Select、Picker、DatePicker、TimePicker | 在现有行为 State 上分派，原来的 Widget 覆写随调用点迁入。只变一个图标时不覆写整套行为 |
| AppBar、Tabs、MenuBar、Table、Tree | 在现有整控件 State 上分派，控制器和复杂交互不搬到行、列、标题或单元格里 |
| BottomTabBar、ContextMenu、PopupMenu、Dialog | 需要不同的面板或交互结构，现有无状态外壳直接替换为一个公共可分派声明。原有的 Overlay 与路由会话仍有自己的生命周期，不再保留同职能品牌壳 |
| ButtonGroup、Form、FormItem | 保留组的真实状态和表单作用域。复用已有组体与 FormState、FormItem State，平台结构差异在实际构建处解决，不新增一套外部 owner |
| CheckboxGroup、RadioGroup、TagGroup、Slider、Scaffold、ScaffoldScope、DialogActions | 复用原行为和现有主题或 builder。没有平台工厂 |
| Badge、Divider、GroupBox、ListGroup、Dropdown、Tooltip、PopupBubble、OverlayTransition | 共用原声明、布局与绘制入口，差异回归实际预设、现有插槽或使用处。没有同义品牌壳 |
| Calendar、PickerField | 保留原抽象算法和会话基类，具体面板或字段承担差异。不给抽象类再配一个空实现 |
| LoadingWidget、Skeleton、Watermark、Preview | 原功能独立。只迁移内部对退役接口的调用 |

### 3.2 每个落地组件必须能回答的五个问题

1. 输入参数现在由哪个公共声明保存？删掉的每个品牌字段落到哪个已存在的参数、Style、插槽或端内算法？不再支持哪个语义？
2. 谁是值、焦点、模型监听和动画的唯一所有者？如果业务控件已经有 State，不得再保留一颗内层同功能 State。
3. 平台原来覆写的是 Widget 方法、State 方法、静态方法还是 extension？`createState` 只能替换 State。Widget 上的默认值、实例方法和静态调用必须逐一处理。
4. 最终是否能走到已有 `Div`、`Editable` 内核、视口、绘制器或路由？顺着辅助方法继续展开，避免经第二个控件间接回到自身。
5. 改动换掉了哪些旧类、导入、构造器和监听？若一项新工厂没有消除原实现或没有实际差异，撤掉这项工厂。

### 3.3 Dart 与生命周期细节

- 一个工厂无参数，每次返回新 State。`createState` 不读 context、不传 widget、不预先创建焦点或控制器。需要 widget 的值在绑定后经 `widget` 读取。工厂对象可以是 const，不可缓存某颗 State、BuildContext、Widget、回调、活动会话或动画。
- 泛型边界沿用声明。`Select<T extends Object>`、`Picker<T extends Object>` 和 `Tabs<T>`、`ButtonGroup<T>` 的约束不同。工厂、返回类型与具体覆写逐层转发 `T`，不能用 `dynamic`、`Object` 或 `as` 补齐。`DatePickerState` 当前继承 `PickerFieldState<DateTime>`，要保留与 `State<PickerField<DateTime>>` 的真实关系，不能未经核对把 widget 当成已删除的端类。
- `_CheckboxState`、`_SwitchState`、`_TableViewState` 等跨包需要继承时，直接改现有类型的可见性。仅开放真正需要的受保护方法。Dart 的 `_foo` 在别的 library 不能覆写，extension 也不做运行时多态。把需要分派的那个调用点改成实例方法，保留纯计算 extension。
- 原构造器给定的数值默认会掩盖平台默认值。例如 Windows 单选/多选面板默认上限不同。若参数允许省略，保留“未指定”直到 State 解析，显式值原样生效。不要通过与某个常量比较猜测调用者是否传了参数。与所选项计算、表单值相关的默认仍由公共模型决定。
- `didUpdateWidget` 处理新声明、旧焦点、旧 notifier、controller 和参数变更。`didChangeDependencies` 只重算实际受环境影响的部分。注册新监听前解绑旧监听，`dispose` 只释放自己创建的资源。`deactivate` 中止必须依赖原树的指针或定位，不能把可重新挂载的外部控制器一起销毁。
- 外部 `GlobalKey<InputState>`、`GlobalKey<SelectState<T>>` 等继续对准持有行为的真实节点。没有父级命令需求就不用 Key。原包装层用来穿透调用子树的 GlobalKey 随壳删除。标记位置、动画锚点等有几何职责的 Key 单独保留。
- 只对确实触发 `no_logic_in_create_state` 的委托做局部处理，不全仓关闭检查。若品牌代码使用 Hooks，不能迁到普通 `State.build` 后继续直接调用 hook。将资源归入现有 State，真正独立的波纹装饰继续拥有自己的动画生命周期。

### 3.4 样式的唯一合成点

[现有变量键](../../../packages/core_widgets/lib/src/cores/component/token.dart) 已能传递预设。保留有消费者的 `Tokens`、`Style.vars`、`Style.onDark` 和组件专属绘制配置。不同时维护一套按组件命名的新 Theme、Resolver 或样式注册中心。

| 旧路径 | 选定语义 | 实现限制 |
|---|---|---|
| 显式外观覆盖 | 公共成品控件的局部 style 覆盖平台默认的对应字段。需要完全自绘的内部热区直接用 Div | 未传 style 直接复用已解析默认值。只在两份非空声明确实需要合成时做一次最终覆盖 |
| 端默认与子树预设 | 根部给品牌默认，局部变量按现有键覆盖。平台 State 按需读取，用已存在的组件字段完成布局 | 不在 Base 和端包各读一次同一个 token。显式提供整份布局 builder 时，不计算即将丢弃的默认子树 |
| 颜色、交互与禁用 | 高对比度、禁用、选中、focus-visible、hover、tap 通过原环境解析。行为禁用由事件和语义控制 | 不用透明度模拟禁用。不可因覆盖颜色丢掉键盘聚焦和读屏能力 |
| 缓存 | 可复用 const、已经按 skin 缓存的无实例样式、预先计算好的固定变体 | 不缓存捕获 widget 的闭包。缓存键必须反映所有被读取的可变输入。不要为避免一次 getter 给每个 State 多挂整份配置 |

`ButtonThemeData` 当前确实被 Android Input、DialogConfirm、ButtonGroup 和 iOS Button 使用。此轮保留它作为唯一的共享尺寸与排版来源，移除端壳里的重复默认和仅用于绕开旧主题的开关。若某个字段只为旧转发而存在，连同最后一个使用点及生成声明一起删除。其他 `InputThemeData`、`SliderThemeData`、`TableThemeData` 等同样按实际读写核对。不能用“一律删主题”换来四处重复的尺寸常量，也不能用“留着兼容”保留无人消费的类型。

<a id="button"></a>

## 4. 先拆开 Button、内部热区和基础视觉控件

### 4.1 Button 的最终调用路径

| 位置 | 应做的改动 | 可以删除的旧物 |
|---|---|---|
| [Base Button](../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart) | `Button extends StatefulWidget`，只存声明。公共 State 建立事件、焦点、语义、最终布局和内容。基础版自己能工作，不预设某个品牌 | `ButtonFactory`、`ButtonElement`、`createButtonElement`、`_ButtonStyle on ButtonElement` 及对外导出 |
| [Android](../../../packages/android_ui/lib/src/components/basic/button/index.dart) | 按一个版本源解析 M2/M3，合并一次调用方覆盖。真实热区、可见表面、进度覆盖和波纹分工保持清楚 | `AndroidButton` 外壳，所有 `return Button(...)` 回调路径 |
| [iOS](../../../packages/ios_ui/lib/src/components/basic/button/index.dart) | 现有带 `GlassSurface` 的 State 直接继承 `ButtonState`。保留按下/移动光源、系统动作字体和减少动态效果 | `CupertinoButton`、`.filled` 的重复声明、向内部 Base Button 转发配置 |
| [Windows](../../../packages/win_ui/lib/src/components/basic/button/index.dart) | 在该端 State 读取 `ControlSkin`，保留普通与强调外观缓存、Aero、Fluent、高对比度、焦点框 | `WinButton`、品牌外层 StatelessWidget 和重复构造字段 |

**公共声明取舍。** 先保留已有的 `key / child / style / event / onTap / disabled / selected / autofocus / focusNode / block / semanticLabel`。`block` 表示布局，`semanticLabel` 解决纯图标按钮的读屏，两者不能因为实验没写而消失。旧 Base 的蓝色默认值取消，基础版保留按内容收缩、居中、键盘与语义。显式宽度优先于 block。默认宽度因子与高度因子只在约束确有需要时补齐，不能让所有 const 样式每帧经过完整 `copyWith`。

**按减法处理端参数。** 不往普通 Button 上添加 `variant / type / loading / minTapHeight / primary / filled / ripple`。端包的同义 Widget 和快捷构造都删除。以下是明确的破坏性取舍。旧签名是否还能编译不作为目标。

| 现有差异 | 替换后的表达与损失 |
|---|---|
| Android `variant/type`、iOS `.filled`、Win `primary` | 普通按钮用平台默认。原本只换颜色、边框、阴影和文字的实例，用现有 `style` 与局部变量明确表达。把现有品牌配色计算移到该端实际使用它的样式声明处，保留 M2/M3 对比度、iOS 18/26 材质、Windows 高对比度处理。删除业务侧通过枚举或布尔值自动请求某一款按钮的便利接口，不用颜色反推意图，不给 Style 塞隐式命令 |
| Android `loading` | 执行方持有忙态。已有提交操作用 `disabled: busy \|\| disabled` 和原内容区的进度覆盖，保留原文字测量与可读标签。把进度呈现留给确实有进度的操作区。不向通用按钮添加 loader、异步协议或隐式等待。LoadingWidget 只负责旋转，不等于原忙态 |
| `minTapHeight` | 对话框等实际使用方保留端内热区算法。扩大有效外层、内层小表面装饰，在同一个事件源上转发波纹。移除普通按钮任意指定该参数的能力，不靠透明 padding 或第二个手势区冒充 |
| 无法只靠 Style 区分的行为 | 例如 iOS 26 着色玻璃的光源分支。将已有专属绘制逻辑保留在真正需要该材质的端内表面，复用原 GlassSurface。普通 Button 不再提供选择该分支的旧快捷入口。若仓库内某个具体用法无法由现有颜色、内容、布局和专属表面表达，单列为行为缺口，不能静默画成普通按钮，也不发明一个隐蔽的参数通道 |

这项选择优先保证统一声明不膨胀。**删除专用入口、不给共同声明加参数、还要让外部代码逐个点名所有旧变体，这三件事不能同时满足。** 本方案放弃第三项中的旧变体点名能力，保留实际场景和内部绘制算法。原来一行使用 `primary` 或 `.filled` 的外部调用必须改写。默认 Windows 按钮不抢占窗口 Enter。真正的默认命令由窗口按键策略决定。

**行为只绑定一次。**

1. `event?.onTap ?? onTap` 为唯一业务回调。继续使用现有 `Button.wrapEvent` 的职责。已有点击和显式键盘策略时原样返回，无回调不加键盘激活。Enter 首按、Space 同一节点松开，各一次，重复键不连发。已有 `.none`、长按、双击和取消配置保留。
2. `selected == null` 是普通按钮。显式 false 是允许选择但未选中。投给 Div 的布尔态与读屏可空态分开。禁用时不能激活，内容仍可读。执行中的操作也必须显式禁用。读屏回调触发时检查当前 mounted、当前有效禁用态和当前回调。旧闭包不能提交旧对象。
3. 实验的 `_event` 为私有，`decorate(Div)` 已经晚于事件构造。iOS 需要在公共绑定前合成指针追踪，Android 的忙态由外部传入有效 disabled。把现有最终 Div 构造从 build 提取为一处受保护的实例方法，接受真正变化的事件、有效禁用、内容与样式。普通实现直接调用，复杂端只计算差异。若该方法已能返回 Div 供调用方装饰，就删掉专门转发的 `decorate` 和空 getter。不要为每个字段建一个 override。
4. Android 普通按钮无额外热区时，原 Div 只装一次 `withRipple`。对话框等原有专属操作区有额外热区时，外层是唯一交互与读屏节点，内层展示，既有 controller 转发至波纹。内层不再获得第二个 Tab 停靠点。保留键盘居中、触点起波、多指、取消、操作区的加载环、M2 阴影与 M3 颗粒效果。只取消重复的默认整面淡化，不能清除用户明确声明的按压外观。
5. iOS 的指针跟踪必须链回原回调一次，光源更新不接管点击和滚动竞争。异步准备透镜完成后检查实例是否仍有效。Windows 默认值可按现有 skin 身份缓存，缓存外再处理本次覆盖和减少动画。

### 4.2 在换掉 Button 前先改完这些调用

| 调用点 | 目标实现 | 需要单独断言 |
|---|---|---|
| [Tag 关闭](../../../packages/core_widgets/lib/src/base_widgets/basic/tag/tag.dart) | `Widget Function(Button item)` 改为接收已绑定的 Div。关闭与主体两个目标，关闭区域用已有激活和语义工具 | 点击关闭不会同时选中。禁用、键盘和读屏仍能区分主体与关闭 |
| [Table 单元格](../../../packages/core_widgets/lib/src/base_widgets/data/table/cells.dart) | `expandButtonBuilder` 改收 Div，语义与事件在 Table 中绑定。平台装饰只读最终 Div，停止转读 `button.semanticLabel` 并重建成品按钮。排序保留表头路径 | 展开不触发行点击。`expanded`、标签、禁用、图标旋转、焦点、排序冒泡分别断言 |
| Table 选择框 | 继续使用受控 Checkbox，`grouped: true` 的请求由表格处理。已有自定义标记与端波纹只各执行一次，删除二次构造 Checkbox 的代码 | 表头全选、半选、行内选择不会重复提交。保留 `StopPropagation` 在装饰外侧 |
| ButtonGroup、Tab、BottomTabBar、MenuBar、Select 触发器、PickerField 触发器 | 既有 Div 继续拥有点击、键盘与专用语义。保留 `Button.wrapEvent` 与 `wrapSemantics` 中真正共用的逻辑 | 单个选择项不是一颗默认成品按钮，不多出焦点与可见 padding |
| AppBar 返回、清除、时钟分段、树箭头、工具栏图标、菜单命令、窗口标题栏 | 已定制形状和反馈的用 Div。只在确实希望得到完整平台按钮时构造 Button | 不能同时响应父级点击，不能阻断原有滚动、拖动或快捷键 |
| Picker 确认/取消、对话框操作、命令链接 | 普通确认/取消可用最终 Button。iOS ActionSheet、Alert 行及 Windows 命令链接等具有独立行语义的保留自身交互 | 同一动作不会关闭两次。异步失败后可重试，返回焦点正确 |
| `Button(...).withRipple()`、`is Div`、`tester.element<ButtonElement>`、向 Div 传 Button 的工具 | 装饰移动到终点 Div。检查实际渲染节点、语义或真实 State。测试用后代范围定位，不能假设页面中只有一个 Div | 不能用放宽为“找到任意 Div”来消除测试失败 |

### 4.3 Card、Divider、Badge、GroupBox、ListTile

- [Card](../../../packages/core_widgets/lib/src/base_widgets/basic/card/card.dart) 有自己的 `_CardElement` 和 `resolveContent`。Android 还组合了 loading、按压波纹、交互区域与遮挡。将公共 Card 及原 Android 外壳收成一套声明，CardState 负责交互与内容布局。删除旧的专用 Element 样式分派。注意 `ValueListenable` 内容在 Div 解包后才知道类型，不能在父 build 里订阅每次数字或文本变化。复用已有 Div 内容处理入口，必要时把原 Card 的内容处理直接下沉为私有 Div 子类，不能再有第二个可调用 Card 或新的 Element 工厂。非交互卡片保留独立的子语义，不能变成一颗大按钮。加载期间保留子树、尺寸和状态，暂停原有动效，屏蔽指针、焦点和读屏激活。
- `Divider` 的 `_DividerElement` 在现有 Div 上处理线条。纯样式差异用 `Tokens.divider` 和原布局，保留像素对齐。`Badge` 统一数量、上限、点状、隐藏、零值与偏移。`visible` 映射为 `!hidden`，计数映射到 `value`。纯显示差异不要生成 `createBadgeState` 和 `createDividerState`。
- `GroupBox` 保留标题与边框缺口的公共布局。Windows 的实际缺口、字号和边线在原绘制与样式入口实现，Android 的分组预设继续使用已有主题。`ListGroup` 只保留分组间距、分隔和上下文，不重复装饰每行。
- `ListTile` 统一 leading、title、subtitle、trailing、禁用、选中和点击。端实现有行结构和反馈差异时，用一颗 ListTileState 替换现有品牌壳，终点使用原行布局。`WinListItem` 的 compact 与外观缓存、iOS 的附件和 Android 行波纹在各端处理。实际无交互的行不得产生多余焦点。`Skeleton / Watermark / LoadingWidget / Preview` 不因本次替换增加平台工厂，内部旧调用照常迁移。

<a id="forms"></a>

## 5. 表单与编辑器先统一数据所有权

### 5.1 现有模型的行为契约

依据 [ModelValueMixin](../../../packages/core_widgets/lib/src/widgets/model_value.dart)、[FormModelValueMixin](../../../packages/core_widgets/lib/src/base_widgets/forms/form/model_value.dart) 和 [输入桥接](../../../packages/core_widgets/lib/src/base_widgets/forms/input/editable.dart) 固定以下用例。`Select`、`ButtonGroup` 等有独立模型实现的组件按其原有语义测试，不强制改继承链。

| 来源或操作 | 谁写入 | 是否由控件触发 onChanged |
|---|---|---|
| 父组件传入不同的 `value` | 公共 State 接收新值 | 否 |
| 外部更改正在绑定的 `modelValue.value` 且值变化 | 现有 listener 接收，通知一次 | 是，不能再由外层品牌监听一遍 |
| 用户完成一次有效操作 | 原 `setValue / commitValue` 写回。异步控件在允许提交时写回 | 按原协议一次。自己写 notifier 触发的回声不能再通知 |
| 表单 `reset / setField` 或更换字段 | 原 `receiveValue` 恢复模型。解绑旧字段，注册新字段 | 否。旧的异步结果、编辑草稿和弹层不能覆盖新字段 |
| 外部受控选择 | 由所属组或表格决定是否接受请求 | 只发请求，拒绝后图形和值均不先行改变 |
| 交互取消、拖动中途被父滚动接管 | 原 State 清理预览和按压 | 不提交取消的结果 |

`value` 与 `modelValue` 互斥。可空类型的普通 null 在现有 mixin 中表示未给值，受控空值继续使用可空 notifier。无本地值且有合法 FormItem.prop 时才由表单接管。保留 `ModelValueMixin` 在前、`FormModelValueMixin` 在后的顺序，表单初值必须在编辑器首次创建 document 前就绪。不得给所有组件再包一层统一的值适配器。

### 5.2 Form、FormItem 和组

- `FormState` 持有 formData、字段注册、重置身份、校验错误、焦点定位和滚入视口。删除 `AndroidForm / AndroidFormState` 别名。CupertinoFormState 的焦点遍历和外观归入同一表单的构建，保留现有表单生命周期。普通表单无需多一份品牌模型。
- `FormItem` 统一 label、required、prop、错误槽和可访问描述。Android 的 `growForError` 会影响选区句柄尺寸，错误文字不能被 Input、FormItem 和品牌壳各绘一次。iOS 行式输入归入同一字段注册，分区和自定义行只负责排版。
- `CheckboxGroup<T>` 和 `RadioGroup<T>` 保留按 option 订阅的 InheritedModel。组保存业务值，单项只显示 bool。`TagGroup<T>` 继续复用复选组，不增加独立的选择集合。`ButtonGroup` 的 single / multiple 复用同一套组能力。外观更新不重置 selected、校验结果或键盘遍历策略。
- 旧 Android 选项的业务 `value`、iOS 的 `groupValue`、Windows 的独立布尔值不能批量同名替换。普通 `Checkbox/Radio` 只接受布尔值。把业务键交给组，在有组上下文的位置读 scope 并传入 `grouped`、`value` 和请求回调。现有列表和组构建逻辑直接消化这种映射，移除 `isToggle`、同一泛型在 T 与 bool 间来回强转、隐式拿 label 当 ID 的路径。

下面是用现有 Base 语义改写一个业务选项的示意。`context` 必须在组下方，`id` 来自业务数据。半选、禁用和数量限制按原组逻辑计算。

```dart
final group = CheckboxGroup.of(context, option: id);
return Checkbox(
  grouped: true,
  value: group.hasElement(id),
  disabled: disabled || group.isLimited(id, indeterminate: mixed),
  indeterminate: mixed,
  label: title,
  onChanged: (_) => group.toggleElement(id, indeterminate: mixed),
);
```

`toggleElement` 在交互发生时读取最新集合。不能用前一帧闭包捕获的 `checked` 重新生成整个列表。Radio 用 `RadioGroup.of(context, option: id)`，按 `required` 决定再次选中是否清空。同一项从独立切换到受控时，即便新旧声明里的 value 一样，也须接收当前受控值。

### 5.3 Checkbox、Radio、Switch、ButtonGroup 与 Slider

| 控件 | 在哪里拆 | 端实现接管什么 | 必测冲突 |
|---|---|---|---|
| Checkbox / Radio | 原 `_CheckboxState / _RadioState` 直接成为可派生 State，继续走 `ToggleState.buildToggle`。保留焦点遍历和分组请求 | Android 把 HookWidget 中的 marker 身份迁到对应 State，按实际标记定位波纹。iOS 合并重复的布尔状态，Windows 复用紧凑、Fluent 和高对比度绘制 | 半选与已选同时存在，min/max，单选可取消，组内方向键，禁用跳过，整行只有一个可操作语义。`preventDefault` 取消切换，`stopPropagation` 不取消自身默认动作 |
| Switch | 将现有 `_SwitchState` 作为唯一异步、拖动和表单宿主。保留 `_bindingRevision / _valueRevision`、等待计数、来源身份和取消逻辑 | Android 的 LayerLink 和外观预览、Win 的 `_drag` 与轨道缓存、iOS 的 thumb 和材质。平台只消费预览，不再写一份最终值 | 横向确认前不抢父纵向滚动。标签点按、单焦点、RTL、换指、异步抛错、等待中重绑、同值 reset、禁用或卸载后旧 Future 完成 |
| ButtonGroup | [外层](../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/button_group.dart) 已建立 selection 作用域，`_GroupBody` 持有导航。保留一套组逻辑。平台差异落在真正的组体和已有行插槽 | Android 共享边和行波纹，iOS 分段按指滑选，Windows 导航组复用自定义行。将 `ButtonGroupItem` 作为模型，不制造 N 颗平台 Button | none、single、multiple、全禁用、焦点保持、Home/End、A→B→取消、首末边框、等宽和 RTL。显式行 builder 不再叠默认反馈 |
| Slider | [SliderState](../../../packages/core_widgets/lib/src/base_widgets/forms/slider/slider.dart) 已经使用 `widget.builder ?? theme.builder`。保留一个 State 和 `SliderThemeData.builder`，删除 Android typedef 和两端单值/区间转发 Widget | Android 原有 builder 保持。iOS/Win 将原外壳生成的轨道、thumb 和标注迁到同一预设入口。控件特定轨道复用实例 builder，颜色、高度用已有字段 | 单值 `Slider<double>`、区间 `Slider<List<double>>.range`，min=max、越界归一、步长、小数、端点交叉、RTL、垂直、键盘和读屏。`commitOnEnd` 取消不写入 |

Slider 尤其要避免两个隐藏回归。现有 iOS 外层把区间 `disableSwap` 和标签展示策略设成自己的默认值，Windows 也有专属布局。移除外壳时将**行为**按公共声明明确传入，不能让绘制 builder 改业务值。其次 `min/max`、刻度和活跃端点从当前 State 读取，不能在根主题缓存捕获某一颗 Slider 的闭包。`_motion`、焦点节点和预览仍只由原 State 管理。

### 5.4 输入框与编辑器

[Input](../../../packages/core_widgets/lib/src/base_widgets/forms/input/input.dart) 已经沿 `_InputBase → Editable` 工作，`_InputBaseState → EditableState` 同时承担文档、文本服务和模型桥接。这条链不能改成 `InputState.build → Input → Editable`。

| 现有入口 | 替换动作 |
|---|---|
| `AndroidInput`、`CupertinoTextField`、`WinInput` | `Input` 和现有多行构造共用 `InputState`。把已有前后缀、清除动作等多端共有字段合到一处。把 `widget as AndroidInput / CupertinoTextField / WinInput` 以及对应旧 widget 强转全部移除 |
| 现有 `InputState.buildWithTheme` 和 `buildContent` | 沿用直接传最终外观的路径。留给端实现处理错误边线、填充、前后缀、清除、装饰与内容布局。`editable` 子树只插一次。已经算出完整主题就不回到默认主题合并 |
| `AndroidInputNumber`、`WinNumberBox` | 复用 InputNumberState 的 num? 模型、格式化和键盘步进。上下按钮、单位、错误提示与读屏标签在现有数字控件中消化。输入法草稿和业务数值分开，不能输入 `1.` 就强制写回 `1` |
| `CupertinoSearchTextField`、`WinPasswordBox` | 纯图标、placeholder、清除组合改用 Input。真正的按住显密、搜索命令等专属交互保留，直接依赖公共 Input/State。删掉对旧父类字段和生命周期参数的强转。失焦、取消、禁用、松手必须重新遮蔽 |
| `WinTextEditor → WinRichEditBox`、`WinCommandLine`、`WinSearchBox`、IP 分段、快捷键框 | 保留独立文档、格式化、历史、命令和分段逻辑。已有专用 State 的子类显式创建自身 State，不得继承成品 Input 的分派后再次套输入框。只需要文本内核的地方用已有 Editable。仍需表单、数值与输入绑定时沿原 InputState 路径，不复制绑定 |
| Select 搜索、Table 编辑器、Picker 触发器、菜单内输入 | 搜索 query 与选中值各一份。控件已有外框时只渲染一次边框和清除区。非编辑触发器不创建输入连接。表格提交后方向键和焦点归属要恢复 |

**必须成对测试的两种更新。** 同一数据源更新主题、校验、相同文本或装饰时，保留原 document、FocusNode、IME composing、选择、撤销和滚动位置。更换 notifier、表单字段或 reset 身份时，即使新旧文字完全相同，也要按原绑定规则替换文档，使旧选区、候选、异步粘贴和撤销历史失效。两种情况下都不可重新注册第二个表单字段。

<a id="pickers"></a>

## 6. Select、Picker 与日期时间

### 6.1 Select 的关键迁移在 Widget 方法

[Select 声明](../../../packages/core_widgets/lib/src/base_widgets/forms/select/select.dart) 已经有 `SelectState<T>`，但 [AndroidSelect](../../../packages/android_ui/lib/src/components/form/select/index.dart) 和 [WinComboBox](../../../packages/win_ui/lib/src/components/form/combo_box/index.dart) 现在覆写了 Widget 上的展示方法。只删除子类并替换 `createState`，代码可能仍能编译，面板却会退回默认外观。

| 现在的覆写 | 目标调用点 |
|---|---|
| `buildTrigger` | 先尊重实例 `triggerBuilder`。缺省走端 State，再复用原 `buildTriggerBox` 绑定焦点、键盘、禁用和语义 |
| `buildPanel / buildOptionStyle / selectedMark` | 迁移到接收当前 State 的展示路径。菜单和 Select 共享表面与行装饰，选择和搜索仍由 SelectState 执行 |
| `resolveOptionExtent / selectedItemInsets` | 计算行高、虚拟视口定位、已选行对齐共同读取一份解析结果。字体缩放、DPR、约束和 RTL 变化要失效 |
| 覆写 `handleKey` 及原构造默认 | 保留 Windows F4、Alt+↓、Esc、原位展开和触发器图样。Android 的弹层过渡、紧凑输入、错误与多选摘要归自己。显式 placement、transition 和菜单尺寸优先 |
| `selectedLeadingWidth`、旧端 error、局部 themeData | 优先复用 `SelectOption.leading`、既有触发器插槽、输入局部主题和表单错误。前导宽度仅作用于收起的单选，不能让搜索和多选摘要多占一列 |

`Select<T>`、`Select<T>.multi` 保持业务值与可见文本独立。搜索输入不能提交选项，候选过滤不能删除已选业务值。过滤为空、删除活动项、重复值、禁用选项、中文组字、同帧键盘与指针、开关通知、滚入可见区、min/max、当前焦点和关闭后焦点归还均纳入测试。iOS 选项弹表和滚轮没有等价的可搜索多选语义时，通用 Select 使用 Base 行为，不把选择结果偷偷改成 Picker 草稿。

### 6.2 区分滚轮、字段和弹层

1. **滚轮**　`Picker<T extends Object>` 的模型是 `List<T>`，沿用 `PickerResolution`、列关系、禁用行跳过和滚动对齐。AndroidPicker 的标题、选项样式和 CupertinoMultiPicker 的列绘制从 Widget 迁移到现有 State 或既有列构建逻辑。删除 `widget as CupertinoMultiPicker<T>`。iOS 单值内联 `CupertinoPicker<T>` 的模型是 `T`，不能把它机械改成 `Picker<T>` 后假设回调类型相同。
2. **字段**　[PickerFieldState](../../../packages/core_widgets/lib/src/base_widgets/forms/picker/picker_field.dart) 只保留一次 open、一次草稿和一次销毁。`resolve / format / pickerConfiguration` 等业务纯计算留在声明，`buildPanel / buildTrigger / showPicker` 的平台差异迁入 State。现有 `buildTrigger` 绑定焦点的工具与要迁入的同名方法合并，避免自己调用自己。把 `await widget.showPicker(...)` 的实际调用点改到 State。
3. **面板**　Android 复用现有日历、时钟和受限高度。iOS 复用 Sheet、滚轮与确认栏。Win 复用 Calendar、键盘和既有弹层。DatePicker 的选择值是 DateTime，TimePicker 用 Duration。`today / firstWeekday`、步长、日期范围、格式、标签等原默认值随迁移明确归属。端内纯计算可继续调用 `DatePicker.day` 等静态方法，不属于组件递归。
4. **名字相近但行为不同**　`CupertinoDatePickerField / CupertinoTimePickerField` 对应公共确认字段，`CupertinoDatePicker / CupertinoTimePicker / CupertinoTimerPicker` 是直接编辑的内联轮，保留其独立模型。`CupertinoColorWell` 的颜色会话也可继续使用 PickerField。`Calendar` 在 Base 是带抽象 header/cell 的基础日历，不能把 Windows 范围日历和 iOS 内联月历硬做成同一字段。

| 会话步骤 | 允许修改的对象 | 拒绝条件 |
|---|---|---|
| 打开 | 解析当前值，创建一个 PickerSession，非程序化激活按原逻辑交接焦点 | 已打开、无候选、禁用、只读 |
| 滚动或修改 | 只改 session 草稿，联动列按最新合法范围修正 | 旧列、已取消会话、同帧旧通知 |
| 确认 | 再核对 mounted、enabled、active、绑定及范围，合法才写最终值一次 | 外部改值、业务约束改变、字段换绑、卸载或结果过期 |
| 取消与退出 | 释放会话、恢复应有焦点，清理打开标记 | 不回写模型，不抢走新页面或新输入框的焦点 |

测试覆盖闰日、月末、跨年、空范围、步长造成的空候选、同帧变两列、重复确认、返回键、弹层关闭动画中换绑、窄高与键盘遮挡。

<a id="views"></a>

## 7. 数据视图、布局与导航

### 7.1 Table 与 Tree 是最容易引入结构性性能回退的地方

[Table](../../../packages/core_widgets/lib/src/base_widgets/data/table/view.dart) 和 [Tree](../../../packages/core_widgets/lib/src/base_widgets/data/tree/tree.dart) 当前都有自己的私有 State、控制器、缓存、焦点和虚拟布局。只在整张表、整棵树的挂载边界选一次实现。**一行仍是一行，不因换设计系统多出平台分发对象。**

| 对象 | 谁继续拥有 | 应迁入平台实现的内容 |
|---|---|---|
| TableController、列定义、排序、选择、固定列、汇总、列宽持久化 | 原 controller 与表状态。外部 controller 只解绑，不代为释放 | Android 头部/行样式、图标和波纹，Windows 的 Details 默认尺寸、表头和 ScrollFrame |
| `_TableViewState` 及文件内 extension | 沿现有 State 修改可见性。保留 grid、单元格与表头缓存、视口观察和绑定 | 既有读取 `widget.style` 的地方统一取本次解析结果。端默认、局部覆盖、实例样式只算到视图级，不能让每个 cell 重做整份解析 |
| `_LazyElement`、`_RenderTableRows`、`_RenderTableLine`、OrdinalGutter | 现有可见区、行列排版与绘制路径 | 无。不能把惰性表格改成全量 Column 或每个单元格一个平台控件 |
| TreeController、投影、TreeWidths、TreeRow、选择依赖 | 原 Tree State 与 RenderTreeRow | 展开图标、行缩进、选中外观、截断提示、Windows 外框。不能在换色时重建整棵树的投影 |
| Windows `WinScrollFrame` 与 `FrameScope` | 端内原有外框。先让 frame 包住视口使用的 context，再解析滚动条策略 | 只关闭该框直接托管的滚动条。嵌套编辑器、子表格和普通滚动条继续独立工作 |

**容易隐藏的错误。** 现有 `Table.style`、`Tree.style` 公开 getter 在未赋值时已经返回默认对象。把它当成用户覆盖传给端实现会把品牌样式盖回基础值。保留“调用者是否提供”的原始信息，解析后统一供事件、布局、绘制和测量使用。`WinDetailsView` 的 `styleBuilder` 先拿到已按文字缩放与像素比计算的默认值。若用户覆盖行高，滚动步距、表头、命中和渲染必须读同一个最终值。

**验收。** 固定列与横滚、排序后行身份、跨列标题、空数据、选择与展开、编辑中换行、同一 controller 重挂、换 controller 后旧通知、宽度缓存、键盘多选、树深层折叠、超长标签、旧 tooltip 关闭、鼠标静止滚轮触发 hover。分别记录可见行构建数、滚入新行数、布局与绘制次数。不能为获得好看的结果关闭真实装饰、强制统一行高或放弃已有虚拟化。

### 7.2 AppBar、Scaffold、BottomTabBar、Tabs

- **AppBar**　Base 目前以 child 为内容，提供 `buildToolbar`、安全区、系统图标和滚动观察。Android 以 leading/title/actions 为主，iOS 导航栏也调用 Base。保留 `AppBar.buildToolbar` 作为现有工具栏参数入口，用它产出 child，调用者也可直接交付自定义 child。显式 leading 优先。自动返回只读当前路由，退出动作只发生一次。`ignoreStatusBar`、状态栏颜色、滚离顶部的阴影和安全区只由一个宿主管理。
- **挂载前尺寸**　AndroidAppBar 目前实现 PreferredSizeWidget，默认返回 56。公共 `Scaffold` 按实际高度布局，可继续使用真实测量。其他调用若在挂载前要求首选尺寸，将显式高度或现有 `PreferredSize` 放在该调用边界，不能从未挂载的 State 读取 context。iOS 栏位不能照搬 Android 高度，状态栏 inset 不可算两遍。
- **Scaffold**　原有 `ScaffoldState` 持有尺寸、滚动观察、底栏避让、键盘与焦点区域。删除只代理这些职责的页面壳，iOS 页面背景和导航栏透出用原有 style、extend 与安全区选项表达。浮层读取实际 footer，不允许因为删了壳丢失 Toast/Banner 避让。无需为此重写页面布局。
- **BottomTabBar**　保留 `BottomTabBarItem`、选中与启用、底部安全区。端外观和命中只绑定一次。iOS TabScaffold 的独立导航栈、TabController、TabView 继续在导航宿主管理，底栏不持有路由历史。
- **Tabs<T>**　复用 `TabsState<T>` 的动画、访问记录、PageDriver、锚点与保活。原 `buildIndicator / buildViewport` 等 Widget 覆写移入 State 的实际调用点。实例 `tabBuilder / stripBuilder / tabStyleBuilder` 仍能优先定制。Windows 的 `WinDocumentTabs` 查找公共 TabsState，调整查询和泛型约束，去掉对旧外壳的依赖。iOS 的玻璃选区、Android 的滚动指示器、Windows 的页签内容边框都不得复制控制器。
- **页签变化**　按值重排、删除当前项、全禁用、手势翻页后外部赋值、动画尚未结束即卸载、重复切换保活页面、外部 controller 被替换。验证子页面输入、滚动位置、嵌套路由和返回顺序。主题变化不能销毁整组页面。

### 7.3 当前没有做成通用组件的结构

`PageView / PageDriver`、`Scroll / VirtualList / VirtualGrid / VirtualMasonry`、`Progress` 的绘制与时序、`Editable`、`Popup`、`Menu`、`Image`、`Text`、`Icon`、`Stack`、`TouchAction`、`FloatingToolbar` 按已有 Core 归属工作。允许品牌提供实际使用的绘制参数或消费既有协议。禁止为了统一类图把整套渲染与视口组件迁到 Base。尤其不改 Div 的命中、StyleEngin、EventEngin、文本直通、选区算法和滚动物理。

<a id="overlays"></a>

## 8. 菜单、浮层和挂载之前就要决定的行为

### 8.1 Menu 共用一套树和命令

[Core Menu](../../../packages/core_widgets/lib/src/cores/menu/menu.dart) 已经负责根面板、级联、触摸返回式子菜单、键盘、快捷键、指针滑选与子层。`Menu.popup` 必须在面板内部拿到正确的 `Popup.of(context)`。这两项继续由 Core 承担。

| 使用路径 | 删除什么 | 留在哪里 |
|---|---|---|
| AndroidMenu、WinMenu 直接嵌入，iOS 菜单面板 | 各端重复包装的公开 Menu 壳 | 继续使用 Core Menu。现有端内构建逻辑解析面板尺寸、密度、标题、图标、助记键、波纹，填给已有 `MenuStyle / itemBuilder / itemStyleBuilder / itemTitleBuilder / accessKey`。公共入口和子菜单必须走同一份结果 |
| AndroidMenuItem、CupertinoMenuItem、CupertinoContextMenuAction | 同义数据包装和转发构造 | `MenuItem` 的 title、leading、trailing、children、shortcut、selected、group、divider。破坏性命令色经现有语义色/Style 明确给出，不能丢到普通前景色。模型不建 State |
| `ContextMenu` | 三端重复触发器和面板外层 | Base 建立唯一 `Popup.pointer`，端差异迁入实际菜单构建点。Win 的键盘打开、焦点归还和快捷键随端 State 迁移。空列表不弹，普通轻点仍交给原内容 |
| `PopupMenu / Dropdown` | 同一层重复 Popup、重复的转场选择与焦点代理 | 保持原 root key、anchor、placement、overlapTarget、viewportPadding、disabled、onOpenChanged。自定义 builder 优先。Dropdown 仅因默认过渡不同无需一颗新 State |
| `MenuBar` | Widget 子类上的行样式和 `buildMenu` 以及 `widget as WinMenuBar` | 原 `MenuBarState` 保留活动项、路由、键盘与焦点。标题、面板参数、compact、全局快捷键、accessKey 在实际调用点处理。每次打开只注册一次并在关闭时归还 |
| `Select / MoreButton / MenuButton / 选区右键` | 对同一行重复套菜单和按钮 | Select 保持候选模型，其余复用命令模型与同一份面板外观。选区保留文本命令权限、系统能力与位置计算，不把整套选区放进 Base |

**Core 里怎样接入端默认值。** 优先将纯面板外观落到现有 `Tokens.menu`，显式传入的行构建器优先。在需要端内回调的直接嵌入场景，把原有端包内菜单构造逻辑迁为 Core 已有 `Components` 对菜单呈现的**一个**默认入口，签名只含 Core 的 Menu 类型与现有行配置，不接收 Base 的 ContextMenu 或品牌类型。它只产出显示参数，不再创建 Menu。根菜单一次解析，现有 `Menu._submenu` 继续继承同一份已解析构建器，子菜单样式只叠本项覆盖。若调用方已经显式交付完整面板，则跳过默认处理。删除散落的 `AndroidMenu.popup`、`WinMenu` 与各壳内等价逻辑，禁止同时使用平台 State、全局菜单工厂和行级工厂三套机制。

**行为验收。** 键盘右键键或 Shift+F10、Alt 助记、Esc 一层层关闭、焦点返回、HoverIntent 穿越、触屏长按滑选、拖动滚动、边缘自动滚动、禁用和分隔行、空菜单、动态子项、鼠标越界取消。子菜单向屏幕内翻转，移动返回首行和常规行装饰一致。触摸和桌面交互由真实输入策略决定，不能用 `components is WinComponents` 代替设备判断。

### 8.2 路由、静态方法与反馈

`Dialog.show<T>` 在面板挂载前已经选择 Navigator、遮罩、约束、持续时间和返回类型。`Drawer.show<T>` 要先知道方向、遮罩和拖动模式。只覆盖 `DialogState.build` 无法回头修正已经 push 的路由。采用下面的单一路径。

1. **Dialog**　[现有 Dialog.show](../../../packages/core_widgets/lib/src/base_widgets/overlays/dialog/dialog.dart) 继续持有唯一 push、主题捕获、焦点闭环、系统返回、键盘避让与结果。平台差异中可由 style 表达的继续走 `Tokens.dialog`。必须在 push 前解析的默认宽度、inset、转场、屏障由原端 `show` 代码移到 `PlatformComponents` 的对应默认参数计算处，原 `show` 入口与重复默认一起删。该计算不 push、不 new 第二条 route。显式业务配置优先。自定义 builder 只执行一次。
2. **端专属面板**　Android 标题、正文、底栏、确认按钮折行迁入公共 Dialog 对应的内容构建，异步确认沿用 `DialogActionsState` 防重入。Windows 可拖动的窗口对话框保留标题栏、DPI 改变和窗口关闭规则，底层继续只调用一次 `Dialog.show`，此时明确提供窗口自己的参数。iOS 的系统式 Alert、ActionSheet、SheetRoute 保留各自交互与返回模型。禁止通用 Dialog 在选中 Windows 时再调用 `WinDialog.show → Dialog.show`。
3. **Drawer**　移除 `AndroidDrawer` 的静态转发。现有 `styleFor` 的 M2/M3 方向与可用尺寸计算直接成为 Drawer 的端默认参数来源。路由、弹簧、四向拖动、嵌套滚动交接、dismissible、ignoreModalPointer 与 pop 结果各一份。宽度上限、可用空间、横竖方向和 RTL 分开验证。
4. **Notice**　`Notice.show / NoticeController / closeAll` 继续管理分组、计时和 Overlay。消息、Toast、Banner 用原 builder 和样式，去掉纯转发入口。可交互 Banner 的操作和布局仅在其现有专属实现中保留。验证替换、提前关闭、分组关闭、底栏避让、异步回调、离开页面后清理。
5. **Tooltip、Popover、Flyout**　Tooltip 统一延迟、触发、焦点与滚动隐藏。箭头、摆放、视觉效果按已有 TooltipThemeData 和 PopupBubble 处理。可编辑 Flyout 与 Popover 仍是有焦点内容的独立弹层，不等同于只读提示。控制器或锚点卸载时取消延迟任务。
6. **进度**　Core 的 `Progress` 与 `Progress.circle` 已有值域、缓冲、绘制、动画和内容入口。Android 与 iOS 普通进度壳合并到同一调用形式，`total → max`、tint → color、尺寸 → style、百分比与标签语义同步迁移。大小、方向、减少动画和明暗取当前环境。Windows 的轨道定制可用原绘制参数表达，特殊不定环形轨迹使用现有绘制器与时钟，不能因名称相似而改成普通旋转环。

### 8.3 不得遗漏的 Core 联动

- **选区与编辑**　Android 的 `AndroidSelectionMenus`、`AndroidSelectionStyle` 继续处理系统分享、链接、文本命令、表单错误槽对手柄的影响。iOS 的 SelectionStyle、放大镜、文本工具栏和 Windows 的右键命令都由原宿主提供。选区样式作用于绘制，命令权限仍按当前只读、密码、选中范围判断。测试文档和编辑器两种选区，长按、双击、跨行、反向、自动滚动、拖动结束、菜单隐藏和外部点击。
- **事件**　保留 Div 现有传播、默认动作和取消协议。子控件停止点击冒泡不应吞父滚动。取消阶段不增加 stopPropagation。键盘、鼠标、读屏、触控各有一条激活路径，不在 State 中模拟另一轮指针事件。
- **滚动**　输入、多行编辑、Table、Tree、菜单、侧栏和 Drawer 必须分别验证。`scrollbarBuilder(context)` 仍要使用实际轴向与 FrameScope，保留嵌套滚动、可变高度、拖动边界交接、惯性、中途取消、平滑滚轮和刷新。全局选择只换预设来源。
- **渲染与动效**　不要给 Div 或 RenderDiv 塞品牌 if 分支。`ValueListenable` 普通文本更新继续直达原渲染路径。iOS 玻璃程序可以共享，实例 shader、ticker 与订阅按实例释放。异步着色器准备、失效与不可用时验证现有降级路径。Windows 像素吸附仅用于原有边线与装饰，不全局吸附内容或扩大命中范围。

<a id="exports"></a>

## 9. 三个端包按现有公开名称逐项核销

从当前端包公开入口核对本包声明，排除跨包重复转导。Android 为 48 个组件目录导出和 9 个应用、选区与绘制声明，iOS 为 106 个子文件导出和 2 个实现与版本声明，Windows 为 149 个名称。合计 **314 个端包名称**，包含模型、枚举、状态、工具和控制器，不能当作 Widget 数或工厂数。下面各表省略共同的类型前缀。

**“并入”表示删除旧公开符号和旧转发路径。** “端内”表示算法还需要，但通过当前端实现内部使用，不另开同义业务入口。“保留”必须有独立行为或数据契约，内部引用同步改写，不允许把旧壳换个名字留下。

<a id="android"></a>

### 9.1 Android

来源为 [android_ui.dart](../../../packages/android_ui/lib/android_ui.dart)。下表省略 `Android`。M2 和 M3 继续共用一组组件，版本差异放在现有 m2、m3 文件及根预设。

| 现有名称 | 去向和必须随之迁移的调用 |
|---|---|
| Components、Version、SelectionStyle、SelectionMenus | 保留为实现、版本和系统选区能力。取消局部实现查找，端内统一按已安装版本计算 |
| Color、Colors、RippleExt、RippleController、Shadow | 保留实际配色、绘制、波纹跟随与控制器逻辑，移除已经没有调用者的转发 |
| Button、ButtonGroup、Card、Divider、GroupBox | 并入同名公共入口。迁移 const 样式、分组边、加载覆盖、卡片语义和边线。`extension on AndroidButton` 等接收类型一起改，内部字段经 widget 或 State 取 |
| IconButton、MoreButton | 保留独立的图标热区与更多菜单行为。改用已有焦点/语义工具、PopupMenu 和一次波纹。不得嵌套默认 Button 后再盖一层 |
| ListGroup、ListTile、Tag、TagGroup | 并入公共声明，Tag 的 `_TagBody` 不再读取旧类，组的数量和关闭行为仍由原组处理 |
| Table、Tree、Progress | 并入现有表、树、进度调用。原 AndroidProgress 省略颜色时的主题值和语义显式落地，Core Progress 当前要求 color，不能只去前缀 |
| Menu、MenuItem、MenuBar、PopupMenu、ContextMenu、Dropdown、Tooltip | 并入第 8 节。`MenuItem.styleFor/decorate` 迁入端内面板和行逻辑，group/divider 从命令装饰中剔除 |
| MenuStyle、MenuTransitions | 删除指向通用样式的同义 typedef。保留实际过渡实现供端内调用，已有显式 PopupTransition 优先 |
| Dialog、DialogConfirm、Drawer、Message、Toast | 并入 Dialog、DialogActions、Drawer、Notice 的现有入口，确认与通知分别保留忙态、节流、分组和返回语义。删除静态转发壳 |
| Checkbox、Radio、Switch | 并入公共 State，移除 HookWidget 壳。保留 marker、轨道跟随和取消，不再保存第二份值 |
| CheckboxGroup、RadioGroup、Form、FormState、Slider | 和 TagGroup 一起删除 6 个同义 typedef。直接导出原模型和控件 |
| FormItem、Input、InputNumber、Select | 并入 Base。保留紧凑模式、边框对比度、错误留白、清除与前后缀、多选摘要、IME 和焦点 |
| DatePicker、TimePicker、Picker | 并入字段与列控件。M2/M3 日期、时钟、定位和约束计算留在端包 |
| AppBar、BottomTabBar、Tabs | 并入公共导航组件。处理首选高度、自动返回、本地化、底部安全区和指示器 |
| PlatformIcons、FloatingToolbar | 前者保留为图标协议实现。后者的视觉与系统行为归入 Core 工具栏的现有构建入口和选区定制，移除纯转发声明 |

`material_ui` 的 Icons 与本地化代理保持正确的类型来源。`withRipple` 继续作用于实际 Div。不能看到一个 `HookBuilder` 就判定是无效壳，波纹内部确实持有波形、悬停、计时和释放逻辑。

<a id="ios"></a>

### 9.2 iOS

来源为 [app](../../../packages/ios_ui/lib/src/app/index.dart)、[components](../../../packages/ios_ui/lib/src/components/index.dart)、[menus](../../../packages/ios_ui/lib/src/menus/index.dart)、[presentation](../../../packages/ios_ui/lib/src/presentation/index.dart)。下表省略 `Cupertino`。

| 现有名称 | 去向和必须随之迁移的调用 |
|---|---|
| Components、Version | 保留唯一的应用实现和 iOS 版本选择。原 of 及依赖 Provider 的版本查找移除 |
| App、ScrollBehavior、Colors、DynamicColor、TextThemeData、Theme、ThemeData | 保留 router、导航、本地化、滚动行为和动态色。移除 App/Theme 的版本选择与组件安装，根 App 只有一颗，Theme 只传播局部外观 |
| Button、Badge、Divider、ListTile、ProgressView | 并入公共声明。按钮的 `.filled`、动态动作字体、手势光源，行的 additionalInfo、尾箭头，进度的总量、颜色和可读值逐项迁移 |
| Label、LabelStyle、ContentUnavailableView、ListSection、ListTileChevron | 保留有实际排版、空状态、分区和附件职责的实现。尾箭头作为原 trailing 可用内容，不能又在行内部重复生成 |
| ExpansionTile、ExpansionTileController、SwipeActions、SwipeAction、SwipeActionsController、SwipeSide | 保留独立展开与侧滑交互，内部行改公共 ListTile。侧滑排他、滑动取消、焦点与控制器解绑要测 |
| ActivityIndicator、Banner、Toast | 活动指示器保留原动效，Banner 的交互内容保留。Toast 和通知生命周期并入 Notice，移除重复定时与展示壳 |
| Checkbox、CheckboxGroup、Radio、RadioGroup、Choice、Switch | 并入布尔控件和实际的 Group。Choice 的业务值、主副标题、禁用转换为已有组选项和行内容，删除只服务旧 group 构造器的模型 |
| Form、FormState、FormRow、TextFormFieldRow、TextField、SearchTextField | 并入 Form、FormItem 和 Input 的已有职责。纯输入行和搜索装饰直接组合已有插槽，移除 `_FieldState` 对旧类型的依赖 |
| FormSection、SegmentedControl、Stepper | 保留分区和步进专属行为。SegmentedControl 的单选职责并入 ButtonGroup.single，滑选和玻璃条留在端内，普通多选不套滑选 |
| Slider、RangeSlider | 两者并入同一个 SliderState 与已有绘制入口。颜色选择器的自定义渐变轨道仍可覆盖默认轨道 |
| MultiPicker、DatePickerField、TimePickerField | 分别并入 Picker、DatePicker、TimePicker。去掉品牌 Widget 强转和 `_SheetField` 对旧声明的依赖 |
| Picker、PickerDefaultSelectionOverlay、DatePicker、DatePickerMode、TimePicker、TimePickerLabels、TimerPicker、TimerPickerMode | 保留内联单值、日期、时间和计时轮的真实差异。共享列渲染，不复制 PickerField 的草稿和确认逻辑 |
| Calendar、ColorPicker、ColorPickerMode、ColorPickerLabels、ColorWell、PickerField | 保留日历、颜色面板和颜色字段。自定义泛型 Sheet 字段以现有 PickerFieldState 处理 open、失效与提交，专用内容留在端内 |
| SelectionStyle、SelectionActionsBuilder、TextSelectionToolbar、Magnifier | 保留选区协议实现。工具栏中的菜单模型一起切换，密码和只读权限继续由选区宿主限制 |
| PageScaffold、NavigationBar、NavigationBarBackButton、TabBar、Tabs | 页面、顶栏、底栏、页签并入 Scaffold、AppBar、BottomTabBar、Tabs。返回按钮归端内导航行，保留返回文字与导航语义 |
| ScrollView、SliverScrollView、SliverNavigationBar、Scrollbar、SliverRefreshControl | 保留 Sliver 几何、导航栏伸缩、刷新与真实滚动行为。内部不再二次安装同一滚动条。纯参数透传在调用点消化 |
| PageControl、PageControlBackgroundStyle、PageView、TabController、TabScaffold、TabView | 保留分页手势、指示与独立导航栈。PageDriver 继续管理分页，纯 PageView 转发归公共分页调用，控制器生命周期不跟随皮肤重新创建 |
| NavigationSplitView、Sidebar、SidebarItem、Toolbar、ToolbarItem | 保留分屏和工具栏模型。检查折叠、键盘、宽度跨断点和工具按钮的交互边界 |
| ContextMenu、ContextMenuAction、MenuAnchor、MenuItem、Tooltip | 并入 ContextMenu、PopupMenu、MenuItem、Tooltip。菜单命令的 destructive 颜色、快捷键和禁用语义显式迁移 |
| MenuButton、Popover、PopupSurface | 保留确有锚点控制、面板焦点与几何职责的实现。内部 Button 与 PopupMenu 替换，同一弹窗只控制一次 |
| ActionSheet、ActionSheetAction、AlertDialog、DialogAction | 保留平台动作分组、破坏性动作、取消与焦点。内部操作行移除同义成品按钮 |
| FullscreenDialogTransition、Page、PageRoute、PageTransition、DialogRoute、ModalPopupRoute、Sheet、SheetDetent、SheetRoute | 原路由协议与停靠模型。验证交互返回、中途取消、拖拽与子滚动交接、嵌套导航、主题捕获与路由结果，不生成 State 工厂 |

`CupertinoComponents` 和 `CupertinoVersion` 是唯一的版本来源。保留 iOS 18 与 26。`GlassSurface` 同时服务 Button、输入、Thumb、GlassSelection、Toolbar、工具栏、PageControl 和 TabBar。修改一次读取方式后要覆盖所有调用者，特别检查异步初始化中途销毁、减弱动画、透明材质失效、动态色切换与着色器资源释放。

<a id="windows"></a>

### 9.3 Windows

来源为 [win_ui.dart](../../../packages/win_ui/lib/win_ui.dart)、[components](../../../packages/win_ui/lib/src/components/index.dart)、[menus](../../../packages/win_ui/lib/src/menus/index.dart)。下表省略 `Win`。根入口单独导出的 ListItem 很容易在仅看组件索引时漏掉。

| 现有名称 | 去向和必须随之迁移的调用 |
|---|---|
| Components、Fluent、Labels | 保留启动配置、局部密度、文案与日期格式。删除 of 强转、运行中重装实现和仅服务旧作用域比较的逻辑。缓存若依赖相等性，先验证缓存键 |
| Button、Checkbox、Radio、Switch、GroupBox、Tooltip、Badge、ListItem | 并入同名通用能力，ListItem 对应 ListTile。保留强调色、紧凑尺寸、可选性、像素线和禁用行为 |
| Input、NumberBox、ComboBox、DatePicker、TimePicker | 并入 Input、InputNumber、Select、DatePicker、TimePicker。移除旧类强转，迁移 .textarea、.multi 及单选前导图样 |
| Slider、RangeSlider、Tree、DetailsView、DetailsHeader、Tabs | 单值与区间用 Slider，DetailsView 归 Table，DetailsHeader 为表头定制内容。Tree 与 Tabs 复用原控制器。端内保留窗口边框、滚动框、标题与列布局 |
| Menu、MenuBar、ContextMenu、PopupMenu | 去掉同义壳，保留层级、助记键、Alt/F4/Shift+F10 及焦点归还。Window 和文本选区关联菜单一并切换 |
| ToggleButton、DropDownButton、SplitButton、ToggleSplitButton、RepeatButton、MenuButton | 保留复合命令、主次操作和按住重复。内部图标、主按钮和菜单锚点不能再各生成两套点击区域 |
| CommandButton、CommandLink、BarCommand、CommandBar、CommandLine、Hyperlink、HotKeyBox、Keycap、KeyTone | 保留命令模型、链接、快捷键捕获和历史。CommandLine 直接接公共编辑路径，命令文字、按键提示与激活保持一致 |
| PasswordBox、IpAddressBox、SearchBox、SearchBoxState、TextEditor、RichEditBox、RichEditBoxState、TextFormat、TextRun、TextEffect、TextSearch | 保留显密、分段、搜索、富文本和各自状态。重接 Input 父类和专用 State，禁止多一份文档、选区与撤销管理 |
| Calendar、RangeCalendar、DateRange、ColorPalette、ColorPicker、ColorSpectrum、SpectrumShape、RatingControl、RadioButtons、SelectorBar | 保留真实的范围、颜色、评级和组合选择模型。组选项改用公共布尔组件，保持键盘巡航与指针预览 |
| ListBox、ListMode、GridView、ListSource、SimpleComboBox、DragListBox、SelectionItem | 保留数据源、虚拟列表、拖放、常显候选和选择行为。SimpleComboBox 允许输入列表外文字、候选常显，不能改成弹出 Select |
| PersonPicture、TextBlock、StockIcon、StockSymbol、Symbol、Icon、HistoryChart、ProgressBar、ProgressRing | 保留头像、系统图形、文本和图表。普通进度条归 Core Progress 的现有参数，Windows 专属环形轨迹留端内。头像角标改公共 Badge |
| Breadcrumb、BreadcrumbItem、NavigationView、NavigationViewState、NavigationItem、NavigationTile、QuickAction、Rebar、RebarBand、StatusBar、StatusPart | 保留导航、工具带和状态栏。内部组、菜单、按钮、行迁移，保证键盘导航、溢出和自定义布局 |
| DocumentTabs、ScrollStrip、FlipView、PagerControl、PipsPager、TileButton、TileGrid、TileItem、TileSize | 保留文档关闭、导航条与磁贴模型。使用公共 TabsState 和原驱动，移除对旧端壳的祖先查找 |
| Draggable、Expander、Magnifier、ScrollFrame、SplitView、Splitter、UniformGrid、ZoomView、ZoomViewState | 保留专属布局、放大与滚动边界。ScrollFrame 不接管嵌套第二层滚动区，Splitter 拖动不激活相邻按钮 |
| Flyout、FlyoutBuilder、FlyoutState、TeachingTip、InfoBar、Severity、FlyoutSurface | 保留气泡、教学、就地通知与任务栏弹面。复用 Popup、PopupBubble、焦点和实际面板，不能退化为 Tooltip |
| PaperSize、PageSettings、PagePreview、PrintDialog、Printer、PrintRequest、PageSetupDialog | 保留纸张、打印请求、缩放与预览。替换内部表单、菜单和确认动作，检查尺寸与结果 |
| WindowHost、WindowPeek、WindowManager、Workspace、Window、WindowMode、WindowLayout、TitleBarStyle、WindowThumbnail、WindowPreview | 保留窗口层级、激活、还原、拖动、DPI 与预览。只切换底层控件和预设数据来源 |
| Taskbar、TaskbarEdge、TaskButton | 保留任务栏、边缘与任务切换。验证缩略图菜单、焦点、最小化和窗口关闭，不为任务按钮创建通用 Button 工厂分支 |
| Dialog、FileDialog、FileDialogMode、FindReplaceDialog、FontDialog、MessageBox、MessageButtons、MessageResult、TaskDialog、TaskCommand、TaskResult、PropertySheet、PropertyRow、Wizard、WizardPage | 保留窗口对话框和具体业务流程。改用公共输入、选择、按钮和底层 Dialog 路由。验证 Esc、默认确认、显式关闭、返回值、键盘环、嵌套弹窗与失焦 |

`WinComponents.nativeLines` 和 `nativeEdges` 分开使用。验证 100%、125%、150%、200% 缩放下线宽、边线、文字位置、编辑前后焦点框、表头与列命中、弹出项与触发器的对齐。保留按真实环境重算的能力，不使用全局 pixelSnap 解决个别边框。

<a id="consumers"></a>

## 10. 调用方、导出、示例和文档必须同批切换

### 10.1 不再靠名称相似猜替换关系

| 旧写法或假设 | 仓库内替换方式 |
|---|---|
| `AndroidButton(onTap: save, child: '保存')` 等普通按钮 | `Button(onTap: save, child: '保存')`。前提是启动已选择对应端，save 接收 TapEventDetails |
| `CupertinoButton.filled`、`WinButton(primary: true)`、Android 变体 | 对照第 4 节逐处迁移实际样式和行为。不能只做正则换名。端内着色玻璃、禁用和实际点击范围单独验收 |
| `AndroidCheckbox<T>(value: id)`、`CupertinoRadio(groupValue: …)` | `CheckboxGroup<T> / RadioGroup<T>` 负责业务值，控制项投影为 bool。独立布尔控件直接传值，不访问组 |
| `WinComboBox<T>.multi` | `Select<T>.multi`，保留 values、modelValues、onValuesChanged、min/max。不能转成单选 value |
| `WinRangeSlider / CupertinoRangeSlider` | `Slider<List<double>>.range`，显式迁移旧 `disableSwap`、`commitOnEnd` 和格式化回调的参数个数 |
| `CupertinoDatePickerField` 与 `CupertinoDatePicker` | 前者迁成确认式 DatePicker，后者继续为内联滚轮。时间字段同理 |
| `WinDetailsView` 与 `WinListBox` | 前者迁 Table，后者保留虚拟数据源模型。controller、选中行身份与 header 定制不能丢 |
| `find.byType(WinButton)` 等 | 检查业务 Key、真实 Button 声明、State 与内部 Div 的行为。要确认实现时检查 State 类型或特有表现，不靠 runtimeType 字符串 |
| `Widget Function(Button)`、`is Div`、`as WinInput`、`GlobalKey<旧 State>` | 对应改为真实 Div 装饰、公共 State 或已有专属状态。同时检查推断类型、泛型边界、扩展接收者和祖先查询 |

在每个 package 的真实解析上下文中核对定义与引用。搜索结果要包括命名构造、点简写、`.new`、构造 tear-off、参数默认、类型参数、`show/hide`、part 文件、返回 Widget 的辅助函数、`super.build`、`createState`、WidgetTester 的 finder 和文档代码区。尤其不能全局删除 `Cupertino` 或 `Win` 前缀，Flutter SDK 同名类、外部依赖和仍然独立的控件都在同一代码库里。

- [Base 入口](../../../packages/core_widgets/lib/base_widgets.dart) 只导出 Base 自己的声明。端包使用已有的显式 show 列表转导同一个公共 Widget、模型和控制器，不再导出旧 Widget、typedef 或内部平台 State。`Components / App` 取自 Core，`PlatformComponents` 取自 Base，检查 iOS 当前少导出的安装类型。
- [Flutter 过滤入口](../../../packages/core_widgets/lib/flutter_widgets.dart) 继续处理 Form、RadioGroup、Table、PageView 等冲突。与 SDK 原生控件对比的示例用显式前缀。避免一处 import 同时暴露 SDK 和自定义同名语义、图标或事件类型。
- 删除不再引用的旧文件、`part`、旧名称所在的生成声明和现在无意义的导出限制。不要删除仍被其他控件使用的 hooks、shader、字体、第三方 material_ui 或本地化依赖。只在最后一个实际使用点消失后移除对应依赖。

### 10.2 启动和预览必须能真实运行

| 当前宿主 | 明确改法 |
|---|---|
| [根 example](../../../example/lib/main.dart) | 将 `Components.instance = const .new()` 改为选择一个 Base 或端实现。移除实验目录的第二个 Button、工厂、全局赋值、切换组和 `/button-spi` 重复路由。合并到正式 Button 用例，测试改为验证真实实现。原实验本地改动在本次文档工作中保持不动 |
| [Android 画廊](../../../packages/android_ui/example/lib/main.dart) | 启动读取 M2/M3 选择，装一次 AndroidComponents。删 `_version` 驱动 Provider 重装的逻辑。目录、overview、button_variants、more_button 和 `tool/large_data.dart` 读取同一来源。保留本地化代理和正常页面状态 |
| [Windows 桌面](../../../packages/win_ui/example/lib/src/desktop/app.dart) | 先从启动偏好选 Win7/Win10。切换版本的设置明确标记为下次启动生效，字号、明暗、对比度、光标等立即生效。`controls/editing.dart` 的双实现并排比较分两次启动，禁止在子树偷偷换实现。检查菜单、托盘、项目文件和目录索引 |
| [独立文档画廊](../../../docs/lib/gallery.dart) | 原来目录根固定安装 Android，子页面又装各自实现。改为启动先选品牌与版本，再构建匹配的目录和路由。目录自身只用中性布局和公共控件，避免 iOS 画廊调用 Android 专属 State |
| [网页预览](../../../docs/README.md) | `lib/examples/{cores,android_ui,ios_ui,win_ui}/start.dart` 不再重装 Provider。预览按独立 Flutter 运行实例选择实现。同一引擎里的两个 Widget 树没有隔离全局静态字段。每个启动入口先选配置再 build。不得根据 host OS 自动猜测 |
| 单测与 golden 宿主 | `AndroidTestHost`、Windows 的 `test/support/stage.dart`、iOS 预览宿主、Core 的 selection/support 等改成文件入口安装一次。更换版本必须分测试文件且使用独立运行实例。不得在 setUp 里反复重写单例 |

**文档站的实施验证必须前置。** [生成器](../../../docs/tool/previews.dart) 当前按 `@Preview` 收集函数，写入 `preview.g.dart` 的字段有 id、page、preview 和 build。分组可以区分 Material 2/3，却不能仅凭 `group: 'iOS'` 推断 18 或 26，Windows 同样如此。`el_docs` 的 Web 发现入口与独立 Flutter 画廊不是同一个启动函数。先确认已有预览宿主可否在首次构造前取得所选 ID 与版本、不同预览是否共享 isolate。

- 能独立启动时，复用现有预览 ID、分组和现有启动参数，明确传入版本。网页同时展示两个品牌只能通过独立运行实例完成。不要为预览给正式库加可写单例、监听器或刷新整棵树的 Key。
- 如果框架只允许同一实例批量构造多品牌预览，则拆成按品牌和版本启动的预览批次，取消同树直接比较。在证明启动顺序可控之前，不能宣称 Web 预览迁移完成。本轮未运行 Web 宿主验证。
- 调整示例代码、注解、Markdown 中的源码区段和引用 ID。`docs/` 下先执行 `dart run tool/previews.dart --write`，再执行 `dart run tool/previews.dart --check`。保留现有英文预览约定，生成文件不手改。同步根与各包使用说明，历史规划标明旧做法，不作为正式安装教程。

<a id="order"></a>

## 11. 实施顺序与每批的删除结果

实施以组件族横跨三个端包推进。单次切换包含声明、各端实现、调用方、测试与导出。可以在同一开发分支内按以下顺序修改，**不发布半迁移版本**。两个步骤有循环依赖时合并成一次切换，不能靠兼容类维持中间态。

| 顺序 | 先做的事 | 这一批删除什么 | 完成判据 |
|---|---|---|---|
| 0 记录基线 | 固定 commit、实际脏文件、SDK 和设备。跑原有行为与性能样本。按定义找调用点，先验证 docs、Gallery、测试进程的启动策略 | 不改业务实现，记录旧失败和预期破坏 | 每个旧入口有唯一去向。能区分历史失败与本次回归。能分别启动基础版和六种端版本 |
| 1 应用安装 | 先迁 `main`、App、预览与测试宿主，再切 Core 及端包的图标、选区、滚动、版本、局部环境读取。品牌继承关系同步更换 | Provider、Scope、局部版本注入、重复 setter、按实例重装的测试设计 | 一次初始化可验证，未用任何端包的 Core 仍可用。三端不依赖旧祖先。颜色、焦点和局部滚动框仍正确 |
| 2 热区及按钮 | 先处理第 4.2 节所有真实 Div 接收点，成品算法直接产出最终 Div，再切公共 Button、各端工厂、导出和真实用例 | ButtonFactory、ButtonElement、同义 Button 壳、重复预览实现、指向旧类型的测试辅助 | 查不到同组件递归。普通挂载一份 State/可点击语义。额外热区、波纹、玻璃、读屏与焦点通过 |
| 3 绑定与基本表单 | Form、FormItem、组选项、Radio、Checkbox、Switch、ButtonGroup、Slider。先稳定选择和提交，再改外观 | typedef、包装监听、重复选择集合、空转发 builder、无实际职责的 HookWidget | 同帧输入、异步确认、reset、字段换绑、范围拖动、键盘巡航通过 |
| 4 文本与菜单 | Input、InputNumber、内部编辑入口。接着统一 MenuItem、Menu、PopupMenu、ContextMenu、MenuBar 和 Tooltip | 旧父类强转、重复编辑框、菜单同义壳、同一命令多份快捷键注册 | IME、撤销、密码、键盘、触摸子菜单、右键、选择菜单可用。无双重焦点边界 |
| 5 弹层与选择 | Dialog、Drawer、Notice、Select、Picker、DatePicker、TimePicker。用同一条路由与提交路径 | 重复 push、旧 Widget 上的展示覆写、同义字段包装、过期会话监听 | 草稿过期、异步返回、方向与焦点、拖动交接、桌面键盘和窄屏通过 |
| 6 展示与导航 | Card、Divider、Badge、分组、ListTile、Tag、AppBar、BottomTabBar、Tabs、页面壳和现有进度表面 | 同义组件、重复安全区、重复行反馈和页签控制器 | 嵌套交互、加载、导航栈、保活、暗色切换和局部样式断言通过 |
| 7 数据与专属宿主 | Table、Tree、WinDetailsView、窗口、任务栏、编辑器、iOS 分屏和路由、命令与选区接入 | 每行额外平台包装、重复滚动条、品牌旧父类、旧示例目录映射 | 真实项目页面能操作。逐项通过虚拟化、DPI、右键、编辑、拖放和导航回归 |
| 8 收尾 | 复查四包导出、两个 Gallery、docs、根示例、benchmarks、全部测试及产物 | 无调用旧文件、无效资产声明和退役 API 教程 | 第 12、13 节完成，附旧新数据、明确的功能损失和未通过项 |

上一行的依赖需在下一行之前成立。例如 Table 的箭头接收类型要在第 2 步改，完整 Table 皮肤在第 7 步落地。期间该箭头直接使用已经存在的唯一 Div 路径。相同原则用于 Picker 确认按钮、窗口内部命令和选择组。不要在第 1 步一次性把所有未来可能用到的工厂写出来。

### 11.1 每个组件族的操作清单

1. 用实际 import 和声明解析先找应用、上层组合和测试，再查内部实现。记录旧公开构造、强转、旧默认值、平台独有行为、最终激活点与资源释放位置。
2. 挑选最小的真实对照。例子包括普通按钮和带额外热区的按钮、同值输入换绑、拖动中 reset 的 Switch、打开中改范围的日期选择器。记录旧结果并指出哪些结果在目标中要改变。
3. 先把端包内部同类型回调改成最终绘制/行为代码。把外层 State 的必要字段并入原持有者。删掉外层监听、转发与多余焦点。再切工厂、导出和调用。不能通过 `if (alreadyWrapped)` 或隐藏的 `raw` 参数打断递归。
4. 处理源码、测试和示例的破坏性编译错误。运行定向回归与分析。复核实际调用图，确认改签名后旧路径不可达且已从源码删除。修改跨底层机制时最后补全量。
5. 每批报告删除/新增的公开符号、生产手写 Dart 增删、Widget 和 State 层数变化、行为变化及实测结果，测试、文档、生成文件分开统计。新增代码必须能指向被替换的旧职责。禁止靠删测试、删功能说明或把同一段代码挪到 generated 文件伪造净删减。

<a id="checks"></a>

## 12. 验证矩阵

### 12.1 工厂和运行时断言

| 场景 | 要观察的结果 |
|---|---|
| 同一 const Button 在两个位置挂载 | 两个独立 State。各自 focus、按压、波纹、动画和销毁互不影响 |
| 同位置、同类型、同 key 更新 child、callback、disabled | 工厂不重跑，State 身份不变，当前 callback 仅触发一次。切换 disabled 立即失去激活能力 |
| 旧节点卸载后重新插入 | 没有 GlobalKey 搬迁时应创建新 State。原状态已释放，旧读屏入口、异步回调不能影响新节点 |
| 明暗、高对比度、RTL、文字缩放、DPR、局部变量与减弱动态效果 | 不重装组件。输入、选区、滚动位置、Navigator、各页面 State 保持。允许真实文字尺寸变化引起重新布局 |
| 裸 Core、显式 Base、Android M2/M3、iOS 18/26、Win7/10、自定义组件子类 | 各自独立启动。自定义只覆盖一个组件时其他组件直接使用默认行为。未选择 Base、重复初始化、提前读实例均有清晰的失败测试 |
| 与设备不同的设计系统 | Windows 上使用 Android 外观，保留真实鼠标、Tab、触控板与快捷键。触屏使用桌面预设时可以滚动、取消和关闭菜单 |
| 禁用、焦点转移、键盘自动重复、快速连点、拖动后取消、按钮内部嵌套另一项操作 | 统计激活次数、焦点停靠、语义节点和默认动作。不能只检查画面或存在一个 Widget |
| 配置变化时复用同一 Key、移动 GlobalKey、弹层在关闭动画中失去锚点 | 无类型错误、旧订阅、重复 Overlay、泄漏 ticker 或卸载后 setState。GlobalKey 移动不要求重跑工厂 |

### 12.2 直接复用现有测试，修正已经失效的测试前提

以下是基线文件，省略各包 `test/` 和部分 `_test.dart`。只列出关键入口，不表示已经运行。

| 包 | 先运行与改造的入口 |
|---|---|
| Core 边界 | `imports_test.dart` 保留全套依赖方向、事件和渲染边界检查。把 `isA<core.Div>()` 改为真实 Button State 与最终 Div 的结构断言。`src/cores/component/app_test.dart` 的旧 Factory/Element 探针改为覆盖工厂、计数挂载、检查行为。`provider_test` 中有价值的样式、图标、选区场景迁到 App 或对应作用域，删除局部更换实现的旧断言 |
| Base 基础和布局 | `src/base_widgets/basic/button_{activation,focus,keyboard,style}`、card、tag、divider、group_box、badge。`navigation/layout/{app_bar,bottom_tab_bar}`、scaffold、tabs、tab_motion |
| Base 表单 | `forms/{form,form_submit,form_visibility,button_group,checkbox,radio,switch}`、`input_{composition,ime_key,clipboard,commands}`、`select_lifecycle`、`select/select`、`slider/{appearance,slider_binding,slider}`、`picker/{picker_focus,date_picker,time_picker,picker}` |
| Base 数据与浮层 | `data/table/{table,cache,scroll_binding}`、table_identity、`data/tree/{tree,tree_widths,interaction,scrollbar}`、list_tile、immediate_tap。`overlays` 下 dialog、actions、menu_bar、popup_menu、drawer、notice、tooltip_clip、context_menu_transition |
| Android | `exports_test.dart` 现限制转导被包装的 Base 类型，改为校验同一声明、无旧别名和无内部泄漏。保留 `public_api`。覆盖 android_button、button_press、button_contrast、ripple、ripple_actions、ripple_controls、switch_tile、input_adaptive、shared_themes、menu_brand、select_keyboard、select_handle、select_multi、table、tag_accessibility、dialog_confirm、selection_handle、date/time_picker_viewport |
| iOS | `ios_structure` 保留版本文件成组与统一选型限制。`ios_app / ios_skin` 按版本分开。覆盖 button、ios_glass_tracking、lens、ios_input、ios_selection、ios_form、ios_choice、ios_range、ios_picker、ios_time、ios_tabs、ios_navigation、ios_sheet、ios_popup_route、ios_swipe |
| Windows | `example_imports_test.dart` 不能再只按 Win 前缀推断控件覆盖率。检查 `example/lib/src/controls/catalog.dart`。覆盖 `controls/{native_lines,classic_form,fluent,theme,combo_box,simple_combo,number_box,password_box,text_editor,rich_edit,document_tabs,desktop_data,scroll_frame}`、`menus/{menu,shortcuts,text_menu}` 和 windows 下实际窗口/工作区 |
| 示例和文档 | 根例子的真实路由与键盘、Android gallery 的 M2/M3 和表单、Windows 桌面实际应用与控件目录、`docs/test/{examples_test,widget_test,widget_boundary_test,ios_gallery_test,ios_preview_scale_test,scroll_performance_test}.dart`。验证页内预览与独立画廊两条入口 |

定向测试按仓库规定分小组，单组上限 10 秒。超时先定位哪条测试或哪次等待失控。按本次启动进程身份清理并复核。底层变更最后按包跑完整测试，不能从少数样例通过推断三端全部通过。

示例命令在工作区根 PowerShell 执行。以下只列第 2 步冒烟与最终命令形式。命令未在本次写方案时执行。

```powershell
Push-Location packages/core_widgets
try {
  flutter test --no-pub test/src/base_widgets/basic/button_activation_test.dart
  if ($LASTEXITCODE -ne 0) { throw '按钮激活测试失败' }
  flutter test --no-pub test/src/base_widgets/basic/button_keyboard_test.dart
  if ($LASTEXITCODE -ne 0) { throw '键盘测试失败' }
} finally {
  Pop-Location
}
```

最终从根目录执行 `dart analyze .`，并在 `packages/core_widgets`、`packages/android_ui`、`packages/ios_ui`、`packages/win_ui`、`packages/android_ui/example`、`packages/win_ui/example`、`example`、`docs` 分别执行 `flutter test --no-pub`。基准包独立按 [benchmarks 说明](../../../packages/benchmarks/README.md) 串行跑。文档站在 `docs/` 内按现有流程执行预览检查和 `npm --prefix docs run docs:build`。缺少依赖时先按工作区现有流程恢复依赖，不把环境失败报成组件回归。

### 12.3 性能与体积的对照方法

| 场景 | 固定变量 | 记录什么 |
|---|---|---|
| 裸 Base 与三端成品分别对照 | 同设备、SDK、模式、DPR、字体、数据、视觉状态、回调和是否装饰。首次挂载与预热后分开 | Widget / Element / State / RenderObject 数、分配、首挂耗时、销毁后残留 |
| 同位置重建 | 同一子树依次只换标题、只换 onTap、切禁用、同视觉父重建、局部变量改变 | 工厂次数、`build` 次数、Event 与 Semantics 分配、Style 合并次数、布局与重绘。只换普通文本的监听直通单列 |
| 大列表、表格、树 | 相同可见行、相同行高分布、移动距离、滚轮和触摸轨迹。分别测装饰开关 | UI/Raster 的中位数和 P95、最慢帧、每帧新增与移出行数、GC、列宽缓存和 hover 请求 |
| 点击、拖动、光源、波纹、菜单 | 同时活动的按钮数、指针数、动画阶段、减少动画偏好 | 首帧亮度、激活次数、每帧重建范围、图层、停止后 ticker 与内存。不要用没有波纹的版本对比有波纹的版本 |
| 发布包 | 同一最小业务页、只引 Base、各只引一个端、真实应用分开。固定构建目标和 release 参数 | AOT/资源体积、未选端的资源与字体、shader、残余依赖。确认公共聚合入口和工厂引用没有意外把三端同时带进来 |

可复用 `packages/benchmarks/test/src/cores/docs_performance_test.dart`、`div/mount_allocation_test.dart`、`scroll/virtual/swipe_test.dart`、`scroll/wheel/hover_test.dart`、`selection/docs/perf_guard_test.dart` 和 `selection/core/overlay_contract_test.dart`。先看测试究竟挂载了哪些 Widget。Div 的计时不能充当 Button 的成绩，必须使用同一业务页面核对旧 Base、旧成品和新路径。以多轮交替采样给出分布与原始读数，避免只给最快一次。Windows 和 Android 设备优先做 Profile，iOS 材质、原生手势与输入需在对应环境复核。没测的平台独立标注。

**可直接判失败的结构回归**　普通重建重新执行平台工厂，单次操作重复提交，同一控件多一次表单注册，滚动一行引起整表工厂重建，主题更新丢文档，卸载后监听仍在，未选的品牌成为 Base 的运行依赖。时间和内存没有基线前不虚构百分比目标。若出现重复可复现的退化，先分离 State 层、样式解析、事件分配和装饰成本，修正对应路径再比较。

<a id="removal"></a>

## 13. 最终删除验收

从仓库根运行。`git grep` 只看受版本控制的文件，另外检查新文件及生成源码。历史计划允许记载旧名。正则只负责发现线索，不能证明不存在点简写、别名或间接调用。

```powershell
git status --short
git grep -n -E 'ComponentProvider|_ComponentScope|ButtonFactory|ButtonElement|createButtonElement' -- '*.dart'
git grep -n -E 'AndroidButton\b|CupertinoButton\b|WinButton\b|WinComboBox\b|AndroidSelect\b|CupertinoTextField\b' -- '*.dart'
git grep -n -E '(oldWidget|widget) as (Android|Cupertino|Win)|\.withRipple\(|Function\(Button\b' -- '*.dart'
git grep -n -E 'Components\.instance[[:space:]]*=|create[A-Z][A-Za-z]+State[<(]' -- '*.dart'
git diff --stat 267bdf94 -- packages example docs
git diff --check
```

1. 第一组旧安装与旧按钮分派符号在生产代码、测试和示例中清零。第二组逐条区分 SDK 类型和本仓库退役声明。第三组逐条核对真实接收者，仍存的专属继承关系和真实 Div 波纹允许存在。最后一组写入只在应用和各独立测试启动处。另查同义 typedef、无意义 extension、无调用端文件和旧页面文档。
2. 每个可分派组件只剩一份公共 Widget、同一条公共行为路径、一份最终状态。普通控件不需要额外平台参数、外部组件表、第二个 Key 或 context 选型。保留的专属组件必须能说明其独立行为和复用的公共能力。
3. 按端包交付旧名去向、无法逐字迁移的行为清单、示例入口、真实测试输出和性能差异。未验证的交互不能标成通过。没有证据证明语义一致的变体，要明确写出缺口。不能用恢复一个老入口来宣告完成。
4. 先交付最小而完整的一条纵向路径作为检验。建议选择“带焦点的确认按钮 + 同页 Tag 关闭 + Table 展开 + 正在编辑的输入框”，在基础版与三端独立启动。它同时暴露分派、热区、语义、重复激活和焦点问题。通过后再依第 11 节顺序推进，禁止先批量生成所有 State 和工厂。
