import '../core.dart';
import 'contrast.dart';
import 'ripple.dart';

/// 列表行和命令行共享的前景与状态层。只决定颜色和绘制顺序，不接管手势、焦点或语义。
final class M2RowInk {
  const M2RowInk._(this.style, this.supporting, this.disabled);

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
    final hover = idle + .04;
    final focus = selected && menu ? idle + .08 : idle + .12;
    final adjust = fill != null || adjustForeground;
    final normal = adjust ? M2Contrast.readableInk(foreground, surface, luminance: luminance) : foreground;

    // 主题色可能恰好等于面板色，先让选中底纹和波纹可见，再按最深叠色校正文字。
    var tint = selected ? M2Contrast.readableInk(accent, surface, luminance: luminance, minimum: 1.5) : normal;
    // 旧版命令菜单在明暗面板上分别使用黑、白反馈，不把正文灰度再叠一遍。彩色命令仍跟随其前景。
    if (menu && !selected && !adjust && normal.r == normal.g && normal.g == normal.b) {
      tint = light ? const .new(0xff000000) : const .new(0xffffffff);
    }
    // el 的列表按压是 7% 底色 + 10% 波纹，菜单为 12% + 25%。合成到同一圈内，
    // 不另铺一层矩形；已存在的选中、悬停或焦点色只计算一次。
    final base = idle + (menu ? .12 : .07);
    final peak = interactive ? base + (1 - base) * (menu ? .25 : .10) : idle;
    double strength(double existing) => (peak - existing) / (1 - existing);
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
    final pressedInk = selected || adjust && usePressed ? readable(accent ?? normal) : normal;
    // 静止时不应因为一次尚未发生的强波纹把选中标题永久压暗。
    final ink = selected && usePressed && interactive
        ? M2Contrast.readableInk(accent, Color.alphaBlend(tint.withValues(alpha: focus), surface))
        : pressedInk;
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
        if (interactive)
          #_rowWave: (
            color: tint.withValues(alpha: 1),
            opacity: (idle: strength(idle), hover: strength(hover), focus: strength(focus)),
          ),
      },
      // 业务选中直接提供静止色；仅展开的父菜单才用 onSelected，否则它会盖住悬停和键盘焦点。
      bgColor: selected ? layer(idle) : null,
      onSelected: menu && !selected ? .new(bgColor: layer(.12)) : null,
      onHover: interactive ? .new(bgColor: layer(hover)) : null,
      onFocusVisible: interactive ? .new(bgColor: layer(focus)) : null,
      onTap: pressedInk == ink
          ? null
          : .new(
              color: pressedInk,
              iconColor: pressedInk,
              vars: {Tokens.currentColor: pressedInk, if (menu) Tokens.menuShortcutColor: pressedInk},
            ),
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
    final wave = row.style?.vars?[#_rowWave] as ({Color color, M2WaveOpacity opacity})?;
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
        waveColor: wave?.color,
        waveOpacity: wave?.opacity,
        child: child is Widget ? child : Div(child: child),
      ),
    ).withRipple();
  }
}
