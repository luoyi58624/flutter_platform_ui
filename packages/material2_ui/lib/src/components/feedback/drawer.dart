import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Drawer, DrawerScrollMode;

import '../../commons/contrast.dart';
import '../../commons/shadow.dart';

/// Material 2 四向抽屉。路由、返回值、弹簧与嵌套滚动交接复用基础 [Drawer]。
abstract final class M2Drawer {
  /// 默认从右侧打开；左右面板宽度不超过 340 并给页面保留 56 像素，上下面板默认高 90%。
  /// `Navigator.pop(context, result)` 交付结果；遮罩或拖动关闭返回 null。
  /// [dismissible] 为 false 时，遮罩、返回键和拖动均不能关闭，显式 pop 仍然有效。
  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    AxisDirection placement = .right,
    Style? style,
    bool dismissible = true,
    DrawerScrollMode nestedScrollMode = .locked,
    Color modalColor = const Color(0x99000000),
    bool ignoreModalPointer = false,
  }) => Drawer.show<T>(
    context,
    child: child,
    placement: placement,
    style: styleFor(context, placement, style: style, modalColor: modalColor),
    dismissible: dismissible,
    nestedScrollMode: nestedScrollMode,
    modalColor: modalColor,
    ignoreModalPointer: ignoreModalPointer,
  );

  /// 按默认遮罩、打开位置的主题和可用空间计算面板外观，实例 [style] 优先。
  static Style styleFor(
    BuildContext context,
    AxisDirection placement, {
    Style? style,
    Color modalColor = const .new(0x99000000),
  }) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.drawer, style)?.resolveEnvironment(context);
    final bg = local?.bgColor ?? vars.cardColor;
    final background = Color.alphaBlend(bg, Color.alphaBlend(modalColor, vars.currentBgColor));
    final ink = local?.color ?? (M2Contrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white);
    final side = placement == .left || placement == .right;
    final media = MediaQuery.of(context);
    final width = (media.size.width - media.viewInsets.horizontal - 56).clamp(0.0, 340.0);
    return Style(
      width: side ? width : '100%',
      height: side ? '100%' : '90%',
      maxWidth: side ? null : 640,
      bgColor: bg,
      color: ink,
      iconColor: ink,
      clipBehavior: .antiAlias,
      boxShadow: M2Shadow.drawer,
      vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
    ).merge(local);
  }
}
