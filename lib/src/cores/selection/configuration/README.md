# 选区行为与附属控件

`ElSelectionBehavior` 提供默认行为，`ElSelectionConfiguration` 为子树注入自定义行为。未注入时使用默认实现；注入后使用最近的行为对象，其构建函数返回 `null` 时直接关闭对应控件。

| 位置 | 职责 |
| --- | --- |
| `index.dart` | 行为 API、配置作用域、默认平台分派和共用几何辅助方法 |
| `binding/` | 通用机制：挂载接线、定位、进退场、跟随、热区和动作生命周期 |
| `default/` | 默认控件绘制及内部交互，平台源码分为 `android/` 和 `ios/` |
| `../core/` | 文档与编辑器共用的选区会话、手势、滚动和宿主协议 |

`binding` 负责选区附属层的挂载、定位和跟随，`default` 负责控件本体及其内部交互。默认控件不修改选区或挂载选区附属层；Android 工具条可管理自身的「更多」面板与按钮滑选。

## 默认控件

| 入口 | 默认实现 |
| --- | --- |
| `buildHandle` | 共用光标水滴，Android 方向句柄、iOS 圆头细杆句柄及对应锚点和热区 |
| `buildMagnifier` | Android 胶囊与 iOS 椭圆放大镜 |
| `buildToolbar` | 原样传入 `ElFloatingToolbar(items: items)`，由预设绘制工具条 |
| `buildContextMenu` | 移动端沿用平台工具条；桌面直接展示选区动作，支持键盘导航，自定义行为仍可覆写 |

句柄与放大镜保留在各自平台目录。工具栏和桌面右键菜单直接使用 `ContextMenuButtonItem`，`onPressed` 为空表示禁用。预设可通过 `ElFloatingToolbar.labelOf` 和 `iconOf` 读取本地化文案和系统图标。

Android 更多面板保留展开、收起、滑选、取消、滚动竞争、边缘自动滚动和系统动作图标。按钮不获取编辑焦点；宿主保留已有自定义菜单的关闭、焦点和动作有效性处理。

## 右键菜单与焦点

选区会话判定右键命中并生成可用动作，宿主通过手动触发的 `ElContextMenu` 打开菜单。菜单与正文共享点击区域。菜单持有键盘焦点期间，正文保留选区高亮但不接收输入。Esc 关闭菜单并恢复原焦点。自定义外观只需调用传入的动作，宿主统一处理动作有效性与关闭。

## 默认放大镜

放大镜与句柄本身不使用文案，也不依赖国际化。

- Android 使用 100 × 48 的胶囊镜框、1.25 倍采样，横向直接跟手，纵向用 100 毫秒缓动。
- iOS 使用 80 × 47.5 的椭圆镜框，进退场 150 毫秒，两轴跟随 45 毫秒，保留入场位移和离开行带的隐藏规则。
- 安全区、键盘避让和采样坐标换算由 `createMagnifier` 统一处理。

## 操作文案

显式 `ContextMenuButtonItem.label` 和系统原生动作标签优先，标准编辑动作复用 Flutter 的 `WidgetsLocalizations`，不依赖 El 的国际化服务或组件包。没有安装资源时使用 SDK 自带的英文默认值；非英语资源由应用按 Flutter 常规方式注册 `GlobalWidgetsLocalizations.delegate`。

「更多」使用三点图形、隐藏动作的本地化标签和展开语义；打开链接的默认标签为选中链接的域名。自定义行为可以自行提供其他文案与外观。

## 自定义

从 `package:el_flutter/views.dart` 导入配置与行为类型，继承 `ElSelectionBehavior` 并覆写所需构建函数，通过 `ElSelectionConfiguration(behavior: ..., child: ...)` 注入。未覆写的方法沿用默认行为；覆写后返回 `null` 会关闭对应控件，不会再回退到默认绘制。

局部关闭可使用 `ElSelectionConfiguration.of(context).copyWith(magnifier: false)`；重新设为 `true` 会恢复原行为的实现，包括用户注入的实现。

`copyWith` 同样支持 `handles`、`toolbar` 和 `contextMenu`。实际显隐仍由平台、会话状态、宿主开关和非空构建结果共同决定。
