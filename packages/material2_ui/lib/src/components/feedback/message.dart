import 'dart:math' as math;

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Notice, NoticeController, OverlayTransition, Scaffold;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

/// 底部消息的颜色、圆角和投影，非空字段覆盖祖先配置。
@immutable
class M2MessageThemeData {
  const M2MessageThemeData({this.bgColor, this.color, this.rounded, this.elevation})
    : assert(rounded == null || rounded >= 0 && rounded < double.infinity),
      assert(elevation == null || elevation >= 0 && elevation < double.infinity);

  /// 未指定语义类型时，亮色默认 #323232，暗色默认 #e0e0e0。
  final Color? bgColor;

  /// 默认按合成背景选择黑色或白色。
  final Color? color;

  /// 默认 4。
  final double? rounded;

  /// 默认 6；0 明确清除投影。
  final double? elevation;

  /// 仅覆盖有值字段。
  M2MessageThemeData merge(M2MessageThemeData? other) => other == null
      ? this
      : M2MessageThemeData(
          bgColor: other.bgColor ?? bgColor,
          color: other.color ?? color,
          rounded: other.rounded ?? rounded,
          elevation: other.elevation ?? elevation,
        );
}

/// Material 2 底部消息面板，可展示多行文字或包含撤销动作的自定义内容。
class const M2Message({
  super.key,
  required final Object message,
  final ThemeType? type,
  final Style? style,
  final M2MessageThemeData? themeData,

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
    M2MessageThemeData? themeData,
    bool showClose = false,
    String closeLabel = '关闭消息',
    bool rootOverlay = true,
  }) => Notice.show(
    context,
    group: M2Message,
    duration: duration,
    rootOverlay: rootOverlay,
    builder: (context, notice) => _MessageOverlay(
      notice: notice,
      child: M2Message(
        message: message,
        type: type,
        style: style,
        themeData: themeData,
        showClose: showClose,
        closeLabel: closeLabel,
        onClose: notice.close,
      ),
    ),
  );

  /// 只关闭当前 Overlay 的 M2 消息，不关闭 Toast 或其他通知分组。
  static Future<void> closeAll(BuildContext context, {bool rootOverlay = true}) =>
      Notice.closeAll(context, group: M2Message, rootOverlay: rootOverlay);

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final vars = Div.of(context);
    final local = (vars.getVar<Style>(M2Message)?.merge(style) ?? style)?.resolveEnvironment(context);
    final theme = M2MessageThemeData(rounded: 4, elevation: 6)
        .merge(vars.getVar<M2MessageThemeData>(M2MessageThemeData))
        .merge(local?.vars?[M2MessageThemeData] as M2MessageThemeData?)
        .merge(themeData);
    final bg =
        local?.bgColor ??
        theme.bgColor ??
        (type != null
            ? vars.getThemeColor(type!)
            : vars.isDark
            ? Color(0xffe0e0e0)
            : Color(0xff323232));
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final ink =
        local?.color ??
        theme.color ??
        (M2Contrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white);
    return Div(
      semantics: .new(container: true, properties: SemanticsProperties(liveRegion: true)),
      style: Style(
        direction: Directionality.of(context),
        width: '100%',
        maxWidth: 560,
        minHeight: 48,
        // 关闭图标距尾边 16，48 × 48 点击热区完整留在面板内部。
        padding: showClose
            ? const EdgeInsetsDirectional.only(start: 16, end: 2)
            : const EdgeInsets.symmetric(horizontal: 16),
        fontSize: 14,
        lineHeight: 20 / 14,
        bgColor: bg,
        color: ink,
        iconColor: ink,
        vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
        borderRadius: .circular(theme.rounded!),
        boxShadow: M2Shadow.elevation(theme.elevation!),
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
              padding: local?.padding == null ? const EdgeInsets.symmetric(vertical: 14) : EdgeInsets.zero,
              child: Div(child: message),
            ),
          ),
          if (showClose)
            M2Ripple(
              center: true,
              radius: 20,
              disabled: onClose == null,
              builder: (input, face) => Button(
                semanticLabel: closeLabel,
                disabled: onClose == null,
                event: input,
                style: .new(
                  width: 48,
                  height: 48,
                  borderRadius: .circular(24),
                  clipBehavior: .hardEdge,
                  iconSize: 20,
                  cursor: onClose == null ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
                  onHover: .new(bgColor: ink.withValues(alpha: .04)),
                  onFocusVisible: .new(bgColor: ink.withValues(alpha: .12)),
                ),
                onTap: (_) => onClose?.call(),
                child: face,
              ),
              child: Icons.close,
            ),
        ],
      ),
    );
  });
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
        padding: EdgeInsets.only(bottom: math.max(footer, math.max(keyboard, padding))),
        child: child,
      ),
      child: CustomSingleChildLayout(
        delegate: _MessageLayout(notice, inset),
        child: Div(
          style: const .new(clipBehavior: .hardEdge),
          child: Padding(
            padding: EdgeInsets.all(inset),
            child: OverlayTransition(
              duration: Duration(milliseconds: 250),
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

/// 只登记同一浮层中实际占用的底部空间；新旧消息交替时保留较高者直到退场结束。
/// 默认轻提示用它让出操作区，但不会接管消息的计时、关闭或替换。
final class MessageInsets extends ValueNotifier<double> {
  MessageInsets._() : super(0);

  static final _overlays = Expando<MessageInsets>();

  static MessageInsets of(OverlayState overlay) => _overlays[overlay] ??= MessageInsets._();

  final _heights = <NoticeController, double>{};

  void _report(NoticeController notice, double height) {
    if (notice.isClosed || _heights[notice] == height) return;
    if (!_heights.containsKey(notice)) {
      notice.closed.then((_) {
        _heights.remove(notice);
        _publish();
      });
    }
    _heights[notice] = height;
    WidgetsBinding.instance.addPostFrameCallback((_) => _publish());
  }

  void _publish() => value = _heights.values.fold<double>(0, math.max);
}

/// 直接复用居中布局得到的子节点尺寸，不重测文案，不监听每一帧滑入动画。
class _MessageLayout extends SingleChildLayoutDelegate {
  const _MessageLayout(this.notice, this.inset);

  final NoticeController notice;
  final double inset;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    MessageInsets.of(notice.overlay)._report(notice, math.max(0, childSize.height - inset));
    return Offset((size.width - childSize.width) / 2, size.height - childSize.height);
  }

  @override
  bool shouldRelayout(_MessageLayout oldDelegate) => notice != oldDelegate.notice || inset != oldDelegate.inset;
}
