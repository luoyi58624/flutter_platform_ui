import 'package:core_widgets/cores.dart' show Div, Stack, StyleContext;
import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show BorderSide, Style;

import '../../app/index.dart' show TokenExt;
import 'button_group.dart' show ButtonGroupState;

/// 默认连体按钮组。选中项用主题色描边，普通项未指定边框色时跟随当前前景色。
class DefaultButtonGroupState<D> extends ButtonGroupState<D> {
  /// 外框和共用边遵循相同的配色优先级。
  Color _edgeColor(StyleContext vars, bool selected, bool disabled) {
    if (selected) return vars.primary;
    if (!disabled) return themeData.borderColor ?? vars.currentColor;
    final bg = themeData.bgColor ?? vars.currentBgColor;
    return bg.darken(bg.isDark ? 10 : 6);
  }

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
    final side = BorderSide(borderWidth: themeData.borderWidth, borderColor: _edgeColor(vars, selected, disabled));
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
          borderTop: top ? side : .none,
          borderBottom: bottom ? side : .none,
          borderLeft: left ? side : .none,
          borderRight: right ? side : .none,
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

  /// 首项也保留相同的布局层，重排时不替换按钮及其内容。
  @override
  Widget buildButton(int index) {
    final button = super.buildButton(index);
    if (!widget.inheritTheme || button is! Div) return button;
    final width = themeData.borderWidth ?? 0;
    final item = button.style;
    return Stack(
      fit: .passthrough,
      clipBehavior: .none,
      children: [
        button,
        if (index > 0 && width > 0 && item?.border != null && widget.itemStyle?.border == null)
          _seam(index, width, item!),
      ],
    );
  }

  /// 共用边居中覆盖两项的交界，两端贯穿外框。切换选中项只变色，不挪动接缝。
  Widget _seam(int index, double width, Style item) {
    final horizontal = widget.axis == .horizontal;
    final selected = isSelected(index) || isSelected(index - 1);
    final disabled = isDisabled(index) && isDisabled(index - 1);
    return PositionedDirectional(
      start: horizontal ? -width / 2 : 0,
      end: horizontal ? null : 0,
      top: horizontal ? 0 : -width / 2,
      bottom: horizontal ? 0 : null,
      width: horizontal ? width : null,
      height: horizontal ? null : width,
      child: IgnorePointer(
        child: Div(
          style: .new(
            options: const .new(snapDecoration: true),
            bgColor: _edgeColor(StyleContext(context), selected, disabled),
            transition: item.transition,
          ),
        ),
      ),
    );
  }
}
