part of 'drawer.dart';

/// 停靠方向只决定默认铺满的轴。尺寸交给 Div 解析，百分比以避开键盘后的空间为准。
class const _DrawerPanel({
  required final AxisDirection placement,
  required final Style? style,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final components = ComponentProvider.of(context);
    final preset = components.drawerStyleBuilder?.call(context, placement) ?? const Style();
    final local = style?.resolveEnvironment(context);
    final base = local?.clipPath == null ? preset : preset.copyWith(borderRadius: null);
    final side = placement.isHorizontal;
    final resolved = Style(
      width: side ? null : '100%',
      height: side ? '100%' : null,
    ).merge(base).merge(style).resolveEnvironment(context);
    final view = StyleContextAccess.read(context);
    final bg = resolved.bgColor;
    final background = bg == null ? view.currentBgColor : Color.alphaBlend(bg, view.currentBgColor);
    // 无底色也需要拦截面板内的点击，不能让空白区域触发路由遮罩。
    final panel = Div(
      semantics: .new(container: true),
      style: resolved.copyWith(
        bgColor: bg ?? const Color(0x00000000),
        vars: {
          if (bg != null) Tokens.currentBgColor: background,
          Tokens.currentColor: ?resolved.color,
          ...?resolved.vars,
        },
      ),
      child: child,
    );
    Widget content = KeepFocusScope(child: panel);
    if (!components.isDesktop) {
      // 只有底部抽屉需要限制顶部安全区；其他方向允许面板覆盖状态栏。
      final dark = background.isDark;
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
}
