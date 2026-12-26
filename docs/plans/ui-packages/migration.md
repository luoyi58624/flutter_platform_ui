# 迁移顺序、风险与验收

[架构总览](README.md) · [模块归属](modules.md) · [选区协议](selection.md)

## 实施记录

**后续变更**：拆包时的静态选区注册已由 `ComponentProvider` 和 `M2Components` 替代。主题变量与平台图标均已归入 Core，见[现行架构](README.md)。

**当前结构**：基础组件已合入 `core_widgets/lib/src/base_widgets/`，独立入口为 `package:core_widgets/base_widgets.dart`。组件测试随迁至 `core_widgets/test/src/base_widgets/`，表格存储等依赖由 `core_widgets` 声明。下表和原计划中的三包依赖关系记录首次拆包时的状态。

`refactor` 分支：`f5a83c4` 分离包身份与依赖，`750e927` 迁入生产模块及示例，`7133010` 迁移测试和架构门禁。`6927dc9` 仅作为盘点基线，不是可构建的旧版本。下文勾选代表已落实的责任，并不表示按原顺序逐条提交。未勾选项见下列差异。

| 工程 | 测试文件 | 全量用例 | 墙钟时间 |
| --- | ---: | ---: | ---: |
| core_widgets | 121 | 2,203 | 89.91 s |
| 基础组件包（当时独立） | 53 | 325 | 61.05 s |
| material2_ui | 14 | 112 | 38.33 s |
| example | 18 | 58 | 54.23 s |
| flutter_platform_ui | 106 | 717 | 94.97 s |

五个工程独立执行 `dart pub get --offline`、`dart analyze` 和 `flutter test --no-pub --reporter=expanded`，合计 **3,415 项通过**。时长为并行运行时每个工程的耗时，不是单项测试耗时。冷启动的部分子集在 10 秒内未加载完成，已停止。预热后右键菜单、焦点和工具条子集 46 项用时 8.34 秒，架构与嵌套回归 40 项用时 6.23 秒，两个独立入口子集分别用时 4.45 和 4.72 秒。

### 与原方案的差异和后续验证

- **后续调整**：P1e、P4 记录的是首次拆包。此后 Popup 内核及其测试归入 Core，Base 兼容转导原有类型，保留 PopupBubble 和 OverlayTransition。菜单通过 Core 公开的 PopupExitFollower 跟随祖先退场。
- 根 `lib/` 已清空，`test/` 保留跨包回归。三包与 example 使用相对 path，不依赖根包反向转导。仓库外消费者没有扫描，未发布兼容包。
- Core 的 `test/testing.dart` 只白名单导出跨包回归需要的类型，不由生产入口转导。`test/imports_test.dart` 检查本地依赖、入口、条件导入、part 以及品牌反向依赖。
- Base 通过实例入参定制。Button、ContextMenu 等有多实例隔离测试，未对每个家族额外建立双实例矩阵。菜单行实际参数为 `itemBuilder` 和 `itemStyleBuilder`。
- Material 2 提供 Button、Card、Input、Dropdown、ContextMenu、PopupMenu、Scroll 等封装。Form、通用 Popup、Menu、数据及其他行为组件直接转导，避免复刻状态、焦点和控制器；不代表所有组件均有独立 Material 皮肤。
- 端到端链路由三包测试、跨包测试与 example 共同覆盖，不集中在一个 Material 测试文件。Android 系统动作和 iOS 外观有模拟测试，未做移动真机、Web 浏览器和桌面发布包验证。
- 生成文件随所属库迁移并参与分析及编译，未重新运行代码生成器。项目使用已有依赖缓存，未验证从零下载环境。

## 1. 起点与依赖顺序

基线 `6927dc9` 是迁移中间态，不是已知通过测试的版本：

- 当时根工程和基础组件包的 `pubspec.yaml` 使用了相同的包名。`example` 指向根包。基础组件和 Material 两个新模板仍有 Calculator 和模板测试，Core 测试也仍在调用 Calculator。
- `packages/core_widgets/lib/cores.dart` 只有 library 声明。旧入口和组件内仍引用已移动的 `official_widgets.dart`、`components/index.dart`、`../base/...` 等；不能把目录已存在当作迁移完成。
- `core_widgets` 中两个默认刷新器与浮动工具条直接导入当时的基础组件入口；`SelectionHost` 直接使用具体菜单、弹层、图像和 url_launcher。**不能靠给 Core 增加 Base 依赖来修复。**
- 根 `test/imports_test.dart` 固化了旧的双入口和目录假设。需要以新规则替换，而非删除架构检查。基线跟踪根 `test` 下 290 个、`example/test` 下 18 个 `*_test.dart` 文件；这是文件盘点，不是用例通过数。

```mermaid
flowchart TD
  P0["P0 基线与包身份"] --> P1["P1 切断反向依赖，Core 最小闭环"]
  P1 --> P2["P2 文本、图片、编辑与滚动边界"]
  P1 --> P3["P3 Base 基础组件与表单"]
  P2 --> P4["P4 Popup、Menu 与交互组件"]
  P3 --> P4
  P4 --> P5["P5 Material 第一条用户路径"]
  P2 --> P6["P6 输入、表格等完整覆盖"]
  P3 --> P6
  P5 --> P6
  P6 --> P7["P7 示例切换、清场、全量验收"]
```

**先验证一条完整路径，再批量扩展。** 首条路径：用户只导入 Material → 安装选区实现 → 一个 Button 打开内容 → 文档右键复制 → 编辑器长按出现句柄、放大镜和工具条 → 关闭后焦点与选区正确。表格、树和大批控件不阻塞首条路径。

## 2. 分阶段执行清单

### P0 · 固定包身份和可核对的基线

- [ ] 记录当前分支和已有工作区差异，保存迁移前的外部入口、使用者、现有失败和受影响测试清单。优先调查仓库外是否依赖根包路径和 `base_widgets.dart`。
- [x] 保留 packages/material2_ui，直接替换模板。根工程命名为 flutter_platform_ui。
- [x] 在新包各自目录解析依赖。过渡期根旧包和新 Base 不在同一依赖图；根改名后不再有同名包；各包独立解析。新包 path 仅指向下层；在 P7 才切换正式 example。
- [x] 逐包用真实入口冒烟测试替换 Calculator 测试。保护旧测试，迁移契约时标注替代用例，不能靠清空测试目录获得绿色结果。

**通过条件**：三个目标包身份唯一，各自依赖来源明确；旧根包现状已记录，新增失败有归属。P0 不以旧根已经恢复编译为前提。

### P1 · 优先打通 core_widgets 最小闭环

这是一组有相互依赖的修改，建议在隔离分支连续完成。先落协议再迁调用，不把中间尚不能独立使用的快照当成可交付版本。

- [x] **P1a 入口与依赖。** 建立 `cores.dart` 和 `widgets.dart`，核对 `flutter_widgets.dart` 的 hide 名称和别名；按实际库逐处修正 import/export/part、Web/IO 条件导入。下沉必要的 Haptics、安全视口计算和通用扩展；桌面端判断使用 `TargetPlatformExt.isDesktop`。
- [x] **P1b 协议。** 提取 SelectionGlobalConfig、菜单能力、句柄与镜框契约。用无品牌测试替身验证四项全空、单项启用和实例开关。不要把当前 `SelectionHandleStyle.android()` 等指向具体实现的工厂带入 Core。
- [x] **P1c 宿主。** 按[选区方案](selection.md)拆 `host.dart`、`toolbar.dart`、`overlay.dart`。替换 ContextMenu 包裹和 PopupState 控制；处理右键按下/抬起、嵌套来源、失效命令、点击组、定位、句柄移除和镜框遮挡。
- [x] **P1d 滚动。** 移除 Scroll 对组件预设的读取，保留 `onRefresh`、`refresher`、控制器和快照。建议 Core 无显式刷新器时采用只保留触发、回弹和语义的中性策略，确保已有 `onRefresh` 不静默失效；Material 的 Scroll 封装按实例优先、否则按平台构造刷新器。无 `onRefresh` 不构建指示器。核对所有支持刷新的构造路径，补显式刷新器、无默认外观、手势取消和控制器触发四组回归。
- [x] **P1e 物理拆出。** 把 Form、ModelValue、Divider、Progress、Popup、Menu、通用 ContextMenu 按归属移到 Base；把工具条、平台图标、刷新器、句柄和镜框具体实现保留到 Material 目标位置。先保全实现、测试和历史，再适配新包；不让旧实现滞留在 Core 的 lib 下。未接通的新上层不能宣称已通过。
- [x] **P1f 核心门禁。** Core 单独解析并分析整个 lib，覆盖实际入口与所有残留文件。通过 Div/Scroll/Selection 的最小用例及无品牌交互测试；检查无 Core → Base / Material / 旧根导入。

**通过条件**：仅依赖 Core 能构建、布局、滚动、选中文字、复制；不配置品牌不会崩溃、拦截原生菜单或留下热区。不能通过只导出少量文件掩盖坏 import。

### P2 · 补全内核参与者与跨包接口

- [x] 迁入 Editable、Image、PageView，保持 .g.dart、part、条件导入与模块文档完整。验证输入法组合区、只读编辑器跨文档选择、图片替代文本以及分页和嵌套滚动。
- [x] 在 Core 的 `src/widgets/` 平铺 Icon、PageView、Text 和 TouchAction，图标加载器为 Icon 库私有；工具条自行测量按钮。收口 Icon、Stack，让 `PlatformIcons` 的 part 离开 Icon 库，检查 SVG 与混排行内图标回归。
- [x] 逐项解决下表中的跨包私有依赖，保留最小公共协议和包外使用测试；不开放 `internal.dart` 万能出口。

**通过条件**：编辑器不依赖 Form/Input；Base 能按公开 API 实现输入框、Popup 和双轴内容。Core 的测试夹具不依赖上层实现。

### P3 · Base 首批独立组件

- [x] 建立 `base_widgets.dart` 白名单，兼容转导 Core 的 ModelValue。优先接通 Button、Card、Divider、Form、FormItem、验证规则、Progress，随后接入分组和开关。
- [x] 后续调整：将 Progress 移回 Core 的 `src/cores/progress/`，默认刷新器与 Android 刷新器复用 `Progress.circle`；Base 继续转导进度相关类型。
- [x] 从 Card、Divider 等去掉 Token 和 StyleContextAccess 的隐式品牌读取。补必要实例参数，保留布局、禁用、焦点、语义、分组和表单作用域。
- [ ] 每个组件均在无 `ComponentProvider` 的最小 Flutter 宿主下测试，同时挂载两份不同样式的实例，验证没有跨实例样式污染。

**通过条件**：不安装 Material 也能按键激活 Button、使用 Form 注册/校验字段、使用显式样式；按钮的鼠标、键盘和语义触发不重复执行。

### P4 · Base 弹层与菜单

- [x] 按 `Popup → Menu → ContextMenu / PopupMenu / Dropdown / MenuBar` 顺序接入，保留上级 Popup 无需导入下级 Menu 的方向。保留边界翻转、返回键、焦点恢复、选区隔离和子层关闭顺序。
- [x] `Menu` 的 `menuItemBuilder`、`menuItemStyleBuilder`、面板样式、子菜单/返回图标改成实例能力并传递给子菜单。区分触屏/桌面交互和平台皮肤，Style 只接受显式值与中性布局默认值。
- [x] 拆分通用过渡协议和品牌默认动画。ContextMenu、Dropdown、PopupMenu 不再经全局 defaultTransitionBuilder 或 Provider 自动选择品牌外观。对原有类静态入口制定弃用策略。
- [x] 迁入 Tooltip、Dialog、Drawer、Notice 等，验证弹层不抢编辑器焦点，遮罩不会穿透或吞掉合法点击。

**通过条件**：Base 能单独展示普通 Popup、右键菜单、键盘子菜单和触屏菜单；不安装 SelectionGlobalConfig 也能使用这些通用组件。

### P5 · Material 2 第一条用户路径

- [x] 明确品牌令牌、字号、色阶、图标和动效；先封装 Button、Card、Form、Input、通用菜单和 Popup。入口只公开用户需要的最终类型。
- [x] 完成右键菜单、浮动工具条、句柄、放大镜及显式安装。链接、分享、Android 文本处理动作与图标查询在此包实现。系统服务不可用时仍展示标准菜单。
- [x] 将平台刷新器接到成品滚动入口。Android 的主题色和 Progress 走上层组合；iOS 使用上层暗色策略。显式传入的自定义刷新器始终优先。
- [ ] 在 Material 包测试中跑通首条路径，再迁正式 example；不要为了提前演示让主应用同时依赖两个同名 Base。

**通过条件**：测试应用只导入 `package:material2_ui/material2_ui.dart` 与必要 SDK 类型，即可使用成品组件和四项反馈；不出现双弹层、重复打开或重复点击。

### P6 · 批量迁入剩余家族

- [x] 输入与选择：InputNumber、Checkbox、Radio、Switch、Slider、Select、Picker、ButtonGroup。保留不可用态、校验和受控/非受控行为。
- [x] 导航与展示：Scaffold、AppBar、BottomTabBar、Tabs、ListTile、GroupBox、Tag、Badge、Skeleton、LoadingWidget、Watermark、Preview。
- [ ] 数据密集组件：Table 与 Tree 最后迁，验证双轴联动、列宽、排序、行身份、展开收起、回收和存储。生成文件按所属包配置单独验证。
- [x] 对照[全量迁移表](modules.md)逐项核销；每组同时注明 Base 可独立运行的测试、Material 实现或直接转导的理由。

**通过条件**：每个模块有唯一所有者，未迁能力有明确阻塞项，不以两个包复制同一套实现过渡到下一阶段。

### P7 · 切换消费者并清理

- [ ] 再次扫描旧 import、包名、导出和外部消费者。更新 example 的 pubspec、main、pages、桌面演示和测试；移除 `MyComponents` 启动路径，改为显式安装。品牌示例不导入底层 src；内核专用探针移到所属包测试。
- [x] 核对根工程为仅管理工程的非发布包，处理旧 lib、test、README、分析规则与生成配置。只有各包名称唯一且独立验证通过后，才决定是否启用统一 workspace。旧消费者需要缓冲时，在目标包提供有期限的兼容入口。
- [x] 新测试覆盖旧测试责任后，再移除 Calculator 模板、过期 Provider 实现与陈旧入口。删除前列出路径，复查并行修改。不得移除全量检查来适应新目录。
- [x] 更新三包 README、CHANGELOG、示例和公开导入对照。按 Core → Base → Material → example 顺序进行各包分析和全量无头测试；记录无法验证的真实平台项，不把冒烟通过写成全量通过。

**通过条件**：新环境能仅依靠仓库声明恢复依赖，旧目录不再是隐性编译来源；没有跨包 src、重名包、旧品牌注入或未对账测试。

## 3. 迁移前必须解决的接口

| 当前调用 | 处理方式 | 不允许的捷径 |
| --- | --- | --- |
| Table、Tree 引用 `scroll/internal/two_axis_scroll.dart` | 给双轴滚动和滚动条稳定的窄入口，必要时用公开包装屏蔽内部 Position 类型 | 直接转导全部滚动内部实现 |
| Popup 引用 `selection/core/boundary.dart` 的 SelectionBarrier | 公开选区阻断 Widget 或等价稳定能力；添加跨弹层拖选不能越界的测试 | 公开整套会话，或去掉边界 |
| Selection 引用 PopupGeometry.viewport | 把安全区和键盘裁剪抽成纯几何能力供两者复用 | Core import Base.Popup |
| Divider、Scaffold、Drawer、AppBar 读取 `StyleContextAccess` | 用实例参数、已有公开样式 API 和上层显式配色 | 为读 Token 暴露内部依赖追踪器 |
| Progress 绘制边框 | Core 的 Progress 通过 `DivBorderPainter.paint` 绘制边框，Base 仅转导 | 转导内部的 `DivBoxPainter` |
| FloatingToolbar 读取 Menu 的 MobileActionStyle | 将共用视觉常量搬到 Material，Base 提供独立菜单行为和样式参数 | Material import Base 的私有 appearance |
| PlatformIcons 是 Icon 的 part | 拆为上层独立库，通过公开 Icon 构造；复查各基础组件的图标插槽 | 内核持有整份品牌图标集 |
| `_InputBaseState` 继承 EditableState | 核对可覆写方法、可见参数类型和生命周期；用包外子类编译测试守护 | 复制编辑器或导出私有选区类 |

## 4. 依赖清单与工程门禁

| 范围 | 迁移后的直接依赖候选与检查 |
| --- | --- |
| Core | Flutter、collection、el_annotation、字体与矢量库、web；Image 使用 http，ColorExt 使用 el_dart，直接使用就直接声明。检查现有指向兄弟仓库的 el_flutter path 是否确有用途；无用途则移除，有用途先明确可复现来源。 |
| Base | Flutter、core_widgets；按实际使用补 el_annotation、equatable、el_storage 等；Table 存储不要引入 Core。 |
| Material | Flutter、base_widgets、core_widgets；url_launcher 只在此层。平台通道用可替换服务或测试替身，插件缺失不影响基础操作。 |
| 测试/生成 | flutter_test 随包；使用生成器的包单独配置 build_runner、el_gen。关注 Div 的 event/style/resolved、Editable caret、Menu、Table、Tree。不得手工拼接生成文件。 |

依赖以实际 import 为准，不从旧 pubspec 整份复制。分别验证生产依赖、开发依赖、条件导入和生成文件；不得靠传递依赖、残留 package_config 或本机全局路径“恰好能跑”。

**新架构测试至少包括**：

1. 检查 pubspec 与完整 Dart 指令（import/export/part、条件分支和相对路径解析），拒绝 Core → 上层、Base → Material、跨包 src、包外相对导入与生产代码依赖 example。
2. 从各包公共入口编译实际消费者。检查符号白名单、同名冲突、公开签名是否引用未导出的内部类型；保留 Flutter 同名 Widget 使用别名和 show 的约束。
3. Base 无 `ComponentProvider.of`、`Components` 注册表或反向查找品牌 Token。保留必要的 Form、焦点和媒体环境，不用正则一刀切禁止所有 Provider。
4. 分别从单包工作目录验证。先跑改动覆盖的无头测试子集，**单次子集限 10 秒**，超时拆解或优化，不能只延长等待。底层改动收尾再跑受影响包及上游消费者全量。

## 5. 测试迁移与回归场景

现行目录按被测源码归档：`lib/src/<模块>/` 对应同一工程的 `test/src/<模块>/`。单文件组件不再创建同名测试目录，例如 `widgets/page_view.dart` 的交互用例放在 `widgets/page_view_pointer_test.dart`。入口测试直接放在 `test/`，共享夹具放在 `test/support/` 或所属模块的 `support/`。确需同时使用多层组件的用例留在根工程，沿用被测模块的相对目录。`test/imports_test.dart` 会检查目录是否存在。

| 基线测试位置 | 目标 | 不可丢失的断言 |
| --- | --- | --- |
| `test/src/cores/div`、`scroll`、`stack`、`page_view`、`icon`、`base/text_test.dart` | Core `cores/` 与 `widgets/` | 样式失效、键盘焦点、语义、嵌套拖动、虚拟化、行内内容；刷新平台皮肤测试另归 Material |
| `test/src/cores/selection/core`、`docs`、`box`、`editable` | Core + Material 分拆 | Core 用测试替身验证协议；真实画笔、命令和外观在 Material 测。保留旧的来源切换、权限和时序断言 |
| `test/src/cores/magnifier`、`selection_handle`、`floating_toolbar`、`scroll/refresh/{android,ios}_test.dart` | Material `selection/` 与 `scroll/refresh/` | 独立组件、尺寸、平台差异、超长工具条收纳、动画和主题色 |
| `test/src/cores/popup` | Core；气泡与提示服务过渡归 Base | 锚点与指针定位、首次布局、触发、弹层返回和嵌套退场 |
| `test/src/cores/base/button`、`model_value` | Base `basic/`、Core `widgets/` | 按钮激活、焦点、键盘在 Base，双向绑定在 Core；按钮外观跨包测试在根工程 |
| `test/src/cores/progress` | Core | 条形、圆环、缓冲、渐变及不确定进度动画 |
| `test/src/cores/base` 其余、`form`、`menu`、`layout`、`preview`、`test/src/base_widgets` | Base；品牌相关另测 | 键盘、禁用、触屏滑选、表单、响应式、数据控件行为 |
| `test/src/commons`、`extensions`、`widgets`、`support` | 随被测 API 分散 | 共享夹具不跨包引用私有实现；按钮测量随浮动工具条验证，展示组件进 Base |
| `test/src/components/provider_test.dart`、`test/imports_test.dart` | Material `app/root_test.dart` 与根架构检查 | 迁移原主题/嵌套语义，替换旧目录假设，保留同名冲突检查 |
| `example/test` | example | 仅用户侧入口启动、页面跳转、编辑与选区、表单交互、大文本样例 |

首批优先选取现有小用例：`selection/core/host_lifecycle_test.dart` 的旧命令失效、`feedback_test.dart` 的连续拖动、`basic/button_keyboard_test.dart`、`forms/form_test.dart`、`cores/popup/position_test.dart`、`overlays/menu/shortcut_test.dart`、`example/test/src/pages/selection_test.dart`。按测试名称缩小范围，不一次启动所有目录。

**选区专项验收**：四项全空与分别启用；右键相同坐标重复打开；外层菜单和原生菜单不被无实现的选区吞掉；内外文档与只读编辑器切换；光标折叠、RTL、拖动移除句柄；滚动和变换只更新投影；安全区、键盘、离屏停靠；菜单关闭不误清选区；替换编辑对象/卸载后旧命令和异步结果失效；系统动作超时、无插件、无权限；安装一次、重复安装和测试恢复隔离。

## 6. 提交边界与停止条件

- 一个提交只解决一个可说明的迁移目的。移动与算法改动分开，模板改名与真实组件实现分开。提交前核对路径和暂存区，不带入其他会话的未提交文件。
- 任一新反向依赖、公共签名泄漏私有类型、重复命令、被吞掉的点击、残留热区或大幅重建都阻塞对应阶段。先修根因，再迁下一批。
- 遇到并行编译干扰，使用干净隔离副本核验，清理本次临时目录。需要撤回自己尚未共享的提交时，先核对 HEAD 与并行工作，按仓库约定使用 `git reset --soft`，不覆盖工作区。
- 每阶段结束在这里补充记录：**阶段 / 提交 / 验证与耗时 / 尚未覆盖 / 下一步**。无法恢复的基线行为必须有明确决策，不默认为“重构后不再支持”。
