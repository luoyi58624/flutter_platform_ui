part of 'index.dart';

extension on AndroidMessage {
  Widget _buildM2(BuildContext context) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.message, style)!.resolveEnvironment(context);
    final bg =
        local.bgColor ??
        (type != null
            ? vars.getThemeColor(type!)
            : vars.isDark
            ? Color(0xffe0e0e0)
            : Color(0xff323232));
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final ink = local.color ?? (AndroidContrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white);
    return Div(
      semantics: .new(container: true, properties: .new(liveRegion: true)),
      style: Style(
        direction: Directionality.of(context),
        // 关闭图标距尾边 16，48 × 48 点击热区完整留在面板内部。
        padding: showClose
            ? const EdgeInsetsDirectional.only(start: 16, end: 2)
            : const EdgeInsets.symmetric(horizontal: 16),
        bgColor: bg,
        color: ink,
        iconColor: ink,
        vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
      ).merge(local),
      child: Row(
        spacing: 12,
        children: [
          if (type != null)
            Icon(switch (type!) {
              .success => Icons.check_circle,
              .error => Icons.error,
              .warning => Icons.warning,
              _ => Icons.info,
            }, size: 20),
          Expanded(
            child: Padding(
              padding: local.padding == null ? const EdgeInsets.symmetric(vertical: 14) : EdgeInsets.zero,
              child: Div(child: message),
            ),
          ),
          if (showClose)
            // 消息关闭键的波纹留在面板内，不沿用普通图标按钮向外扩散的 32 半径。
            Button(
              inheritTheme: false,
              semanticLabel: closeLabel,
              disabled: onClose == null,
              style: .new(
                width: 48,
                height: 48,
                borderRadius: .circular(24),
                clipBehavior: .hardEdge,
                iconSize: 20,
                cursor: onClose == null ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
                onFocusVisible: .new(bgColor: ink.withValues(alpha: .12)),
              ),
              onTap: (_) => onClose?.call(),
              child: Icons.close,
            ).withRipple(center: true, radius: 20),
        ],
      ),
    );
  }
}

/// 底栏、键盘和安全区均从屏幕底边起算，只扣最大值，避免重复上移。
class const _MessageOverlay({required final NoticeController notice, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final padding = MediaQuery.paddingOf(context).bottom;
    final corners = MediaQuery.displayCornerRadiiOf(context);
    var inset = 8.0;
    if (keyboard == 0 && corners != null) {
      final radius = math.max(corners.bottomLeft.x, corners.bottomRight.x);
      inset = math.max(inset, (radius * (1 - math.sqrt1_2)).ceilToDouble());
    }
    return ValueListenableBuilder<double>(
      valueListenable: Scaffold.footerHeightOf(notice.overlay),
      builder: (context, footer, child) => Padding(
        padding: .only(bottom: math.max(footer, math.max(keyboard, padding))),
        child: child,
      ),
      child: notice.bottom(
        inset: inset,
        child: Div(
          style: const .new(clipBehavior: .hardEdge),
          child: Padding(
            padding: .all(inset),
            child: OverlayTransition(
              duration: .new(milliseconds: 250),
              builder: (context, animation) => SlideTransition(
                position: animation.drive(
                  Tween(begin: Offset(0, 1.5), end: Offset.zero).chain(CurveTween(curve: Curves.fastOutSlowIn)),
                ),
                child: SafeArea(top: false, bottom: false, child: Center(heightFactor: 1, child: child)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
