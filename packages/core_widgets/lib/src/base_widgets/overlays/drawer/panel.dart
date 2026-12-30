part of 'drawer.dart';

/// 停靠方向只决定默认铺满的轴。尺寸交给 Div 解析，百分比以避开键盘后的空间为准。
class const _DrawerPanel({
  required final AxisDirection placement,
  required final Style? style,
  required final Color modalColor,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final side = placement.isHorizontal;
    final Style surface =
        style ??
        StyleContext(context).getStyle(Tokens.drawer) ??
        const .new(bgColor: .new(0xffffffff), color: .new(0xff1b2738));
    final resolved = surface.resolveEnvironment(context);
    // 无底色也需要拦截面板内的点击，不能让空白区域触发路由遮罩。
    final panel = Div(
      semantics: .new(container: true),
      style: resolved.copyWith(
        width: resolved.width ?? (side ? null : '100%'),
        height: resolved.height ?? (side ? '100%' : null),
        bgColor: resolved.bgColor ?? const Color(0x00000000),
      ),
      child: child,
    );
    Widget content = KeepFocusScope(child: panel);
    if (!defaultTargetPlatform.isDesktop) {
      // 只有底部抽屉需要限制顶部安全区；其他方向允许面板覆盖状态栏。
      final adjusted = _surface(context, resolved).computeLuminance() + .05;
      final dark = adjusted * adjusted < 1.05 * .05;
      content = SafeArea(
        top: placement == .down,
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: const Color(0x00000000),
            statusBarIconBrightness: dark ? .light : .dark,
            statusBarBrightness: dark ? .dark : .light,
          ),
          child: content,
        ),
      );
    }
    return RepaintBoundary(child: content);
  }

  /// 局部表面变量已合成，不能重复叠加遮罩。未声明时按页面、遮罩、面板的绘制顺序估算。
  Color _surface(BuildContext context, Style resolved) {
    if (resolved.vars?[Tokens.currentBgColor] case final Color color) return color;
    final page =
        Div.maybeOf(context)?.currentBgColor ??
        (ThemeModeProvider.isDark(context) ? const Color(0xff000000) : const Color(0xffffffff));
    var color = Color.alphaBlend(modalColor, page);
    if (resolved.bgColor case final fill?) color = Color.alphaBlend(fill, color);
    if (resolved.gradient case final gradient?) color = Color.alphaBlend(gradient.colors.first, color);
    return color;
  }
}
