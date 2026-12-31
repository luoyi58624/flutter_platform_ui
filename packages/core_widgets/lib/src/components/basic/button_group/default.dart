import 'package:core_widgets/cores.dart' show StyleContext;
import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show BorderSide, Style;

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

    BorderSide edge(bool active, bool disabled) {
      final normal = themeData.borderColor ?? ink;
      final color = active ? primary : (disabled ? bg.darken(bg.isDark ? 10 : 6) : normal);
      return .new(borderWidth: themeData.borderWidth, borderColor: color);
    }

    // 共用边由后一项画一次。任一侧选中就高亮，两侧都禁用时才淡化。
    final side = edge(selected, disabled);
    final seam = index == 0 || selected ? side : edge(isSelected(index - 1), disabled && isDisabled(index - 1));
    final direction = Directionality.of(context);
    final rtl = direction == .rtl;
    final horizontal = widget.axis == .horizontal;
    final first = index == 0, last = index == widget.children.length - 1;
    final top = horizontal || first, bottom = horizontal || last;
    final left = !horizontal || (rtl ? last : first);
    final right = !horizontal || (rtl ? first : last);
    final radius = style.borderRadius?.resolve(direction) ?? BorderRadius.zero;
    return base.merge(
      .new(
        border: .only(
          borderTop: top ? side : seam,
          borderBottom: bottom ? side : .none,
          borderLeft: left ? side : (rtl ? .none : seam),
          borderRight: right ? side : (rtl ? seam : .none),
        ),
        borderRadius: .only(
          topLeft: top && left ? radius.topLeft : .zero,
          topRight: top && right ? radius.topRight : .zero,
          bottomLeft: bottom && left ? radius.bottomLeft : .zero,
          bottomRight: bottom && right ? radius.bottomRight : .zero,
        ),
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
