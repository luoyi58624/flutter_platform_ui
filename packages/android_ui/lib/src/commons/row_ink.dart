import '../core.dart';
import 'contrast.dart';
import 'ripple/index.dart';

/// 行的反馈色，以及扣除已有底色后的各状态波纹强度。
typedef _RowWave = ({Color color, double idle, double hover, double focus});

/// 列表行和命令行共享的前景与状态层。只决定颜色和绘制顺序，不接管手势、焦点或语义。
final class AndroidRowInk {
  const AndroidRowInk._(this.style, this.supporting, this.disabled);

  /// M3 用容器色区分选中项。悬停和按压由 withRipple 使用同一行的前景色绘制。
  factory AndroidRowInk.m3(
    StyleContext vars, {
    required Color backdrop,
    required Color foreground,
    Color? fill,
    bool selected = false,
    bool interactive = true,
    bool menu = false,
  }) {
    final bg = fill ?? (selected ? vars.secondaryContainer : null);
    final surface = bg == null ? backdrop : Color.alphaBlend(bg, backdrop);
    final ink = AndroidContrast.readableInk(selected ? vars.onSecondaryContainer : foreground, surface);
    final supporting = AndroidContrast.readableInk(vars.iconColor, surface);
    final muted = vars.textColor.withValues(alpha: .38);
    final style = Style(
      color: ink,
      iconColor: selected ? ink : supporting,
      bgColor: bg,
      vars: {Tokens.currentColor: ink, Tokens.currentBgColor: surface, if (menu) Tokens.menuShortcutColor: supporting},
      onFocusVisible: interactive ? .new(bgColor: .alphaBlend(ink.withValues(alpha: .10), surface)) : null,
      onSelected: menu && !selected ? .new(bgColor: vars.secondaryContainer) : null,
      onDisabled: .new(
        color: muted,
        iconColor: muted,
        opacity: 1,
        vars: {Tokens.currentColor: muted, if (menu) Tokens.menuShortcutColor: muted},
      ),
    );
    return ._(style, supporting, muted);
  }

  /// 前景与各状态层都在构建时确定。指针移动和按压不重复计算亮度。
  factory AndroidRowInk({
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
    final light = AndroidContrast.prefersBlack(luminance);
    final selected = accent != null;
    final idle = selected ? (light ? .08 : .16) : 0.0;
    final hover = idle + .04;
    final focus = selected && menu ? idle + .08 : idle + .12;
    final adjust = fill != null || adjustForeground;
    final normal = adjust ? AndroidContrast.readableInk(foreground, surface, luminance: luminance) : foreground;

    // 主题色可能恰好等于面板色，先让选中底纹和波纹可见，再按最深叠色校正文字。
    var tint = selected ? AndroidContrast.readableInk(accent, surface, luminance: luminance, minimum: 1.5) : normal;
    // 旧版命令菜单在明暗面板上分别使用黑、白反馈，不把正文灰度再叠一遍。彩色命令仍跟随其前景。
    if (menu && !selected && !adjust && normal.r == normal.g && normal.g == normal.b) {
      tint = light ? const .new(0xff000000) : const .new(0xffffffff);
    }
    // el 的列表按压是 7% 底色 + 10% 波纹，菜单为 12% + 25%。合成到同一圈内，
    // 不另铺一层矩形；已存在的选中、悬停或焦点色只计算一次。
    final base = idle + (menu ? .12 : .07);
    final peak = interactive ? base + (1 - base) * (menu ? .25 : .10) : idle;
    final pressed = peak == 0 ? surface : Color.alphaBlend(tint.withValues(alpha: peak), surface);
    final limit = peak == 0 ? luminance : pressed.computeLuminance();
    final reverse = light != AndroidContrast.prefersBlack(limit);
    // 波纹现在也会盖住图标。临界底色只轻叠一层前景色，不再反向盖白或盖黑。
    double strength(double existing) => reverse ? .04 : (peak - existing) / (1 - existing);
    final usePressed = !reverse && (light ? limit < luminance : limit > luminance);
    final worst = usePressed ? pressed : surface;
    final brightness = usePressed ? limit : luminance;
    Color readable(Color color, {double minimum = 4.5}) =>
        AndroidContrast.readableInk(color, worst, luminance: brightness, minimum: minimum);
    final pressedInk = selected || adjust && usePressed ? readable(accent ?? normal) : normal;
    // 静止时不应因为一次尚未发生的强波纹把选中标题永久压暗。
    final ink = selected && usePressed && interactive
        ? AndroidContrast.readableInk(accent, Color.alphaBlend(tint.withValues(alpha: focus), surface))
        : pressedInk;
    final supporting = readable(normal.withValues(alpha: .64));
    final disabled = normal.withValues(alpha: .38);

    Color layer(double opacity) {
      final color = tint.withValues(alpha: opacity);
      return fill == null ? color : Color.alphaBlend(color, fill);
    }

    final style =
        Style(
          color: ink,
          iconColor: selected ? ink : readable(ink.withValues(alpha: .60), minimum: 3),
          vars: {
            Tokens.currentColor: ink,
            Tokens.currentBgColor: surface,
            if (menu) Tokens.menuShortcutColor: selected ? ink : supporting,
            if (interactive)
              #_rowWave: (
                color: tint.withValues(alpha: 1),
                idle: strength(idle),
                hover: strength(hover),
                focus: strength(focus),
              ),
          },
          // 业务选中直接提供静止色；仅展开的父菜单才用 onSelected，否则它会盖住悬停和键盘焦点。
          bgColor: selected ? layer(idle) : null,
          onSelected: menu && !selected ? .new(bgColor: layer(.12)) : null,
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
        ).merge(
          interactive
              ? AndroidRippleExt.feedback(tint.withValues(alpha: 1), hoverOpacity: hover, background: fill)
              : null,
        );
    return AndroidRowInk._(style, supporting, disabled);
  }

  final Style style;

  /// 辅助信息来自普通正文，不随选中标题一起变成品牌色。
  final Color supporting;
  final Color disabled;

  /// 按下时扣除本行已有的悬停或焦点底色，不改写行的内容和事件。
  static Widget ripple(Div row) {
    final wave = row.style?.vars?[#_rowWave] as _RowWave?;
    if (wave == null) return row.withRipple();
    return row.withRipple(
      color: wave.color,
      opacityFor: (target) => target.focusVisible
          ? wave.focus
          : target.hovered
          ? wave.hover
          : wave.idle,
    );
  }
}
