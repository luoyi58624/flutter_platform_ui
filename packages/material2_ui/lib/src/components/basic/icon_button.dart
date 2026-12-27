import 'package:material2_ui/src/core.dart';
import 'package:flutter/widgets.dart' show Opacity;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../theme.dart';
import '../feedback/tooltip.dart' show M2Tooltip;

/// Material 2 图标按钮。默认热区为 48×48，图标继承所在区域的尺寸和颜色。
class const M2IconButton({
  super.key,

  /// 字体图标或自定义组件。
  required final Object icon,

  /// 点击、键盘和读屏共用的激活动作。
  final EventHandler<TapEventDetails>? onTap,

  /// 完整交互配置，优先级与基础 [Button] 一致。
  final Event? event,

  /// 用作折叠开关时，将展开状态传给按钮的读屏节点。
  final bool? expanded,

  /// 悬停、长按和读屏共用的操作提示。省略或传入空字符串时不创建 [M2Tooltip]。
  final String? tooltip,

  /// 禁止激活和按压波纹。
  final bool disabled = false,

  /// 保留原图标布局与子树，显示进度环，并与普通按钮一致禁止重复激活和波纹。
  /// 默认圆环对合成底色至少 3:1，显式设置的图标色或透明度优先。
  final bool loading = false,

  /// 可选语义色；在已知的卡面、顶栏或自定义底色上校正对比度。省略时继承所在区域的前景色。
  final ThemeType? type,

  /// 不需要可视提示时，单独提供给读屏的操作名称。
  final String? semanticLabel,

  /// 局部样式，覆盖祖先以 [M2IconButton] 为键提供的热区和图标样式。
  final Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildButton);

  Widget _buildButton(BuildContext context) {
    final state = Div.of(context);
    final inherited = state.getVar<Style>(M2IconButton);
    final custom = inherited?.merge(style) ?? style;
    final local = custom?.resolveEnvironment(context, disabled: disabled || loading);
    // 顶栏可直接指定按钮表面；卡片通过当前区域传递合成色。未知底色时不擅自套用页面配色。
    final background = local?.vars?[Tokens.currentBgColor] as Color? ?? state.getVar<Color>(Tokens.currentBgColor);
    final own = local?.bgColor;
    final hasFill = own != null && own.a > 0;
    final fill = hasFill ? Color.alphaBlend(own, background ?? state.currentBgColor) : background;
    final foreground = local?.vars?[Tokens.currentColor] as Color?;
    var color = type == null ? null : state.getThemeColor(type!);
    if (fill != null && local?.iconColor == null) {
      // 仅在按钮自己换底时重新判断继承色；没有局部底色的普通图标继续沿用祖先样式。
      if (hasFill && local?.color == null) color ??= foreground ?? state.currentColor;
      if (color != null) color = M2Contrast.readableInk(color, fill);
    }
    final ink = local?.iconColor ?? color ?? foreground;
    final busy = loading ? _loadingColors(local, ink ?? state.currentColor, fill ?? state.currentBgColor) : null;
    final surface =
        const Style(
              cursor: SystemMouseCursors.click,
              userSelect: .none,
              onDisabled: Style(opacity: .38, cursor: SystemMouseCursors.forbidden),
            )
            .merge(color == null ? null : Style(color: color, iconColor: color, vars: {Tokens.currentColor: color}))
            .merge(custom);
    final button =
        Button(
          // 加载态只降低圆环自身的透明度，避免根节点再叠一次普通禁用态的 .38。
          style: loading
              ? surface.copyWith(onDisabled: surface.onDisabled!.copyWith(opacity: local?.opacity ?? 1))
              : surface,
          disabled: disabled || loading,
          event: event,
          expanded: expanded,
          onTap: onTap,
          semanticLabel: semanticLabel,
          child: M2RippleFace(
            waveColor: busy?.wave,
            child: Builder(builder: (context) => _buildFace(context, ink, busy?.ring)),
          ),
        ).withRipple(
          center: true,
          radius: 32,
          clipBehavior: .none,
          color: ink,
          opacity: fill == null || disabled || loading ? .25 : _pressOpacity(ink ?? state.currentColor, fill),
        );
    final message = tooltip;
    if (message == null || message.isEmpty) return button;
    // 基础按钮有独立的语义边界，提示和点击动作应落在同一个节点上。
    return MergeSemantics(
      child: M2Tooltip(message: message, child: button),
    );
  }

  /// 顶栏只拉高外层热区，悬停和键盘焦点仍绘制在图标周围的圆形表面上。
  Widget _buildFace(BuildContext context, Color? ink, Color? ring) {
    final state = Div.of(context);
    final size = state.removeHitPadding ? null : 48.0;
    final focused = state.hasFocusVisible;
    final highlight = !disabled && !loading && (focused || state.hasHover);
    final glyph = icon;
    return Div(
      style: Style(
        width: size,
        height: size,
        alignment: .center,
        widthFactor: 1,
        heightFactor: 1,
        borderRadius: .circular(24),
        bgColor: highlight ? (ink ?? state.currentColor).withValues(alpha: focused ? .12 : .04) : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: .none,
        children: [
          Opacity(
            opacity: loading ? 0 : 1,
            alwaysIncludeSemantics: true,
            child: glyph is IconData
                ? Icon(glyph)
                : glyph is Widget
                ? glyph
                : Div(child: glyph),
          ),
          if (ring != null)
            Positioned(
              width: style?.iconSize ?? 24,
              height: style?.iconSize ?? 24,
              child: ExcludeSemantics(
                child: Progress.circle(
                  strokeWidth: 2,
                  color: ring,
                  style: Style(width: style?.iconSize ?? 24, height: style?.iconSize ?? 24),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 键盘聚焦的 12% 反馈与 25% 波纹叠加后是 34%。仅在临界底色上减弱按压，不改变半径。
  static double _pressOpacity(Color ink, Color fill) {
    final held = Color.alphaBlend(ink.withValues(alpha: .34), fill);
    final visible = ink.a == 1 ? ink : Color.alphaBlend(ink, held);
    return M2Contrast.isReadable(visible.computeLuminance(), held.computeLuminance(), minimum: 3.1) ? .25 : .10;
  }

  /// 与原禁用图标的视觉颜色一致，只有对比度不足时才调整。
  static ({Color ring, Color wave}) _loadingColors(Style? custom, Color ink, Color surface) {
    final explicit = custom?.iconColor ?? custom?.color ?? (custom?.opacity != null ? ink : null);
    return M2Contrast.loadingColors(ink.withValues(alpha: ink.a * .38), surface, explicit: explicit);
  }
}
