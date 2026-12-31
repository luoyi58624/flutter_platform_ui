import 'dart:math' as math;

import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Notice, NoticeController, OverlayTransition, Scaffold;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 底部消息面板，可展示多行文字或包含撤销动作的自定义内容。
class const AndroidMessage({
  super.key,
  required final Object message,
  final ThemeType? type,
  final Style? style,

  /// 显示右侧关闭按钮，默认不显示。
  final bool showClose = false,

  /// 关闭按钮的事件；show 创建的面板自动连接通知句柄。
  final VoidCallback? onClose,

  /// 关闭按钮的本地化读屏文案。
  final String closeLabel = '关闭消息',
}) extends StatelessWidget {
  /// 默认显示 3 秒，0 表示常驻；新消息替换旧消息，但不影响 Toast。
  ///
  /// 250ms 从底栏上方滑入/滑出，自动避开键盘、安全区和屏幕底角。
  /// 返回句柄可主动 close，closed 在退场移除后完成。
  static NoticeController show(
    BuildContext context,
    Object message, {
    ThemeType? type,
    Duration duration = const Duration(seconds: 3),
    Style? style,
    bool showClose = false,
    String closeLabel = '关闭消息',
    bool rootOverlay = true,
  }) => Notice.show(
    context,
    group: AndroidMessage,
    duration: duration,
    rootOverlay: rootOverlay,
    builder: (context, notice) => _MessageOverlay(
      notice: notice,
      child: AndroidMessage(
        message: message,
        type: type,
        style: style,
        showClose: showClose,
        closeLabel: closeLabel,
        onClose: notice.close,
      ),
    ),
  );

  /// 只关闭当前 Overlay 的消息，不关闭 Toast 或其他通知分组。
  static Future<void> closeAll(BuildContext context, {bool rootOverlay = true}) =>
      Notice.closeAll(context, group: AndroidMessage, rootOverlay: rootOverlay);

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.message, style)!.resolveEnvironment(context);
    final (bg, ink) = context.useM3 ? _m3Colors(vars, local) : _m2Colors(vars, local);
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final closeEvent = !showClose ? null : Button.wrapEvent(onTap: (_) => onClose?.call());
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
            Div(
              disabled: onClose == null,
              event: closeEvent,
              semantics: Button.wrapSemantics(disabled: onClose == null, label: closeLabel, onTap: closeEvent?.onTap),
              style: .new(
                alignment: .center,
                width: 48,
                height: 48,
                borderRadius: .circular(24),
                clipBehavior: .hardEdge,
                iconSize: 20,
                cursor: onClose == null ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
                onFocusVisible: .new(bgColor: ink.withValues(alpha: .12)),
              ),
              child: Icons.close,
            ).withRipple(center: true, radius: 20, hoverRadius: 24),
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
