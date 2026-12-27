import '../core.dart';
import 'contrast.dart';
import 'ripple.dart';

/// 列表行和命令行共享的前景与状态层。只决定颜色和绘制顺序，不接管手势、焦点或语义。
final class M2RowInk {
  const M2RowInk._(this.style, this.supporting, this.disabled);

  static const _pressOpacity = .08;

  /// 前景与各状态层都在构建时确定。指针移动和按压不重复计算亮度。
  factory M2RowInk({
    required Color backdrop,
    required Color foreground,
    Color? fill,
    Color? accent,
    bool adjustForeground = false,
    bool interactive = true,
    bool menu = false,
  }) {
    final surface = fill == null ? backdrop : Color.alphaBlend(fill, backdrop);
    final luminance = surface.computeLuminance();
    final light = M2Contrast.prefersBlack(luminance);
    final selected = accent != null;
    final idle = selected ? (light ? .08 : .16) : 0.0;
    final focus = selected ? idle + .08 : .12;
    final adjust = fill != null || adjustForeground;
    final normal = adjust ? M2Contrast.readableInk(foreground, surface, luminance: luminance) : foreground;

    // 主题色可能恰好等于面板色，先让选中底纹和波纹可见，再按最深叠色校正文字。
    var tint = selected ? M2Contrast.readableInk(accent, surface, luminance: luminance, minimum: 3) : normal;
    final peak = interactive ? focus + (1 - focus) * _pressOpacity : idle;
    final pressed = peak == 0 ? surface : Color.alphaBlend(tint.withValues(alpha: peak), surface);
    final limit = peak == 0 ? luminance : pressed.computeLuminance();
    // 临界灰底上反向叠色，避免从静止到按压需要在黑字和白字之间来回切换。
    final reverse = light != M2Contrast.prefersBlack(limit);
    if (reverse) tint = light ? const Color(0xffffffff) : const Color(0xff000000);
    final usePressed = !reverse && (light ? limit < luminance : limit > luminance);
    final worst = usePressed ? pressed : surface;
    final brightness = usePressed ? limit : luminance;
    Color readable(Color color, {double minimum = 4.5}) =>
        M2Contrast.readableInk(color, worst, luminance: brightness, minimum: minimum);
    final ink = selected || adjust && usePressed ? readable(accent ?? normal) : normal;
    final supporting = readable(normal.withValues(alpha: .64));
    final disabled = normal.withValues(alpha: .38);

    Color layer(double opacity) {
      final color = tint.withValues(alpha: opacity);
      return fill == null ? color : Color.alphaBlend(color, fill);
    }

    final style = Style(
      color: ink,
      iconColor: selected ? ink : readable(ink.withValues(alpha: .60), minimum: 3),
      vars: {
        Tokens.currentColor: ink,
        Tokens.currentBgColor: surface,
        if (menu) Tokens.menuShortcutColor: selected ? ink : supporting,
        #_rowWave: tint,
      },
      // 业务选中直接提供静止色；仅展开的父菜单才用 onSelected，否则它会盖住悬停和键盘焦点。
      bgColor: selected ? layer(idle) : null,
      onSelected: menu && !selected ? .new(bgColor: layer(.12)) : null,
      onHover: interactive ? .new(bgColor: layer(idle + .04)) : null,
      onFocusVisible: interactive ? .new(bgColor: layer(focus)) : null,
      onDisabled: .new(
        color: disabled,
        iconColor: disabled,
        opacity: 1,
        vars: {Tokens.currentColor: disabled, if (menu) Tokens.menuShortcutColor: disabled},
      ),
    );
    return M2RowInk._(style, supporting, disabled);
  }

  final Style style;

  /// 辅助信息来自普通正文，不随选中标题一起变成品牌色。
  final Color supporting;
  final Color disabled;

  /// 把波纹压到前景之下，保持原行唯一的命中区域以及行内控件对按下事件的否决权。
  static Widget ripple(Div row) {
    final child = row.child;
    return Div(
      key: row.key,
      disabled: row.disabled,
      selected: row.selected,
      autofocus: row.autofocus,
      focusNode: row.focusNode,
      event: row.event,
      semantics: row.semantics,
      style: row.style,
      child: M2RippleFace(
        waveColor: row.style?.vars?[#_rowWave] as Color?,
        child: child is Widget ? child : Div(child: child),
      ),
    ).withRipple(opacity: _pressOpacity);
  }
}
