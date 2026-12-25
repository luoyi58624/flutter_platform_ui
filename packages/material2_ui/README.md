# material2_ui

应用使用单一入口 `package:material2_ui/material2_ui.dart`。导入包不产生注册副作用。[完整示例](../../example/lib/main.dart)。

```dart
import 'package:material2_ui/material2_ui.dart';

void main() {
  Material2Ui.install();
  runApp(WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => Material2Root(
      child: Center(child: Button(onTap: (_) {}, child: '保存')),
    ),
  ));
}
```

- `Material2Root` 用普通 Div 提供基础色和局部变量，支持 `theme` 与 `style`，不会注册组件。
- Button、Card、Input、ContextMenu、PopupMenu、Dropdown、Scroll 复用下层行为并设置默认值。Form、Popup、Menu 和其他不需要第二套状态机的控件从基础包按名称转导。直接使用 Menu 时可指定 `MaterialMenuStyle.resolve()`。
- `Material2Ui.install()` 只填尚未设置的四项选区实现。安装后可置空个别回调；重复安装不会覆盖。`uninstall()` 仅移除仍由本包提供的默认实现。
- `MaterialSelectionMenus.items(context, state)` 提供标准命令，`toolbarWith(state, builder: ...)` 保留工具条本地化、系统动作和定位。也可以直接返回自己的 Widget，见[选区协议](../core_widgets/lib/src/cores/selection/README.md#定制文档与编辑器的选区浮层)。
- `MaterialSelectionHandleStyle.android/ios` 与 `MaterialMagnifierStyle.android/ios` 提供平台外观。`Scroll` 的显式刷新器优先于平台默认值。

系统分享、打开外部链接和 Android 文本处理只在本层发起；可用性取决于目标平台与宿主插件。
