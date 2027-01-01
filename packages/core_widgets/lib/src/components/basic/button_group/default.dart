import 'package:core_widgets/cores.dart' show StyleContext;
import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;

import '../../app/index.dart' show TokenExt;
import 'button_group.dart' show ButtonGroupState;

/// 默认连体按钮组。选中项用主题色描边，普通项未指定边框色时跟随当前前景色。
class DefaultButtonGroupState<D> extends ButtonGroupState<D> {
  @override
  Style buildButtonStyle(int index) {
    final base = super.buildButtonStyle(index);
    final vars = StyleContext(context);
    final primary = vars.primary;
    final ink = vars.currentColor;
    final bg = base.bgColor ?? vars.currentBgColor;
    final selected = isSelected(index), disabled = isDisabled(index);
    final fill = selected ? bg.mix(primary, 12) : bg;
    final foreground = selected ? primary.mix(ink, 40) : ink;
    final disabledInk = bg.mix(ink, 40);

    // 每一项只画组外侧的边，避免两种颜色在 T 形接缝处被斜切。
    final normal = themeData.borderColor ?? ink;
    final color = selected ? primary : (disabled ? bg.darken(bg.isDark ? 10 : 6) : normal);
    return base.merge(
      .new(
        border: .all(borderWidth: themeData.borderWidth, borderColor: color),
        bgColor: fill,
        color: foreground,
        iconColor: foreground,
        onHover: .new(bgColor: fill.mix(primary, 6)),
        onTap: .new(bgColor: fill.mix(primary, 14)),
        onDisabled: .new(color: disabledInk, iconColor: disabledInk, cursor: SystemMouseCursors.forbidden),
        onFocusVisible: .new(outline: .new(outlineColor: primary, outlineWidth: 2, outlineOffset: -3)),
        transition: const [
          .fields({.bgColor, .color, .iconColor, .border}, .new(milliseconds: 140), Curves.easeOut),
        ],
      ),
    );
  }
}
