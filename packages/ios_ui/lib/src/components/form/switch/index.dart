import 'package:core_widgets/base_widgets.dart' show SwitchState, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../feedback/activity_indicator/index.dart';
import '../../skin/index.dart';
import '../../skin/thumb/index.dart';

/// iOS 开关只绘制轨道、滑块和加载状态，不单独持有表单值。
class IosSwitchState extends SwitchState {
  @override
  Widget buildIndicator(BuildContext context) {
    final skin = ControlSkin.of(context);
    final state = Div.of(context);
    final selected = state.isSelected;
    final track = themeData!.trackStyle!;
    final thumb = themeData!.thumbStyle!;
    final off = track.resolveEnvironment(context, disabled: widget.disabled);
    final on = track.resolveEnvironment(context, selected: true, disabled: widget.disabled);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final direction = Directionality.of(context);
    final pressed = !widget.disabled && !loading && state.hasTap;
    return ValueListenableBuilder<double?>(
      valueListenable: dragPosition,
      builder: (_, preview, _) => TweenAnimationBuilder<double>(
        tween: .new(end: preview ?? (selected ? 1.0 : 0.0)),
        duration: reduce || preview != null ? .zero : const .new(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: ControlThumb(
          skin: skin,
          pressed: pressed || preview != null,
          progress: preview ?? (selected ? 1 : 0),
          style: thumb.resolveEnvironment(context, selected: selected, disabled: widget.disabled),
          child: loading ? const IosActivityIndicator(radius: 7, color: .new(0xff636366)) : null,
        ),
        builder: (_, position, child) => Div(
          style: (selected ? on : off).copyWith(
            onSelected: null,
            bgColor: Color.lerp(off.bgColor, on.bgColor, position),
            alignment: AlignmentDirectional(position * 2 - 1, 0).resolve(direction),
            outline: state.hasFocusVisible
                ? Outline(outlineColor: state.primary, outlineWidth: 2, outlineOffset: 2)
                : track.outline,
          ),
          child: child,
        ),
      ),
    );
  }
}
