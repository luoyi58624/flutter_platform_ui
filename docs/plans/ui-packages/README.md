# Flutter UI 三层架构

**状态：三个职责层、四个组件包。** Core 与 Base 共用 `core_widgets` 包，各自提供独立入口；成品层有 `android_ui`、`win_ui` 和 `ios_ui`。原拆包基线为 `6927dc9`，详见[实施记录](migration.md)和[当前使用说明](../../../README.md)。

| 文档 | 回答的问题 |
| --- | --- |
| 本页 | 三个层次如何协作、谁拥有公开 API、哪些依赖不允许出现？ |
| [组件精简与迁移对照](components-cleanup.md) | 哪些组件改由 Components 创建 State？各端覆写什么？旧构造参数如何迁移，源码实际减少多少？ |
| [模块目录与逐项归属](modules.md) | 现有每组源码移到哪里？哪些文件不能整目录搬走？ |
| [选区全局协议与交互边界](selection.md) | 如何只用 `(context, state)` 构建菜单，保留文档和编辑器行为？ |
| [Button 跨平台重构方案与交接](platform-button.md) | 示例验证了什么？如何让应用选择按钮 State，三端迁移还需要确认哪些兼容问题？ |
| [重构前的组件逐组对照](button/02-families.md) · [Button 改动边界](button/00-scope.md) | 当时统计的 286 个公开 Widget 类之间有哪些差异？哪些只共用部分行为，哪些调用真的依赖 Button 是 Div？ |
| [迁移顺序与验收清单](migration.md) | 先做什么、如何切换同名包、每一步如何验证和停止？ |

## 1. 要得到的结果

**应用按需依赖 `android_ui`、`win_ui` 或 `ios_ui`；另一个设计系统只需依赖 `core_widgets`，按需导入内核和基础组件。单独使用渲染内核不需要安装任何设计系统。**

| 层 | 服务对象 | 负责 | 不负责 |
| --- | --- | --- | --- |
| Core（`cores.dart`、`widgets.dart`） | 自定义渲染、编辑器及组件作者 | Div 渲染和事件、滚动、平台滚动条和刷新器、Popup 浮层、Menu、选区反馈、编辑、文本与图像参与、组件预设、主题变量与图标 | 按钮、表单、对话框、平台分享与链接调用 |
| Base（`base_widgets.dart`） | 构建设计系统的人 | 可独立工作的 Button、Card、Form、Input、PopupBubble、ContextMenu 等；状态、键盘、焦点、无障碍、组合关系 | 从 Provider 查皮肤、注册选区默认外观、强制 Material 图标或动效 |
| `android_ui` | 使用组件的应用开发者 | 成品组件、根样式、菜单过渡、选区平台扩展命令 | 重写底层命中、文本排版、选区算法或复制一份表单状态机 |

三个品牌包处于同一层。Android 使用 `AndroidComponents(version: .m3)` 选择 Material 3，默认是 Material 2。iOS 通过 [IosComponents](../../../packages/ios_ui/README.md) 在 18 和 26 两套外观间切换。Windows 使用 `WinComponents(win7: ...)`，详见 [Windows 示例](../../../packages/win_ui/example/README.md)。Material 2 的基础组件复用边界见[逐模块审计](material2-base-audit.md)。

这里的“原子”指**独立的使用和定制单元**，不是“不能组合其他组件”。例如 `Menu` 可以复用 `Popup` 和 `Scroll`，但不能要求祖先提供一份组件注册表。无品牌也不等于不可用：没有主题时仍要有合理布局、命中范围、禁用态语义与键盘操作。

## 2. 依赖图与仓库布局

实线表示编译期依赖，虚线表示按子树提供的组件实现。**内核只调用自己定义的协议，不导入实现包。**

```mermaid
flowchart TD
  Example["android_ui/example"] --> Material["android_ui · 成品组件"]
  subgraph core_widgets
    Base["base_widgets.dart · 无品牌基础组件"] --> Core["cores.dart / widgets.dart · 视图内核与独立组件"]
  end
  WindowsExample["win_ui/example"] --> Other["win_ui · 成品组件"]
  iOS["ios_ui · 成品组件"] --> Base
  iOS --> Core
  Other --> Base
  Material --> Base
  Material --> Core
  Other --> Core
  Core --> Flutter["Flutter SDK / 必要的底层依赖"]
  Material -.->|提供 AndroidComponents| Config["ComponentProvider（定义在 core_widgets）"]
  Other -.->|提供 WinComponents| Config
  iOS -.->|提供 IosComponents| Config
  Core --- Config
```

```text
仓库根目录/                            # 最终只做工程管理，不再发布基础组件
├── pubspec.yaml                       # flutter_platform_ui，publish_to: none
├── docs/plans/ui-packages/            # 本计划和后续决策记录
├── packages/
│   ├── core_widgets/
│   │   ├── lib/{extensions.dart,cores.dart,widgets.dart,flutter_widgets.dart,base_widgets.dart}
│   │   ├── lib/src/{extensions,foundation,cores,widgets,base_widgets}/
│   │   ├── test/                      # 渲染、交互、协议、基础组件契约和组合
│   │   │   └── testing.dart           # 跨包回归测试探针
│   │   └── pubspec.yaml
│   ├── benchmarks/                    # 独立性能测试包，不参与运行时依赖
│   ├── ios_ui/                        # iOS 成品，支持 18 和 26 两套外观
│   ├── win_ui/                        # Windows 成品与 example/
│   └── android_ui/
│       ├── example/                   # Material 2 / 3 画廊
│       ├── lib/{android_ui.dart,src/}
│       ├── test/                      # 成品外观、主题、命令及安装
│       └── pubspec.yaml
└── example/                           # 用户侧端到端用法，保留现有平台工程与资源
    ├── lib/{main.dart,src/}
    └── test/
```

- 根工程 `flutter_platform_ui` 不发布。旧的根 lib 入口已移除，根 test 保留跨包回归。基础组件位于 `packages/core_widgets/lib/src/base_widgets/`，仅通过公开入口使用内核，内核不反向依赖它们。
- 品牌示例位于对应包的 `example/` 下。两个示例分别依赖 `android_ui` 和 `win_ui`；`material_ui` 是外部依赖，不是工作区成员。
- 根 Pub Workspace 统一解析依赖，成员声明 `resolution: workspace`，仍可按包分析、测试。保留同仓相对 path 依赖，禁止正式依赖通过 `../../` 越界读取别包源码或导入 `package:另一个包/src/...`。开发期依赖与运行时依赖分开管理。
- `ComponentProvider` 合并根样式和变量，并向子树提供平台图标、选区和滚动实现。最近的 `Components` 整份生效；图标集、滚动条和刷新器构建器不可为空，可选的选区构建器返回 null 时不回退到外层。未安装 Provider 时使用 `const Components()`，默认提供平台滚动条、刷新器、选区菜单、工具栏以及移动端的句柄和放大镜。

## 3. 公开面和定制方式

| 入口 | 目标公开面 | 限制 |
| --- | --- | --- |
| `package:core_widgets/extensions.dart` | 平台、轴向、明暗、颜色、坐标、尺寸和样式扩展 | 只导出扩展，不转导被扩展的类型 |
| `package:core_widgets/cores.dart` | 转导 `extensions.dart`，提供组件预设、Icon、视图、事件、样式、滚动、浮层、选区、编辑 API | 不公开 `SelectionSession`、`SelectionHost`、渲染缓存、内部拖动中继 |
| `package:core_widgets/widgets.dart` | 转导 `cores.dart`，另提供 ModelValue、PageView、Text、TouchAction 和 TouchActionScope | 无需同时导入两个入口 |
| `package:core_widgets/flutter_widgets.dart` | 统一处理 Flutter 同名类型冲突的辅助入口 | 保持 hide 列表可审计；不作为所有包互相转导的通道 |
| `package:core_widgets/base_widgets.dart` | 基础控件、控制器、模型、局部样式和 Builder | 不整库转导 Core；组件作者需要 `Style` 等时显式导入 Core |
| `package:android_ui/android_ui.dart` | 成品组件和用户实际需要的模型、控制器、视图、选区入口 | 使用 show 白名单；不同时公开基础版和成品版的同名 Widget |
| `package:ios_ui/ios_ui.dart` | [IosComponents、应用与导航、控件、表单、选择器、菜单和弹层](../../docs/ios_ui/index.md) | 共用 Core 手势、选区与 Base 状态，在 iOS 18 / 26 间切换，不依赖其他品牌包 |

**类型只有一个定义。** 例如 `AndroidButton` 与 `WinButton` 都在构建时组合 `base_widgets.Button`，应用不接触基础按钮；`FormRule`、`MenuItem` 或 `SelectionController` 若无需二次封装则直接转导原类型。不要为同一个模型制造两个不兼容的 Dart 类型。跨层复用由包入口限定公开名称，测试从包外视角验证可导入性。

```mermaid
flowchart LR
  User["应用 AndroidButton"] --> MB["android_ui.AndroidButton"]
  Theme["品牌颜色、密度、图标、动效"] --> MB
  MB -->|组合并提供外观与波纹| BB["base_widgets.Button"]
  BB -->|一次点击处理、焦点、语义| D["core_widgets.Div"]
  D --> F["Element / RenderObject"]
```

1. **基础组件自己执行行为。** 例如基础按钮持有禁用、键盘激活和读屏操作，外层不再套第二个点击识别器。表单、分组和弹层可以有局部状态作用域；基础控件不依赖预设来决定自身外观。
2. **品牌层显式传参。** 默认布局约束 → Material 组件默认值 → 调用者的实例覆盖；状态变体由同一套样式规则解析。`style`、`builder`、图标插槽、`transition` 和装饰回调只在需要时开放。样式合并不应改变权限、可用性或抢占事件。
3. **样式和行为分开。** `Style.vars`、`Style.onSelection`、响应式和暗色机制留在 Core。主题类型和颜色变量在 `cores/component/`，图标与平台映射在 `cores/icon/`。Material 在根部应用默认样式，Base 不依赖全局样式注册。
4. **不要求每个控件都有一层空包装。** Material 有外观或交互差异才封装；纯行为类型按需转导。应用只需导入品牌入口。
5. **兼容入口有期限。** 旧的根组件入口已移除。确有需要才保留只转导新实现的短期入口，列出弃用窗口；不让底层为了兼容而依赖上层。

## 4. 最容易放错的边界

| 组合 | 决定 |
| --- | --- |
| `Editable` / `Input` | 文本编辑引擎进 Core；值绑定、校验、输入控件进 Base；输入框外观进 Material。不能为留住 Editable 的目录而公开渲染树私有实现。 |
| `Popup` / 选区浮层 | Core 提供无外观的 Popup；选区保留独立宿主，两者共享 ViewportBounds。Base 继续转导原 Popup API，并提供气泡面板和通知过渡。 |
| `ContextMenu` / 选区右键菜单 | 通用触发器在 Base。Menu、平台样式、选区标准命令和定位在 Core。 |
| `FloatingToolbar` / 句柄 / 放大镜 | 核心提供独立组件及默认外观。Material 仅为选区工具栏添加分享、打开链接和系统文本处理。 |
| `Scroll` / 滚动条 / 下拉刷新 | 宿主、控制器、平台实现与选择策略均在 Core。`AndroidComponents` 沿用 `Components` 的滚动默认值，实例参数优先于预设。下拉刷新还需传入 `onRefresh`。 |
| `Icon` / `PlatformIcons` | 字形、SVG、行内排版和平台图标集在 Core；Material 选择图标传给 Base 的实例插槽。 |

## 5. 开工前决策

- **本轮已给定**：三层职责、Popup、Menu 和四种选区 UI 归 Core、Base 不走样式注入、先计划后实施。
- **本计划推荐**：Editable、Image、PageView、Progress 随内核；ModelValue 归 Core widgets；Button、Card、Preview 归 Base；核心包裸用时四个视觉扩展为空；原位复用 `android_ui` 模板。
- **发布前确认**：外部消费者和发布策略尚未核查。当前按仓库内直接切换执行，不发布兼容包。
- **本轮非目标**：重写 Div、选区或滚动物理算法；重做样式 DSL；追求所有平台视觉一致；同时完成全部 Material 外观。第一批功能以[迁移计划](migration.md)中的垂直样例为准。
