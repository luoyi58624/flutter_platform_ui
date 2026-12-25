import '../../../../flutter_widgets.dart' show BuildContext, Widget;
import 'handle_style.dart';
import 'magnifier_style.dart';
import 'menu_state.dart';

/// 构建一轮选区反馈。返回的是浮层中的 Widget，不要在回调中再次打开路由。
typedef SelectionMenuBuilder = Widget Function(BuildContext context, SelectionMenuState state);

/// 文档与编辑器共享的扩展点。建议在 runApp 前设置；静态赋值不主动重建已挂载的子树。
/// 每项均可独立关闭，内核不会自动安装具体 UI。
abstract final class SelectionGlobalConfig {
  /// 右键菜单；为 null 时允许外层自行处理右键。
  static SelectionMenuBuilder? contextMenuBuilder;

  /// 触摸选区工具条。
  static SelectionMenuBuilder? floatingToolbarBuilder;

  /// 在选区来源的环境中解析句柄，返回 null 可隐藏。
  static SelectionHandleStyle? Function(BuildContext context)? handleStyleResolver;

  /// 在选区来源的环境中解析镜框，返回 null 可隐藏。
  static MagnifierStyle? Function(BuildContext context)? magnifierStyleResolver;

  /// 恢复无外观的初始状态，便于测试隔离。
  static void reset() {
    contextMenuBuilder = null;
    floatingToolbarBuilder = null;
    handleStyleResolver = null;
    magnifierStyleResolver = null;
  }
}
