import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show RadioState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 单选框。标记只负责绘制，文字和标记共用一个波纹中心。
class AndroidRadioState<T> extends RadioState<T> {
  final _marker = GlobalKey();

  @override
  Style get style {
    final base = super.style;
    return base.copyWith(
      direction: base.direction ?? Directionality.maybeOf(context),
      fontSize: 14,
      lineHeight: context.useM3 ? 20 / 14 : null,
      letterSpacing: context.useM3 ? .25 : null,
      color: widget.disabled ? Div.of(context).currentColor.withValues(alpha: .38) : base.color,
    );
  }

  @override
  Widget buildRadio(BuildContext context) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final accent = m3 ? vars.primary : vars.secondary;
    final ink = widget.disabled
        ? vars.currentColor.withValues(alpha: .38)
        : checked
        ? accent
        : vars.currentColor.withValues(alpha: .54);
    return FittedBox(
      fit: .scaleDown,
      child: Div(
        key: _marker,
        style: .new(
          width: 40,
          height: 40,
          alignment: .center,
          borderRadius: .circular(20),
          iconSize: 24,
          iconColor: ink,
          bgColor: vars.hasFocusVisible ? accent.withValues(alpha: .08) : null,
          outline: vars.hasFocusVisible ? .new(outlineColor: accent, outlineWidth: 2) : null,
        ),
        child: m3 ? _m3Ring(vars, checked) : _m2Ring(checked),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final item = super.build(context) as Div;
    return item.withRipple(
      indicator: _marker,
      color: m3 ? vars.primary : vars.secondary,
      opacity: m3 ? null : .12,
      hoverOpacity: .08,
    );
  }
}
