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
    final surface = style ?? StyleContext(context).getStyle(Tokens.drawer) ?? _defaultDrawerStyle;
    final resolved = surface.resolveEnvironment(context);
    // 无底色也需要拦截面板内的点击，不能让空白区域触发路由遮罩。
    final panel = Div(
      semantics: .new(container: true),
      style: resolved.copyWith(
        width: resolved.width ?? (side ? null : '100%'),
        height: resolved.height ?? (side ? '100%' : null),
        bgColor: resolved.bgColor ?? _transparent,
      ),
      child: child,
    );
    Widget content = KeepFocusScope(child: panel);
    if (!defaultTargetPlatform.isDesktop) {
      // 只有底部抽屉需要限制顶部安全区；其他方向允许面板覆盖状态栏。
      content = SafeArea(
        top: placement == .down,
        child: AnnotatedRegion<SystemUiOverlayStyle>(value: _statusBarStyle(context, resolved), child: content),
      );
    }
    return RepaintBoundary(child: content);
  }
}
