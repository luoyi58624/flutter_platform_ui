import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Drawer, DrawerScrollMode;

import '../../commons/contrast.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

/// 抽屉底色、文字与海拔。尺寸和形状直接使用 Style。
@immutable
class M2DrawerThemeData {
  const M2DrawerThemeData({this.bgColor, this.color, this.elevation})
    : assert(elevation == null || elevation >= 0 && elevation < double.infinity);

  /// 面板底色，默认使用卡片色。
  final Color? bgColor;

  /// 面板前景色，默认按合成后的底色选择黑色或白色。
  final Color? color;

  /// 投影海拔，默认 16；设为 0 明确移除投影。
  final double? elevation;

  /// 局部主题只覆盖非空字段。
  M2DrawerThemeData merge(M2DrawerThemeData? other) => other == null
      ? this
      : M2DrawerThemeData(
          bgColor: other.bgColor ?? bgColor,
          color: other.color ?? color,
          elevation: other.elevation ?? elevation,
        );
}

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
    M2DrawerThemeData? themeData,
    bool dismissible = true,
    DrawerScrollMode nestedScrollMode = .locked,
    Color modalColor = const Color(0x99000000),
    bool ignoreModalPointer = false,
  }) => Drawer.show<T>(
    context,
    child: child,
    placement: placement,
    style: _surface(context, placement, style, themeData, modalColor),
    dismissible: dismissible,
    nestedScrollMode: nestedScrollMode,
    modalColor: modalColor,
    ignoreModalPointer: ignoreModalPointer,
  );

  /// 按默认遮罩、打开位置的主题和可用空间计算面板外观，实例 [style] 优先。
  static Style styleFor(BuildContext context, AxisDirection placement, {Style? style, M2DrawerThemeData? themeData}) =>
      _surface(context, placement, style, themeData, const Color(0x99000000));

  /// 遮罩可穿透指针但仍参与最终颜色合成；不要将合成色当作面板底色重复绘制。
  static Style _surface(
    BuildContext context,
    AxisDirection placement,
    Style? style,
    M2DrawerThemeData? themeData,
    Color modalColor,
  ) {
    final vars = Div.maybeOf(context);
    final defaults = M2Theme.style.resolveEnvironment(context).vars!;
    final local = style?.resolveEnvironment(context);
    final localTheme = local?.vars?[M2DrawerThemeData] as M2DrawerThemeData?;
    final config = M2DrawerThemeData(elevation: 16)
        .merge(vars?.getVar<M2DrawerThemeData>(M2DrawerThemeData))
        .merge(localTheme)
        .merge(themeData);
    final bg = local?.bgColor ?? config.bgColor ?? vars?.cardColor ?? defaults[Tokens.cardColor] as Color;
    final page = vars?.currentBgColor ?? defaults[Tokens.bgColor] as Color;
    final background = Color.alphaBlend(bg, Color.alphaBlend(modalColor, page));
    final ink =
        local?.color ??
        config.color ??
        (M2Contrast.prefersBlack(background.computeLuminance()) ? const Color(0xff000000) : const Color(0xffffffff));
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
      vars: {if (vars == null) ...defaults, Tokens.currentColor: ink, Tokens.currentBgColor: background},
      boxShadow: M2Shadow.elevation(config.elevation!),
    ).merge(style);
  }
}
