# Button：应用选择一次设计语言，每个按钮创建自己的 State

**2026-12-31 · 示例已验证，正式库待确认。** 这是第一版讨论记录，不是已发布的 API。先核对[用户要求、未决项与改动上限](button/00-scope.md)，再读原始设计。不要直接合入 `recovery/button-before-rollback`。

## 后续核查：做决定之前先看实际组件

| 要核实的问题 | 依据 |
| --- | --- |
| 公开的组件有哪些？ | [六个入口的声明和构造清单](button/01-inventory.md)：四个包共 286 个本包公开 Widget 类，含抽象类。静态解析不代表逐行审完。 |
| 同名、近似组件行为是否一样？ | [56 组跨端对照](button/02-families.md)：别名、继承、组合、独立交互和静态入口分别检查，不根据类名机械分派。 |
| 不继承 Div 会影响谁？ | [调用位置和类型依赖](button/03-button-uses.md)：正式库 19 个直接构造点；另查 Tag、Table 的回调、波纹接收者和主题读取。 |
| 到时能改哪些内容？ | [参数与逐项验收](button/04-migration.md)：确认本批调用、文件、允许删除的接口和必须保留的行为，不能拿候选方案当授权。 |
| 全局初始化够不够？ | [真实控件的六组挂载试验和复现代码](button/05-probe.md)：仅用 App，Android 与 Windows 能挂载现有品牌按钮，iOS 两个版本仍要求局部 Provider。 |

## 1. 已确定的要求

- 一个正常应用在 `main()`、首次读取组件实现之前选定一种设计语言。应用选择 Android、iOS、Windows 或自定义实现，**不由运行设备、鼠标或触摸决定**。例如在 Windows 上预览 Android 仍然是 Android 按钮。
- 调用方写同一个 `Button`。它是 `StatefulWidget`，不继承 `Div`，不传 `BuildContext` 选择平台，不自己判断操作系统。挂载时向当前实现请求一个全新的 State；State 在内部构造 `Div`。
- 平台对象保存共享配置，不持有某个按钮的焦点、手势、波纹、动画或 State。工厂无参，不把 `ripple`、`version` 等配置逐项传给 State。平台内部可通过类型明确的 getter 直接读取本平台配置。
- 平台配置、应用内变化的外观、单个按钮状态是三件事。深浅色、高对比度、字号、局部样式、减弱动态效果等按现有机制更新，不能为此切换应用实现或丢失焦点。
- 公共按钮只处理通用行为。不要为了统一签名把所有品牌参数塞进 Button；不要再设计第二个公开按钮热区类。不能满足原需求的地方，列出冲突，先确认再改。
- **最新决定优先：Key 只在示例预览区。** 正式实现不需要平台 Key、根节点订阅、重启应用或调试热重载。示例的运行时切换不是正式库的生命周期要求。

## 2. 现在可以运行的例子

入口：[main.dart](../../../example/lib/main.dart) → 首页「按钮多态」→ [index.dart](../../../example/lib/src/pages/platform_button/index.dart)。这是独立试验，**不是**首页「按钮」或已经替换过的正式 Base Button。

| 位置 | 职责 |
| --- | --- |
| [button.dart](../../../example/lib/src/pages/platform_button/button.dart) | `Button.createState() => PlatformComponents.instance.createButtonState()`。具体的 `ButtonState` 自己可用，构造一个 Div，默认没有外观。 |
| [desktop.dart](../../../example/lib/src/pages/platform_button/desktop.dart) | 桌面端 State 提供紧凑尺寸、悬停、按压、键盘焦点和禁用外观。它不是完整 Windows 实现。 |
| [mobile.dart](../../../example/lib/src/pages/platform_button/mobile.dart) | 同一个移动端 State 支持有、无波纹两种配置。工厂只返回 `.new()`。用户的写法是文件级 `MobileComponents get components => PlatformComponents.instance as MobileComponents;`，读取 `components.ripple`。 |
| [platform_button_test.dart](../../../example/test/src/pages/platform_button_test.dart) | 验证实际 State、挂载和销毁、按压第一帧、波纹退出、回调更新、键盘与读屏，不依赖 State 公开一份 ripple 属性。 |

`dd510b00` 把桌面默认值移到示例 `main()`。按钮组通过页面的 `setState` 修改示例实例，`ObjectKey(components)` 只放在预览区已有的 Column 上。不能用 `runtimeType` 作 Key：两种移动配置类型相同。体验按钮不带平台 Key，计数保存在预览区之外。导航、页面、切换组的 FocusNode 和快捷键历史都不用重建。

- 示例 `PlatformComponents.instance` 是可写的；正式库 [Components.instance](../../../packages/core_widgets/lib/src/cores/component/components.dart) 已经限制每个 isolate 只初始化一次。示例现在有两条入口是为了隔离试验，不要照搬成正式库的两份全局状态。
- 局部 Key 只负责局部重新挂载，**没有把静态变量变成局部变量**。只有预览区使用这个可换的示例按钮。若以后同屏并排预览多个实现，不能继续共用这一个可写实例。
- 直接强转依赖“当前 State 属于当前实现”。实测不重挂就换全局实例，或者重挂祖先但让同一颗按钮的 GlobalKey 跨平台复用，旧 MobileButtonState 再构建时都会读到 DesktopComponents 并抛 TypeError。不要用静默关闭波纹掩盖错误。普通 rebuild 和 `reassembleApplication()` 也不能保证重跑 `createState()`。
- `mobile.dart` 的文件级 getter 是用户在 `4a635b22` 后的工作区修改，不在 `dd510b00` 的提交范围内。接续时以实际文件为准；不要覆盖、代提交用户的未提交文件。

**波纹回归记录。** `78c28fba` 的移动样式有整颗按钮按下变淡；`e3070f4c` 接入波纹时两种反馈叠加。录屏中按下第一帧波纹透明度为 0，按钮已从 1 跳到 0.7，松手又跳回 1。`7548d53f` 只在波纹模式移除示例默认的按压透明度，普通移动按钮仍保留 0.7。对比 `1773568d`，波纹实现目录没有变化。不要因此改扩散曲线、Shader 或删除用户自定义按压样式。

## 3. 正式库方案（建议，尚未实施）

### 3.1 只有一份应用实现

**最重要的依赖边界：Core 不反向引用 Base。** [imports_test.dart](../../../packages/core_widgets/test/imports_test.dart) 明确检查 Button 只能定义在 Base，且 Core 不能通过导入、转导、part 绕回 Base。不能直接在 Core 的 Components 里加返回 Base ButtonState 的方法，再把测试删掉。

建议沿用示例名称，在 Base 层声明 `PlatformComponents extends Components`，由 `base_widgets.dart` 导出。三个品牌现有的 Components 子类改为继承它。只有 Core 的 `Components.instance` 存储对象；Base 的静态 getter 提供有按钮能力的类型视图。无需新注册表、第二个 setter、字符串映射或通用工厂框架。

以下为**提案片段**，不是当前正式库已经支持的用法：

```dart
// Base 层。只通过公开入口依赖 Core。
class PlatformComponents extends Components {
  const PlatformComponents();

  /// 已安装品牌时返回原对象；只有 Core 时提供无品牌按钮实现。
  static PlatformComponents get instance {
    final app = Components.instance;
    return app is PlatformComponents ? app : const .new();
  }

  /// 每次挂载都返回新对象。
  ButtonState createButtonState() => .new();
}
```

```dart
// Button 内部
@override
ButtonState createState() => PlatformComponents.instance.createButtonState();
```

```dart
// AndroidComponents 内部；另两端只替换返回类型。
@override
AndroidButtonState createButtonState() => .new();
```

- 正式应用只写一次 `Components.instance = const AndroidComponents(version: .m3);`，或换成 `CupertinoComponents(version: .ios26)`、`WinComponents(win7: true)`、用户自定义实现。根部仍由 `App` 合并样式。不要先读默认实例再覆盖：当前首次读取也会锁定实例。
- 无品牌时上面返回的常量只提供 Base 的按钮构造行为，不替换现有 Core 对象及其图标、样式、选区、滚动配置。品牌内部读取自己的类型化配置，不在每个属性旁重复判断。显式调用错品牌组件不属于无品牌回退。
- 现有 `ComponentProvider` 仍服务旧组件、画廊和文档。它能改变局部样式，不能在无 context 的 `createState()` 中替换全局实现。不要要求同一个普通 Button 按局部 Provider 变成另一种品牌。画廊的显式品牌组件仍需兼容原入口；确有同屏不同品牌要求时，先另定边界。
- 由各平台公开入口重导出**同一份** Base Button，避免多份同名 Widget。平台内部的 `components` getter 不统一转导到业务入口。检查现有 show/hide、Flutter 同名控件和仅导入品牌包的示例。

**接口验证（2026-12-31）**：用上面这段 PlatformComponents 和仓库真实的 Components、App、Div，分别跑了两个独立的临时 Widget 测试。两项都通过；临时文件不入库，正式迁移时把下列断言纳入对应包：

1. 启动时安装测试品牌，Core 与 Base 读到同一实例，二次赋值抛 StateError。普通 Button 和带品牌独有参数的显式子类得到相同类型、不同实例的 State。更新文案不更换 State，两颗按钮卸载后都不再 mounted。
2. 不安装品牌时，普通 Button 得到基础 ButtonState，渲染 Div，Core 的默认实例没有被替换。

这只验证了类型、分派和生命周期，**没有证明真实三端的外观和交互已经迁移**。

### 3.2 一次挂载、一个激活入口

[旧 Base Button](../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart) 现在继承 Div，由 `ButtonFactory.createButtonElement` 选择 `ButtonElement`，元素负责绑定事件、语义与布局。目标是把这些职责放回 ButtonState 和 Div，不是把 ButtonElement 原样换名。

1. **Widget** 保存声明。保留现有 `style / event / onTap / disabled / selected / autofocus / focusNode / child`。正式库已有的 `block`、`semanticLabel` 有真实使用者，第一阶段保留，不凭示例缺少它们就删除。暂不新增通用 `loading / primary / filled / variant / ripple`。
2. **ButtonState** 直接继承 `State<Button>`，可直接用作默认实现，不再拆一个只会调用父类的 CoreButtonState。每次 build 读最新 widget。普通路径构造一个 Div；平台提供外观并按需装饰。只有三端实际用到的差异才成为可覆写方法，不预设一组空钩子。
3. **事件和语义**：显式 `event.onTap` 优先，简写只补缺；不覆盖自定义键盘策略。Enter 首按、Space 松开、指针和读屏各只激活一次。禁用、卸载、无回调时不激活；旧语义回调要检查 mounted、当前 disabled 与最新回调。区分普通按钮 `selected == null` 和未选中 `false`。焦点节点由创建者释放。
4. **布局与样式**：保留显式宽度优先、block、按内容收缩、焦点框、图标色及 RTL。示例使用 `widget.style ?? defaultStyle`；旧基础按钮显式样式整份替换，三端成品按钮通常在平台外观上合并。不能把示例的替换规则直接套给三端，否则一次局部颜色覆盖就会丢失平台尺寸和反馈。迁移前分别固定测试。
5. **组合控件**只需要点击、焦点和按钮语义时，直接构造 Div，复用已有 `Button.wrapEvent`、`Button.wrapSemantics` 的行为；需要专属选择、展开等语义时保留原语义。不要再让内部按钮走全局分派，也不发布一个 `ButtonTarget extends Div` 来绕过自己。
6. **显式品牌入口**建议保留现有构造签名。可让 AndroidButton、CupertinoButton、WinButton 继承公共 Button，并直接创建本品牌的同一个 State；普通 Button 由全局对象创建。只在品牌内部识别显式入口的特殊参数，普通 Button 走品牌默认值。不得把普通 `widget` 无条件强转成品牌 Widget。保留旧 Provider 入口时，显式品牌的版本和材质必须从同一来源读取，不能用全局强转破坏画廊。

**必须先断开递归**：三端现有成品按钮的 build 都会再创建 Base Button。不能做成 `Button → AndroidButtonState → AndroidButton → Button`。两种入口最终共用平台已有的样式与交互实现，终点是 Div，特殊材质、额外热区与装饰只建立一次。

## 4. 各平台不能丢掉什么

| 实现 | 现有差异 | 迁移与验收 |
| --- | --- | --- |
| [Core / Base](../../../packages/core_widgets/lib/src/base_widgets/basic/button/button.dart) | 旧的无配置默认蓝底；示例的默认 State 无预设外观。已有键盘、焦点、读屏、局部预设及 block 规则。 | 第一阶段先保持正式库现有外观，是否改为无外观另定。不引入任一品牌依赖。自定义库只覆写所需 State。 |
| [Android](../../../packages/android_ui/lib/src/components/basic/button/index.dart) | M2 / M3 不只是颜色：普通和 block 高度目前为 36/44、40/48；含 type、variant、loading、minTapHeight。 | 保留 M2 纯色扩散与 M3 颗粒波纹、显式版本覆盖、键盘居中、指针落点、取消与多指。热区扩大不能拉长可见背景，加载环不能导致宽度变化或重复激活。 |
| [iOS](../../../packages/ios_ui/lib/src/components/basic/button/index.dart) | iOS 18 文字/填充、26 玻璃/着色玻璃，已有 filled、44/50 高度、动作字体、触点光源。 | 保留按压、移动、取消、减弱动态效果、玻璃不可用时的回退及资源释放。光源和 shader 属于单个 State，追踪不吞用户事件。 |
| [Windows](../../../packages/win_ui/lib/src/components/basic/button/index.dart) | Windows 7 Aero、Windows 10、局部 WinFluent、高对比度和 primary。 | 保留悬停、按压、焦点框、强调色、禁用、减弱动画与现有外观缓存。primary 不抢窗口 Enter。缓存只含样式，不能保存 Widget、事件或 State。 |
| 自定义设计系统 / 其他宿主 | 工作区有三个成品库，没有单独的 macOS、Linux、Web 成品按钮库。 | 由应用选已有实现或扩展 Base。用鼠标、触摸、键盘、读屏分别验证，不制造不存在的平台包，也不把桌面示例等同于 Windows。 |

**实际兼容点：**

- Android 的 [版本判断](../../../packages/android_ui/lib/src/app/index.dart) 与 [波纹扩展](../../../packages/android_ui/lib/src/commons/ripple/index.dart) 必须一致。`withRipple` 扩展在 **Div** 上；改完后 `Button(...).withRipple()` 将不再成立。把装饰移到真正的 Div，不给普通 Button 再包一遍波纹。保留 M2 合法的按压阴影，不要统一清空所有 `onTap` 样式。
- iOS 的 [CupertinoComponents.of](../../../packages/ios_ui/lib/src/app/index.dart) 和 [GlassSurface](../../../packages/ios_ui/lib/src/components/skin/glass.dart) 目前用 `ComponentProvider.maybeOf`。只装全局 App 而无局部 Provider 时，前者可能抛错，后者可能直接跳过透镜准备。要同时验证这两条读取路径；玻璃 mixin 还服务别的控件。
- Windows 的 [ControlSkin.of](../../../packages/win_ui/lib/src/components/skin/index.dart) 读取局部 Fluent、WinComponents、明暗、对比度和强调色。不能把所有这些值在 main 中固定。保留键盘导览和视觉反馈的分工。
- 品牌版本、样式、局部 Provider 的兼容要在**同品牌**里验证。Android 画廊仍可展示 M2/M3，局部 WinFluent 仍可变；不承诺在同一 isolate 内把所有已挂载的普通按钮从 Android 热切成 iOS。

## 5. 必须逐处核对的旧调用

| 调用点 | 风险与处理 |
| --- | --- |
| [Tag 关闭按钮](../../../packages/core_widgets/lib/src/base_widgets/basic/tag/tag.dart) 与 [Android Tag](../../../packages/android_ui/lib/src/components/data/tag/index.dart) | `Widget Function(Button item)` 目前依赖 Button 是 Div，Android 对它直接调用 withRipple。若改为 Div 回调就是公开签名变化，先列出迁移方式；保留关闭与标签本体的事件隔离。 |
| [Table 展开箭头](../../../packages/core_widgets/lib/src/base_widgets/data/table/cells.dart) 与 [Android Table](../../../packages/android_ui/lib/src/components/data/table/index.dart) | 展开构建器读取 Button 的 child、disabled、semanticLabel、event，再生成图标按钮。不可一律把参数改成 Div；保留展开语义、行点击隔离和图标尺寸。 |
| AppBar 返回、Picker 确认/取消、工具栏、菜单 | 真正要平台按钮的继续用 Button；只有定制热区的保留本控件布局与语义。不能批量替换所有 Button。 |
| Android 图标按钮、消息、日历、时钟；iOS 清除键、ActionSheet、AlertDialog；Windows 命令、输入框、导航项 | 逐处检查是否已经有专属布局、触控区、装饰或键盘动作，避免二次平台外观、焦点停靠点或波纹。 |
| [ButtonGroup](../../../packages/core_widgets/lib/src/base_widgets/forms/button_group/body.dart) | 组内本来就是 Div，复用键盘策略。保留方向键、Home/End、禁用跳过、单选/多选、焦点和共享边；不要改成一排成品 Button。 |
| 旧 API、文档、测试和性能基准 | 搜索 ButtonElement、ButtonFactory、Button 是 Div 的断言、`.withRipple()`、依赖 Div 的扩展、强转、Widget 类型查找及导出冲突。以实际 RenderDiv 或语义验证，不要单纯删掉失败断言。 |

### ButtonThemeData 单独决策

示例不需要它；正式库**仍有消费者**。它允许 `Tokens.button` 在子树中按字段覆盖 height、blockHeight、rounded、fontSize、iconSize、bgColor、borderWidth、borderColor。它和“选择哪一种 State”不是同一个问题。

- 除了 Base Button、ButtonGroup、Android 和 iOS 按钮，Android [输入框](../../../packages/android_ui/lib/src/components/form/input/appearance.dart) 取紧凑高度与字号，[确认对话框](../../../packages/android_ui/lib/src/components/feedback/dialog_confirm/index.dart) 取操作区高度、间距和折行依据。Windows 按钮主要走 ControlSkin。
- 第一阶段不删除类型、token、生成文件或导出，不给新接口再加一层主题。以后若取消，先把输入框和弹窗的尺寸归还各自布局，明确普通/块级尺寸、局部覆盖、明暗合并、组边框与禁用色由谁提供，再评估 Style 能否完整表达。不能只把 36/44/40/48 抄到每个地方。
- 迁移后再决定是否下线公开类型及兼容期，并同步 [主题示例](../../../docs/lib/examples/android_ui/theme.dart)、文档与测试。不要把此项和工厂切换绑成一次提交。

### 推广到其他组件的条件

只在组件确实需要品牌独立的状态或构建过程时考虑同样的入口。只有颜色、尺寸变化时继续用 Style；仅多一层反馈时装饰已有 Div；已有统一交互模型的组件不要复制状态机。Checkbox、Radio、Switch 先保留原有绑定与分组，Input 保留编辑、选区和焦点处理，Scroll 保持其现有协议。它们都不是本次 Button 迁移的授权范围。每次只处理一个组件，先列出三端差异和复用它的控件，再决定是否需要新增工厂方法。

## 6. 执行顺序与停点

| 阶段 | 交付 | 通过条件 |
| --- | --- | --- |
| 0 · 已完成 | 示例局部切换、真实 State 和两种反馈，记录本方案。 | 本轮 5 项按钮测试、3 项桌面快捷键变体通过；示例改动范围格式和分析通过。没有跑三端正式库全量测试。 |
| 1 · 待确认 | 固定旧行为和跨包使用清单；逐处处理依赖 Button 是 Div 的热区与波纹调用。 | 先补行为基线，列出破坏性 API；若无法保留原签名，先确认再改。不提前切换公共 Button。 |
| 2 · Base | 在 Base 增加示例同构的无参 State 创建路径，替换旧 Element 分派；保持 Core 依赖边界。 | 无品牌可运行；自定义 State 每次挂载独立；同一节点更新不换 State；旧事件、布局、焦点、语义、主题测试仍有等价覆盖。 |
| 3 · 三端 | 按 Android → iOS → Windows 分别迁移，每个品牌独立提交。先共用该品牌的最终 Div 构建，再接入全局选择。 | 每端同时测普通 Button 和显式品牌入口、原画廊与纯全局启动。任一端不满足时停在该端，不用新增公共参数临时绕过。 |
| 4 · 收尾 | 审查导出、文档、性能及兼容说明。单独决定 ButtonThemeData 去留。 | 各包静态分析和完整回归，比较首挂、列表更新、禁用与动画开销。没有完成这些验证前不宣布重构完成。 |

**分包验证清单**（相对各包 test 目录；每个测试子集限 10 秒，底层变更最后再跑全量）：

- Core：`imports_test.dart`、`src/cores/component/app_test.dart`、`src/base_widgets/basic/button_{activation,focus,keyboard,style}_test.dart`、ButtonGroup、Tag、Table。只替换“Button 是 Div”这一过期断言，不放宽 Core → Base 的禁令。
- Android：`android_button_test.dart`、`button_press_test.dart`、`button_contrast_test.dart`、`ripple_test.dart`、`ripple_controls_test.dart`、`ripple_actions_test.dart`、按钮组、输入、弹窗和表格。至少观察落点、按下第一帧、抬起、取消、长按、连续点击与退出；不能只断言出现过波纹。
- iOS：`button_test.dart`、`ios_skin_test.dart`、`ios_glass_tracking_test.dart`，含禁用、光源移动、减少动态效果、着色器不可用与卸载。
- Windows：`controls/controls_test.dart`、`controls/theme_test.dart`，含 Aero、普通桌面、Fluent、对比度、主操作、Tab/Enter/Space。另检查鼠标离开和按下时禁用。
- 三端各增加一个**独立测试入口**，在首次读取前设置本平台，验证无局部 Provider 时也能工作。不同设计语言分测试文件/隔离运行，不给生产单例增加 reset。检查文档预览、示例和 benchmarks 中的 Button 绑定。
- 复查引用：`git grep -n -E 'ButtonFactory|ButtonElement|ButtonThemeData|Tokens\.button|\.withRipple\(|Function\(Button' -- packages example docs`。同时人工检查类型推断及跨行构造，搜索不能代替分析器。

## 7. 交接记录

- 恢复分支相对共同起点 `40bbdbce` 只有快照 `f01b9632`，119 个文件，+1133 / −1166。可参考它的无参工厂和三端验证场景，不照搬其 Core 层迁移、公开 ButtonTarget、抽象 ButtonState + 空壳 CoreButtonState、通用加载环以及主题删除。旧的 wrapEvent、wrapSemantics、block、semanticLabel 早已存在，不是该分支新发明的接口。
- 这次只改了示例、测试和本记录。不要改写用户的文件级 getter、生成的插件注册文件或与按钮无关的页面。后续先检查 `git status` 和最新差异；方案有变时更新本页的决定、验证与下一步，而不是依靠聊天记忆。
- **下一步先确认**：是否采用“Core 保留单例，Base 提供 PlatformComponents 类型入口”；是否保留既有品牌专属构造方法和旧基础按钮默认外观；旧的 ButtonFactory / ButtonElement 及调用方把 Button 当 Div 用的破坏性变更是否接受。未确认前，不启动正式库迁移。
