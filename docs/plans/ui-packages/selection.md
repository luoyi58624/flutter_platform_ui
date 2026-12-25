# 选区：全局协议、浮层与成品外观

[架构总览](README.md) · [模块归属](modules.md) · [迁移顺序](migration.md)

> **历史方案**：下文记录拆包时的静态配置设计。现在用 `ComponentProvider` 按子树提供选区反馈，见[当前选区 API](../../../packages/core_widgets/lib/src/cores/selection/README.md)。

## 1. 只共享能力，不共享菜单组件

`DocsSelection` 与 `Editable` 都会走 `SelectionHost`，编辑器还存在直接建立宿主的路径。因此全局入口属于选区公共层，不挂在某一个 Widget 上。`BoxSelection` 继续只做对象框选，不自动获得文本菜单。

```mermaid
flowchart TD
  Docs["DocsSelection"] --> Host["SelectionHost（内部）"]
  Edit["Editable"] --> Host
  Host --> Session["SelectionSession / 后端与权限"]
  Host --> Portal["同一浮层作用域：主题、点击组、定位、可见性"]
  Host --> State["每次打开独立的 SelectionMenuState"]
  Portal --> Hooks["SelectionGlobalConfig"]
  State --> Hooks
  Hooks -.->|调用| Right["Material 选区右键菜单"]
  Hooks -.->|调用| Bar["Material 浮动工具条"]
  Hooks -.->|调用| Handle["Material 句柄绘制"]
  Hooks -.->|调用| Lens["Material 镜框绘制"]
  Right --> Menu["Base.Menu 等基础组件"]
  Bar --> Menu
```

图中虚线表示执行回调，不是 Dart import。Core 可以在没有 Base、Material、Provider 的情况下编译、挂载、选中、滚动和复制。视觉反馈没有实现时不创建相应节点。Bare Core 的移动端不会凭空出现工具条，完整体验由成品入口安装。

## 2. 静态 API

文件：`packages/core_widgets/lib/src/cores/selection/feedback/`。仅在 `selection/index.dart` 和包主入口公开必要契约。下列代码表达目标接口，不是本次实现。

```dart
/// 构建本次选区菜单；可返回任意 Widget。
typedef SelectionMenuBuilder = Widget Function(
  BuildContext context,
  SelectionMenuState state,
);

/// 文档和编辑器共享的视觉扩展点。应用启动前设置。
abstract final class SelectionGlobalConfig {
  /// 右键等上下文请求。
  static SelectionMenuBuilder? contextMenuBuilder;

  /// 移动端浮动工具条。
  static SelectionMenuBuilder? floatingToolbarBuilder;

  /// 解析句柄形状、尺寸和锚点。
  static SelectionHandleStyle? Function(BuildContext context)?
      handleStyleResolver;

  /// 解析镜框尺寸和采样样式。
  static MagnifierStyle? Function(BuildContext context)?
      magnifierStyleResolver;

  /// 清空四个扩展点，用于测试隔离或显式卸载。
  static void reset() {
    contextMenuBuilder = null;
    floatingToolbarBuilder = null;
    handleStyleResolver = null;
    magnifierStyleResolver = null;
  }
}
```

**四项默认均为 null。** 这与“Core 直接使用 Android/iOS 平台默认样式”的早期设想不同：既然成品归最上层，Core 不能再通过工厂引用具体实现。Resolver 为 null、返回 null 或实例开关为 false，均表示对应反馈关闭。句柄还可按方向通过 `build` 返回 null。

| 文件 | 归属与约束 |
| --- | --- |
| `feedback/global_config.dart` | 静态入口，仅持有构建器或解析器；不存 State、BuildContext、会话或激活菜单 |
| `feedback/menu_state.dart` | 公开只读能力和受保护的操作方法，私有实现基于现有 `_Commands`，不公开 RenderObject |
| `feedback/handle_style.dart` | `SelectionHandleDirection`、`SelectionHandleSpec`、抽象 `SelectionHandleStyle`；不保留指向具体画笔的工厂 |
| `feedback/magnifier_style.dart` | 抽象 `MagnifierStyle`，只要求 size 和 build；不依赖独立 Magnifier Widget |
| `feedback/positioned.dart` | 可选的 `SelectionMenuPositioned`，复用现有跟随和边界算法；为自定义面板保留绕过默认定位的能力 |
| `core/host.dart`、`core/overlay.dart` | 生命周期、监听、坐标、热区、缓存与动作有效性。`part` 不能直接跨库移动；先界定共享状态和私有实现，再拆文件 |

## 3. 菜单状态应当有多大？

```dart
/// 这次菜单由哪种交互触发。
enum SelectionMenuType { contextMenu, floatingToolbar }

/// 一次展示的能力门面。外部只调用 API，不持有编辑器或选区控制器。
abstract interface class SelectionMenuState {
  SelectionMenuType get type;
  bool get isActive;
  bool get hasSelection;
  String? get selectedText;

  bool get supportsCut;
  bool get supportsPaste;
  bool get canCopy;
  bool get canCut;
  bool get canPaste;
  bool get canSelectAll;
  bool get canReplace;

  void copy();
  void cut();
  void paste();
  void selectAll();
  void replace(String text);
  void clearSelection();
  void close();

  /// 在自定义布局需要时才订阅锚点、视口与句柄避让高度。
  ValueListenable<SelectionMenuGeometry> get geometry;
}
```

- 能力来自现有 `SelectionActions` 与绑定后端。`supportsCut` 表示宿主有此类命令，`canCut` 表示当前可执行；只读文档可不显示，编辑器可显示禁用项。`canPaste` 表示能力与权限，不宣称已读取到有效剪贴板内容。
- `hasSelection` 用真实范围判断，不用 `selectedText?.isNotEmpty`。图片可能有选区却只有空替代文本；受保护内容或不支持纯文本替换的范围不得泄漏文本或开放替换。
- `close()` 只请求关闭本次菜单；`clearSelection()` 是单独操作，不能简单映射成任意后端的 `dismiss`。标准命令沿用文档/编辑器和触发方式的差异：例如全选可继续显示工具条，移动文档复制与桌面复制不强制同一清选策略。
- 不公开 `SelectionSession`、`SelectionActions` 原始闭包、`ComponentProvider`、`PopupState`、`MenuItem`、`Shortcut`。命令执行前重新校验当前绑定、范围版本、能力与展示身份。异步返回后即使调用方忘记判断，失效操作仍安全忽略。
- `SelectionMenuGeometry` 是不可变值，包含全局逻辑坐标的 `Rect anchor`、`Rect viewport` 和逻辑像素 `double handleHeight`。右键是零面积点击矩形，工具条是选区参考矩形。默认定位结果 `isAbove` 必须测量后才知道，由定位组件传给内容，不冒充初始状态。

## 4. 展示模型：只挂载一次，也能自由布局

选择 **Core 管理展示时机和宿主，外层决定返回的 Widget 与布局**。Builder 在已经挂载的、有界的浮层区域内构建；它不是 `showMenu()` 之类的一次性事件，重建不能再次插入 Overlay、push 路由或启动系统查询。

```dart
// Material 内部示意：右键和工具条使用同一回调签名。
SelectionGlobalConfig.contextMenuBuilder = (context, state) {
  return SelectionMenuPositioned(
    state: state,
    builder: (context, placement) => Menu(
      style: MaterialMenuStyle.resolve(),
      items: MaterialSelectionMenus.items(context, state),
      onClose: state.close,
    ),
  );
};

SelectionGlobalConfig.floatingToolbarBuilder = (context, state) {
  return SelectionMenuPositioned(
    state: state,
    builder: (context, placement) => FloatingToolbar(
      items: MaterialSelectionMenus.items(context, state),
      isAbove: placement.isAbove,
    ),
  );
};
```

`SelectionContextMenu`、`FloatingToolbar` 是目标品牌组件示意。自定义实现可直接返回底部操作面板、翻译卡片等，不使用 `SelectionMenuPositioned`。不要把整个全屏区域纳入正文点击组，只有实际可交互内容属于该组；空白处按菜单策略允许正文点击或执行关闭，不留透明热区。若更多菜单使用 Core.Popup，新子层须继承点击组、主题和关闭关系，不能抢走编辑器焦点。

| 内核负责 | 顶层负责 |
| --- | --- |
| 判定右键是否接管、菜单请求序号、来源、范围权限、会话失效 | 标准命令转成 MenuItem、快捷键提示、禁用项是否显示、图标和本地化 |
| OverlayPortal、无 Overlay 的局部回退、起手根主题捕获、TapRegion、焦点和返回键 | 面板形态、菜单行、动效、浮动工具条宽度测量、收纳与“更多”面板 |
| 端点、指针坐标、裁剪/缩放跟随、键盘安全区、离屏锚点、句柄避让 | 使用内置定位或自定义布局；适配上方/下方展开方向 |
| 句柄拖动、命中热区、RTL 方向、遮挡、光标和选区联动 | 提供 `(child, size, anchor)`，视觉图形不重复注册拖动手势 |
| 镜框位置、采样偏移、行几何、跟随与遮挡关系 | 提供 size、镜片形状、倍率、描边、阴影和采样内容 |
| 编辑/复制权限和会话校验 | 网址打开、分享、Android ProcessText、平台图标查询及无插件降级 |

选区右键面板优先直接复用 Base.Menu 的内容能力，不再用通用 ContextMenu 包住正文，也不需要向 Core 提供 `contextMenuTransitionBuilder`。顶层过渡若需要退场保留，使用宿主的受控可见性/退场完成机制；逻辑关闭时立刻失效命令并禁用命中，退场结束再卸载。先以现有退场测试验证需求，不在初版引入任意 Popup 控制器。

## 5. 状态、缓存和安装约定

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Active: 允许展示且实现存在
  Active --> Active: 仅位置变化，复用本轮状态
  Active --> Retiring: 关闭、失焦、范围或来源失效
  Retiring --> Idle: 退场完成或立即卸载
  Retiring --> Active: 新请求，创建新身份
  Active --> Idle: 宿主销毁，立刻释放
```

1. 保留 `SelectionMenuRequest.id`、来源、绑定身份、版本和 opening 序号。即使两次右键位于同一点也必须是两次展示；旧回调不能关掉新菜单。保持编辑器 `onContextMenuChanged` 的开关通知一一对应。
2. 仅位置变化更新投影或几何监听，不重新构建正文和稳定句柄。手柄缓存至少比较样式、方向、颜色、行高和设备；镜框缓存比较样式、偏移和透明度。依赖变化或来源变化及时失效，不再比较 `Components` 实例。Resolver 优先返回稳定对象，禁止在拖动每帧执行异步查询。
3. 解析条件是宿主允许、实例开关、平台/原生策略和已安装实现的交集。无右键实现时，按下和抬起两阶段都不得吞掉外部菜单或浏览器原生操作；不能只让 Builder 返回空 Widget。句柄移除要终止在途拖动、清除热区并回报正确尺寸。
4. `material2_ui` 提供显式启动入口（`Material2Ui.install()`），在 `runApp` 前统一安装四项默认实现。首次只填未设置项；之后重复调用直接返回，应用在安装后覆写或显式置空。禁止 Widget.build 中反复注册；只做 import 不改变全局状态。测试在 Material 层同时恢复安装标记和四个旧值，Core 的 reset 不反向修改品牌层。
5. 静态字段是同一 isolate 共享的启动配置，不承诺动态替换立即刷新旧宿主。多窗口/多品牌需要差异时，注册一次、根据起手来源上下文解析；子树不得在进入/退出页面时改全局。保留 `showHandles`、`showToolbar`、`showMagnifier`、`contextMenuEnabled` 及编辑器对应开关。
6. 系统扩展查询属于 Material 的有状态菜单：沿用每次打开一次、超时先展示常规命令、迟到结果不挤动当前布局的策略。未开放工具条时不访问插件。不要用关闭后仍有效的菜单 State 执行异步文本替换。

## 6. 迁移前的耦合与拆分依据

| 基线位置（相对于 selection/） | 目标 |
| --- | --- |
| `docs/index.dart`、`core/host.dart` 的 `SelectionFeedback.components` | 保留起手根 context 和局部开关，移除整份组件预设，保留嵌套来源切换 |
| `core/host.dart` 的 `GlobalKey<PopupState>`、`ContextMenu` | 改为请求驱动的选区浮层；同步菜单开关、焦点组、原生菜单和关闭 |
| `core/toolbar.dart` 的 `_Commands`、`labels` | 有效性和安全动作留 Core；菜单项、快捷键、扩展命令进 Material |
| `core/toolbar.dart`、`core/overlay.dart` 引用 `PopupGeometry.viewport` | 选区与 Core.Popup 共享 ViewportBounds 的安全区和键盘计算，翻转状态仅由 Popup 持有 |
| `core/overlay.dart` 直接构造 Magnifier | 根据 style.size 先布局，再用 style.build 构建内容；不依赖具体 Widget |
| `../floating_toolbar/index.dart` 依赖 `MobileActionStyle` | 自有视觉共享常量放 Material；需要的中性菜单能力由 Base 公共入口提供 |

落地时同时更新 `selection/CONTRACT.md`、README 和测试。不得仅按 import 成功判断完成；必须走完[迁移计划中的选区场景](migration.md)。
