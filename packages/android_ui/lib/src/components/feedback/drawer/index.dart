import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Drawer, DrawerScrollMode;

import '../../../commons/contrast.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 四向抽屉。路由、返回值、弹簧与嵌套滚动交接复用基础 [Drawer]。
abstract final class AndroidDrawer {
  /// 默认从右侧打开；左右面板宽度不超过 340（M3 为 360） 并给页面保留 56 像素，上下面板默认高 90%。
  /// `Navigator.pop(context, result)` 交付结果；遮罩或拖动关闭返回 null。
  /// [dismissible] 为 false 时，遮罩、返回键和拖动均不能关闭，显式 pop 仍然有效。
  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    AxisDirection placement = .right,
    Style? style,
    bool dismissible = true,
    DrawerScrollMode nestedScrollMode = .locked,
    Color? modalColor,
    bool ignoreModalPointer = false,
  }) => Drawer.show<T>(
    context,
    child: child,
    placement: placement,
    style: styleFor(context, placement, style: style, modalColor: modalColor),
    dismissible: dismissible,
    nestedScrollMode: nestedScrollMode,
    modalColor: modalColor ?? _scrim(context),
    ignoreModalPointer: ignoreModalPointer,
  );

  /// 按默认遮罩、打开位置的主题和可用空间计算面板外观，实例 [style] 优先。
  static Style styleFor(BuildContext context, AxisDirection placement, {Style? style, Color? modalColor}) =>
      context.useM3
      ? _M3Drawer.styleFor(context, placement, style, modalColor ?? _scrim(context))
      : _DrawerSkin.styleFor(context, placement, style: style, modalColor: modalColor ?? _scrim(context));

  static Color _scrim(BuildContext context) => .new(context.useM3 ? 0x52000000 : 0x99000000);
}
