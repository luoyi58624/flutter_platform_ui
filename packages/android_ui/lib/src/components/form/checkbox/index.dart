import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show CheckboxState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 复选框。标记只负责绘制，文字和标记共用一个波纹中心。
class AndroidCheckboxState<T> extends CheckboxState<T> {
  final _marker = GlobalKey();

  @override
  Style buildDefaultStyle() {
    final style = super.buildDefaultStyle();
    return style.copyWith(direction: style.direction ?? Directionality.maybeOf(context));
  }

  @override
  Widget buildFeedback(Div item) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    return item.withRipple(
      indicator: _marker,
      color: m3 ? vars.primary : vars.secondary,
      opacity: m3 ? null : .12,
      hoverOpacity: .08,
    );
  }

  @override
  Widget buildContent(BuildContext context) {
    final state = checkState;
    final vars = Div.of(context);
    final m3 = context.useM3;
    final accent = m3 ? vars.primary : vars.secondary;
    final ink = vars.currentColor;
    final marker = FittedBox(
      fit: .scaleDown,
      child: Div(
        key: _marker,
        style: .new(
          width: 40,
          height: 40,
          alignment: .center,
          borderRadius: .circular(20),
          bgColor: !disabled && vars.hasFocusVisible ? accent.withValues(alpha: .08) : null,
          outline: vars.hasFocusVisible ? .new(outlineColor: accent, outlineWidth: 2) : null,
          iconSize: 24,
          iconColor: disabled
              ? ink.withValues(alpha: .38)
              : state != false
              ? accent
              : m3
              ? vars.iconColor
              : ink.withValues(alpha: .54),
        ),
        child: widget.builder?.call(context, state) ?? (m3 ? _m3Check(context, state, disabled) : _m2Check(state)),
      ),
    );
    if (label == null) return marker;
    final em = MediaQuery.textScalerOf(context).scale(14);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: .center,
      crossAxisAlignment: .center,
      children: [
        marker,
        ConstraintsTransformBox(
          // 标记旁连一个字都放不下时，标签才换到下一行。
          constraintsTransform: (box) => box.maxWidth - 46 >= em ? box.copyWith(maxWidth: box.maxWidth - 46) : box,
          child: Div(
            style: .new(
              fontSize: 14,
              lineHeight: m3 ? 20 / 14 : null,
              letterSpacing: m3 ? .25 : null,
              color: disabled ? ink.withValues(alpha: .38) : ink,
            ),
            child: label,
          ),
        ),
      ],
    );
  }
}
