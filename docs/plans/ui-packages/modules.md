# 模块目录与逐项归属

[架构总览](README.md) · [选区协议](selection.md) · [迁移顺序](migration.md)

以下是**原规划与基线对照**。实际落地时保留了成组实现，不为不同外观复制状态机。详见[实施记录](migration.md)。目录按行为归属，不按文件最早出现的位置分包。树里的花括号表示并列模块，省略模块内部的测试、生成文件和 `index.dart`。先搬完整 Dart library 及其 part，再决定是否细拆；不为凑目录创建空文件。

## 1. core_widgets：视图内核

```text
packages/core_widgets/lib/
├── extensions.dart                     # 只导出通用扩展
├── cores.dart                          # 内核入口，按模块收口并转导扩展
├── widgets.dart                        # 转导内核和独立组件
├── flutter_widgets.dart                # Flutter widgets 同名过滤
└── src/
    ├── foundation/
    │   ├── focus/                      # 焦点操作、来源、键盘指示和恢复检查
    │   ├── shortcut/                   # Shortcut、平台命令键、预设、精确匹配和提示文案
    │   ├── platform.dart               # 平台分组只用于行为差异
    │   ├── haptics.dart                # 触觉反馈能力和节流
    │   └── viewport_bounds.dart        # 安全区、键盘、可用矩形的纯计算
    ├── extensions/{axis,brightness,color,geometry,style}.dart
    ├── widgets/                        # 单文件组件平铺，不设组件子目录
    │   ├── icon.dart                   # Icon 与私有矢量加载器，不含图标集
    │   ├── model_value.dart            # 受控/非受控值和通知
    │   ├── page_view.dart              # 分页和滚动链协作
    │   ├── text.dart                   # Text 对 Div 文本能力的轻量封装
    │   └── touch_action.dart           # 触屏按压、滑选与命中协调
    └── cores/
        ├── div/
        │   ├── div.dart
        │   ├── element/                # 内容绑定、Element
        │   ├── render/                 # 布局、绘制、命中、尺寸与观察
        │   ├── style/                  # 级联、变量、继承、环境、动画、失效
        │   ├── event/                  # 分发、指针、键盘、手势、Web 适配
        │   ├── focus/                  # Div 焦点挂接、状态同步和保持策略
        │   ├── semantics/              # 语义树
        │   ├── text/                   # 排版、字形、绘制、选区参与
        │   └── icon/                   # 图标引擎、缓存与资源
        ├── image/                      # 图片渲染、加载、条件导入、选区参与
        ├── stack/
        │   ├── stack.dart              # Stack 组件和私有分文件声明
        │   ├── positioned.dart         # 绝对定位、填充、相对偏移和层级声明
        │   └── render/
        │       ├── stack.dart          # 布局、裁剪、绘制、命中和语义
        │       ├── parent_data.dart    # 子项的定位数据与百分比解析
        │       └── layer_order.dart    # 绘制顺序和增量排序缓存
        ├── progress/                   # 进度 API、动画状态和条形 / 圆环绘制
        ├── scroll/
        │   ├── scroll.dart             # 盒、Sliver、组合入口
        │   ├── position.dart
        │   ├── viewport.dart
        │   ├── {box,nested,internal}/  # 视口、链式滚动、拖动中继
        │   ├── sliver/                 # List、Grid、Masonry、回收与范围索引
        │   ├── two_axis/               # 对外提供稳定双轴布局能力
        │   └── refresh/                # Refresher、快照、触发与回弹，默认加载复用 Progress.circle
        ├── popup/                      # 元素与指针锚定、翻转、触发、嵌套关闭及过渡协议
        ├── selection/
        │   ├── core/                   # 会话、参与者、边界、自动滚动、浮层宿主
        │   ├── feedback/               # 全局配置、菜单状态、句柄/镜框协议与定位
        │   ├── docs/                   # DocsSelection、SelectionController
        │   └── box/                    # BoxSelection、BoxSelectable、控制器
        └── editable/
            ├── {view,state}.dart
            ├── document/               # 文档、编辑缓冲、差分
            ├── input/                  # IME、键盘、指针与动作
            ├── rendering/              # 行、内联内容、占位和语义
            ├── selection/              # 编辑器选区后端
            └── caret/                  # 光标几何、闪烁、样式契约
```

```mermaid
flowchart TB
  Div["Div / 文本引擎"] <-->|选区参与与高亮| Sel["Selection core"]
  Scroll["Scroll / Sliver"] --> Div
  Scroll -->|默认刷新器| Progress["Progress"]
  Progress --> Div
  Progress --> Stack
  Scroll <-->|视口、回收、自动滚动| Sel
  Doc["DocsSelection / BoxSelection"] --> Sel
  Edit["Editable"] --> Sel
  Edit --> Scroll
  Edit --> Div
  Page["PageView"] --> Scroll
  Icon["Icon"] --> Div
  Media["Text / Image"] --> Div
  Media --> Sel
  Media -->|Image 占位与错误层| Stack
  Popup["Popup"] --> Stack
  Stack["Stack"] --> Div
  Stack -->|绘制顺序协议| Sel
  Sel -->|选区宿主与反馈层| Stack
  Aux["TouchAction"] --> Div
  Sel --> Hooks["反馈协议与定位"]
```

图中双向线是当前同包协作关系，不是允许互相依赖的两个 package。先保持文本参与、绘制通知和虚拟条目生命周期不变。以后若要减少内部回路，优先拆出窄协议，不把实现上移。

**为什么不只留 Div、Scroll、Selection？**

- `Editable` 使用 `CascadeTick`、`TwoAxisScroll`、`SelectionHost`、`SelectionSession` 和渲染几何；`Input` 则继承 `Editable` / `EditableState` 并叠加表单和值绑定。将边界切在这两者之间，避免暴露内核会话。
- `ElRenderImage` 实现选区参与和事件宿主；`PageView` 直接使用拖动中继与视口。留在 Core 比对外公开这组私有实现更稳妥。图片缓存策略可替换，但本轮不重写。
- `Image`、`Popup` 和 `Selection` 都使用内核的 `Stack`，由 `cores.dart` 仅导出 `Stack` 和 `Positioned`。过滤入口隐藏 Flutter 同名组件，`widgets.dart` 通过内核入口转导。
- `Icon` 与 Div 行内排版互相协作；`TouchAction` 依赖事件分发和 RenderDiv。工具条的按钮测量由 Material 工具条内部完成。
- `Preview` 目前使用公开的 Div、Transform 和 Stack 即可组合；不因需要手势就进 Core。`Progress` 是默认刷新器与平台刷新器共用的绘制能力，由 Core 实现，Base 兼容转导。

## 2. base_widgets：无品牌、可独立使用的基础组件

```text
packages/core_widgets/lib/
├── base_widgets.dart
└── src/base_widgets/
    ├── foundation/
    │   ├── models/{label,option}.dart
    │   └── toggle.dart                 # 复用的布尔值状态，内部
    ├── basic/
    │   ├── button.dart                 # 无样式按钮、键盘激活和语义
    │   ├── card.dart                   # 无样式卡片，保留子组件的语义节点
    │   ├── {badge,divider,group_box,loading,skeleton,watermark}.dart
    │   └── tag/
    ├── forms/
    │   ├── form/                       # Form、FormItem、规则、字段桥接
    │   ├── input/                      # Input、InputNumber、Editable 适配
    │   ├── {button_group,checkbox,radio,slider}/
    │   ├── switch.dart
    │   ├── select/
    │   └── picker/                     # Picker、PickerField、日期/时间与会话
    ├── overlays/
    │   ├── popup_bubble.dart           # 气泡轮廓、箭头与阴影
    │   ├── overlay_transition.dart     # 提示服务的动画登记与退场
    │   ├── menu/                       # Menu、MenuItem、局部快捷键分发、子菜单及行插槽
    │   ├── {context_menu,dropdown,notice,popup_menu,tooltip}.dart
    │   ├── {dialog,drawer,menu_bar}/
    │   └── modal_barrier.dart          # 对话框和抽屉复用的内部遮罩
    ├── navigation/
    │   ├── scaffold.dart
    │   ├── layout/                     # AppBar、BottomTabBar
    │   └── tabs/
    └── data/
        ├── list_tile/                  # ListTile、ListGroup
        ├── table/                      # 列、单元格、排序、缓存与双轴视口
        ├── tree/                       # 节点、展开、宽度和控制器
        └── preview.dart                # 内容预览、缩放和平移
```

```mermaid
flowchart BT
  Menu["Menu / MenuItem"] --> Popup["Core.Popup"]
  Menu --> Shortcut["Core.Shortcut"]
  Popup --> Shortcut
  Edit --> Shortcut
  Selection["Core.Selection"] --> Shortcut
  Context["ContextMenu / PopupMenu / MenuBar"] --> Menu
  Context --> Popup
  Overlay["Dropdown / Tooltip / Select"] --> Popup
  Field["Input / InputNumber"] --> Edit["Core.Editable"]
  Field --> Form["Form / FormItem"]
  Controls["Checkbox / Radio / Switch / Slider / Picker"] --> Value["Core.ModelValue"]
  Form --> Value
  Data["Table / Tree"] --> Axes["Core 双轴滚动"]
  Menu --> Primitive["Divider 等基础能力（按需）"]
  Navigation["导航、对话框、抽屉"] --> Primitive
  Popup --> Core["Core 视图、事件、选区边界"]
  Primitive --> Core
```

本图表示主要依赖方向，不要求同一组组件全部互相导入。例如普通 Button 不得导入 Form、Popup 或 Menu；Popup 不知道 Menu 的存在。复用行为用明确的实例参数和局部协议，不为每个控件建立全局配置。

| 组件族 | Base 必须保留 | Material 通过哪些入口定制 |
| --- | --- | --- |
| Button、Card、Divider | 约束、事件、禁用、语义和子内容 | `style`、内容、显式颜色、装饰；Card 不再写品牌背景 Token |
| Form、Input、分组 | 表单注册、校验、受控值、焦点与编辑同步 | 标签、错误、辅助区、边框、状态 Builder |
| PopupBubble | 按 Core.Popup 的定位结果绘制面板与箭头 | 圆角、颜色、箭头、阴影 |
| Menu、ContextMenu | 桌面键盘与子菜单、触屏滑选、命令分发、禁用和快捷键 | `style`、`itemBuilder`、`itemStyleBuilder`、返回/子菜单图标、过渡；传到子菜单 |
| Dropdown、Tooltip、Drawer、Dialog | 触发策略、遮罩、关闭、导航、可达性 | 内容、图标、颜色、尺寸、动画；删除对全局过渡预设的隐式依赖 |
| Table、Tree、Select、Tag、导航栏 | 布局、排序、展开、选择、关闭和导航 | 排序、展开、选中、清除、返回等插槽；无图标时保留可操作目标与语义 |
| Loading、Skeleton | 动画时钟、布局和中性绘制 | 颜色、形状、尺寸、速度；不读取 `ThemeType.primary` |

## 3. material2_ui：面向用户的成品层

```text
packages/material2_ui/lib/
├── material2_ui.dart
└── src/
    ├── app/
    │   ├── setup.dart                  # 显式安装选区协议，不靠 import 副作用
    │   └── root.dart                   # 可选应用外壳、根 Style、环境桥接
    ├── theme/
    │   ├── {tokens,colors,typography,motion}.dart
    │   ├── {theme,variants,density}.dart
    │   └── icons/                      # 品牌图标映射和资源
    ├── components/
    │   ├── basic/                 # Button、Card、Tag 等成品
    │   ├── forms/                      # Form、Input、选择与校验外观
    │   ├── overlays/                   # 通用 Popup、Menu、ContextMenu、Dialog 等外观
    │   ├── navigation/                 # Scaffold、AppBar、Tabs 等
    │   └── data/                       # Table、Tree、Preview 等
    ├── selection/
    │   ├── context_menu.dart           # 选区右键菜单；复用成品菜单内容
    │   ├── floating_toolbar/           # 工具条、测量、收纳、更多面板、动画
    │   ├── handles/                    # 句柄样式、画笔、独立 SelectionHandle
    │   ├── magnifier/                  # 镜框、RawMagnifier、独立 Magnifier
    │   └── commands/                   # 文案、快捷键、分享、链接、系统文本处理
    ├── scroll/refresh/                 # AndroidRefresher、IosRefresher 与默认选择
    └── platform/                       # 条件导入、平台服务、可选能力降级
```

```mermaid
flowchart LR
  Setup["显式安装"] --> Hooks["Core.SelectionGlobalConfig"]
  Setup --> Right["选区右键菜单"]
  Setup --> Floating["选区浮动工具条"]
  Setup --> Lens["镜框与句柄实现"]
  Right --> Cmd["选区命令适配"]
  Floating --> Cmd
  Cmd --> System["分享、链接、ProcessText"]
  Right --> UIMenu["Material 通用菜单外观"]
  Floating --> UIMenu
  UIMenu --> Base["Base.Menu"]
  Base --> Popup["Core.Popup"]
  Components["Material 成品控件"] --> Atoms["Base 基础组件"]
  Refresh["Android 刷新器"] --> Progress["Core.Progress"]
  Lens --> Contract["Core 的几何和绘制契约"]
```

`components/overlays/context_menu` 是通用右键菜单。`selection/context_menu.dart` 只做选区动作和外观适配，不重复注册右键手势。Material 可以独立决定局部主题如何解析，但传给 Base 的必须是实例参数。不得从 Base 回查最上层主题对象。

## 4. 基线源码迁移总表

以下按 `git ls-files` 下的 Dart 文件分组，含生成文件。`K/` = `packages/core_widgets/lib/`（204 个），`R/` = 仓库根 `lib/`（131 个）。目录行覆盖全部后代，单文件行只覆盖该文件；共 **335 个**，不计两个 Calculator 模板入口。数字用于核对源文件是否遗漏，不要求目的文件数量不变。

| 当前路径 | 数量 | 目标 / 操作 |
| --- | ---: | --- |
| `K/cores.dart` | 1 | Core 内核入口；独立组件由 `widgets.dart` 导出 |
| `K/flutter_widgets.dart` | 1 | Core 保留，统一修正旧 `official_widgets.dart` 引用 |
| `K/src/extensions/` | 4 | Core；`color.dart` 的 el_dart 直接依赖要声明或移除 |
| `K/src/base/context_menu.dart` | 1 | Base overlays/context_menu；移出预设查找与品牌动画 |
| `K/src/base/divider.dart` | 1 | Base basic/divider；替换 Token 默认色 |
| `K/src/base/model_value.dart` | 1 | Core widgets/model_value.dart；和表单、输入共用 |
| `K/src/base/text.dart` | 1 | Core widgets/text.dart；保留文本引擎适配 |
| `K/src/base/touch_action.dart` | 1 | Core widgets/touch_action.dart；公开必要的 Scope |
| `K/src/cores/div/` | 79 | Core 原位；保持代码生成、事件、文本与选区协作 |
| `K/src/cores/floating_toolbar/` | 1 | Material selection/floating_toolbar；拆掉对私有菜单外观的 import |
| `K/src/cores/form/` | 5 | Base forms/form |
| `K/src/cores/icon/` | 3 | Core widgets/icon.dart 合并 Icon 与私有加载器；`platform_icon.dart` 拆出 part 到 Material theme/icons |
| `K/src/cores/magnifier/` | 2 | Core 留抽象尺寸与 build；独立组件、平台工厂及画笔进 Material |
| `K/src/cores/menu/` | 16 | Base overlays/menu；`appearance/` 按行为/视觉拆分，品牌部分进 Material |
| `K/src/cores/popup/` | 16 | Core popup；气泡与提示服务过渡归 Base overlays，品牌默认动效归 Material |
| `K/src/cores/progress/` | 1 | Core；拆分组件声明、状态和绘制，由 Base 转导 |
| `K/src/cores/scroll/` | 30 | Core 原位；refresh/android.dart、ios.dart 上移 Material，双轴能力收口 |
| `K/src/cores/selection/` | 35 | Core 原位；拆出菜单、绘制契约与品牌命令，见[协议](selection.md) |
| `K/src/cores/selection_handle/` | 2 | Core 留方向、规格和抽象样式；独立组件及绘制进 Material |
| `K/src/cores/stack/` | 3 | Core 原位 |
| 原根 UI 聚合入口 | 1 | 重新按包所有权导出；应用入口迁到 Material |
| `R/base_widgets.dart` | 1 | 并入 Base 公开面；有外部依赖时保留同包过渡入口 |
| `R/src/commons/platform.dart` | 1 | Core foundation；平台分组不绑定皮肤 |
| `R/src/commons/models/` | 2 | Base foundation/models；LabelModel、Option |
| `R/src/components/` | 3 | 取消 Components/ComponentProvider；ThemeType、LevelType、ComponentVariant、Tokens 与颜色表移入 Material |
| `R/src/cores/index.dart` | 1 | 用各包白名单替代，不照抄旧聚合出口 |
| `R/src/cores/base/` | 2 | Base basic/button.dart、basic/card.dart |
| `R/src/cores/editable/` | 26 | Core cores/editable；整个库及各 part、生成文件一起迁 |
| `R/src/cores/image/` | 7 | Core cores/image；保留 IO/stub 条件分支 |
| `R/src/cores/layout/` | 1 | Base navigation/scaffold |
| `R/src/cores/page_view/` | 1 | Core widgets/page_view.dart |
| `R/src/cores/preview/` | 1 | Base data/preview |
| `R/src/extensions/` | 1 | Core extensions/style；显式按压和加载动效，Base 兼容转导 |
| `R/src/utils/` | 1 | Core foundation/haptics |
| `R/src/widgets/` | 6 | 移除通用尺寸构建器；Badge、LoadingWidget、Skeleton、Watermark 进 Base；index 按包重组 |
| `R/src/base_widgets/button_group/` | 2 | Base forms/button_group |
| `R/src/base_widgets/checkbox/` | 3 | Base forms/checkbox，含 CheckboxGroup |
| `R/src/base_widgets/dialog/` | 2 | Base overlays/dialog，含 actions |
| `R/src/base_widgets/drawer/` | 5 | Base overlays/drawer，含交互和路由 |
| `R/src/base_widgets/dropdown.dart` | 1 | Base overlays/dropdown |
| `R/src/base_widgets/group_box.dart` | 1 | Base basic/group_box |
| `R/src/base_widgets/input/` | 4 | Base forms/input，含数字输入 |
| `R/src/base_widgets/layout/` | 3 | Base navigation/app_bar、bottom_tab_bar；先处理共享 part |
| `R/src/base_widgets/list_tile/` | 3 | Base data/list_tile，含分组 |
| `R/src/base_widgets/menu_bar/` | 2 | Base overlays/menu_bar，含键盘导航 |
| `R/src/base_widgets/modal/` | 1 | Base overlays/modal_barrier.dart，内部遮罩 |
| `R/src/base_widgets/notice/` | 1 | Base overlays/notice |
| `R/src/base_widgets/picker/` | 5 | Base forms/picker |
| `R/src/base_widgets/popup_menu.dart` | 1 | Base overlays/popup_menu |
| `R/src/base_widgets/radio/` | 3 | Base forms/radio，含 RadioGroup |
| `R/src/base_widgets/select/` | 3 | Base forms/select，含面板与状态 |
| `R/src/base_widgets/slider/` | 6 | Base forms/slider，区分交互与皮肤 |
| `R/src/base_widgets/switch.dart` | 1 | Base forms/switch |
| `R/src/base_widgets/table/` | 14 | Base data/table；存储依赖和生成代码随库迁移 |
| `R/src/base_widgets/tabs/` | 2 | Base navigation/tabs |
| `R/src/base_widgets/tag/` | 3 | Base basic/tag，含 TagGroup |
| `R/src/base_widgets/toggle.dart` | 1 | Base foundation/toggle，内部状态复用 |
| `R/src/base_widgets/tooltip.dart` | 1 | Base overlays/tooltip |
| `R/src/base_widgets/tree/` | 8 | Base data/tree；使用稳定双轴入口 |

非 Dart 资产同样跟随所有者：模块 README、选区 CONTRACT、编辑器调查报告和生成配置随对应实现移动；历史方案保留其历史语境。`example/assets`、平台工程和演示专用桌面壳不移入公共包。
