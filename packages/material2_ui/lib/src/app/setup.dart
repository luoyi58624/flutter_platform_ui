import 'package:core_widgets/core_widgets.dart';

import '../selection/handles/index.dart';
import '../selection/magnifier/index.dart';
import '../selection/menus.dart';

/// 可选的 Material 2 应用初始化入口。导入库没有副作用。
abstract final class Material2Ui {
  static bool _installed = false;

  /// 在 runApp 前调用一次。保留已提供的实现，安装后可单独关闭某个扩展点。
  static void install() {
    if (_installed) return;
    _installed = true;
    SelectionGlobalConfig.contextMenuBuilder ??= MaterialSelectionMenus.contextMenu;
    SelectionGlobalConfig.floatingToolbarBuilder ??= MaterialSelectionMenus.toolbar;
    SelectionGlobalConfig.handleStyleResolver ??= _handle;
    SelectionGlobalConfig.magnifierStyleResolver ??= _lens;
  }

  static SelectionHandleStyle? _handle(BuildContext context) => SelectionHandle.defaultStyle;
  static MagnifierStyle? _lens(BuildContext context) => Magnifier.defaultStyle;

  /// 移除本包仍持有的默认值，不清空应用自行设置的回调。
  static void uninstall() {
    if (!_installed) return;
    if (SelectionGlobalConfig.contextMenuBuilder == MaterialSelectionMenus.contextMenu) {
      SelectionGlobalConfig.contextMenuBuilder = null;
    }
    if (SelectionGlobalConfig.floatingToolbarBuilder == MaterialSelectionMenus.toolbar) {
      SelectionGlobalConfig.floatingToolbarBuilder = null;
    }
    if (SelectionGlobalConfig.handleStyleResolver == _handle) SelectionGlobalConfig.handleStyleResolver = null;
    if (SelectionGlobalConfig.magnifierStyleResolver == _lens) SelectionGlobalConfig.magnifierStyleResolver = null;
    _installed = false;
  }
}
