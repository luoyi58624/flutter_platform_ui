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
  Style buildDefaultStyle() {
    return Style(
      direction: Directionality.maybeOf(context),
      onDisabled: .new(color: Div.of(context).currentColor.withValues(alpha: .38)),
    ).merge(super.buildDefaultStyle());
  }

  @override
  Widget buildRadio(BuildContext context) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final size = themeData.size!;
    // 圆环外各留 10 给聚焦和波纹，反馈不计入圆点与标签之间的间距。
    const inset = 10.0;
    final diameter = size + inset * 2;
    final accent = m3 ? vars.primary : vars.secondary;
    final ink = widget.disabled
        ? vars.currentColor.withValues(alpha: .38)
        : checked
        ? accent
        : vars.currentColor.withValues(alpha: .54);
    final marker = FittedBox(
      fit: .scaleDown,
      child: Div(
        key: _marker,
        style: .new(
          width: diameter,
          height: diameter,
          alignment: .center,
          borderRadius: .circular(diameter / 2),
          // M2 字形的 24 格画布内，圆环外径为 20。
          iconSize: size * 24 / 20,
          iconColor: ink,
          bgColor: vars.hasFocusVisible ? accent.withValues(alpha: .08) : null,
          outline: vars.hasFocusVisible ? .new(outlineColor: accent, outlineWidth: 2) : null,
        ),
        child: m3 ? _m3Ring(vars, checked, size) : _m2Ring(checked),
      ),
    );
    if (widget.label == null) return marker;
    return Div(
      style: .new(alignment: AlignmentDirectional.centerStart, widthFactor: (size + inset) / diameter, heightFactor: 1),
      child: marker,
    );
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
}
