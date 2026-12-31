import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show CheckboxState;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/ripple/index.dart';
import '../choice_content.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 复选框。标记只负责绘制，文字和标记共用一个波纹中心。
class AndroidCheckboxState<T> extends CheckboxState<T> {
  final _marker = GlobalKey();

  double get _size => widget.size ?? 18;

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
    return ChoiceContent.build(
      context,
      marker: _marker,
      diameter: 40 + (_size - 18).clamp(0.0, double.infinity),
      glyph:
          widget.builder?.call(context, state) ??
          (context.useM3 ? _m3Check(context, state, disabled) : _m2Check(state)),
      iconSize: state == null && widget.indeterminateIcon != null ? _size : _size * 24 / 18,
      checked: state != false,
      disabled: disabled,
      label: widget.label,
      labelStyle: widget.labelStyle,
    );
  }
}
