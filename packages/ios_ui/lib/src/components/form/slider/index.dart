import 'package:core_widgets/base_widgets.dart' show SliderState, TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';
import '../../skin/thumb/index.dart';

/// 单值和区间共用滑块材质；只抬起正在操作的端点。
class IosSliderState<D> extends SliderState<D> {
  @override
  SliderStyle buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final skin = ControlSkin.of(context);
    final vars = Div.of(context);
    final thumb = theme.thumbSize!;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final min = widget.min;
    final max = widget.max;
    final preview = previewValues;
    return .new(
      style: Style(
        cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
        onDisabled: .new(opacity: .42),
      ).merge(base.style),
      thumbSize: thumb.width,
      trackHeight: base.trackHeight,
      buffer: base.buffer,
      markBuilder: base.markBuilder,
      valueLabelBuilder: base.valueLabelBuilder,
      minHeight: base.minHeight,
      settleDuration: reduce ? .zero : base.settleDuration,
      settleCurve: base.settleCurve,
      rail: Div(
        style: .new(borderRadius: .circular(999), bgColor: .new(vars.isDark ? 0xff39393d : 0xffe5e5ea)),
      ),
      fill: Div(
        style: .new(borderRadius: .circular(999), bgColor: theme.color ?? vars.primary),
      ),
      thumbBuilder: (_, index) => Center(
        child: ControlThumb(
          skin: skin,
          pressed: isThumbPressed(index),
          progress: min == max ? 0 : (preview[index] - min) / (max - min),
          focused: isThumbFocused(index),
          style: .new(width: thumb.width, height: thumb.height),
        ),
      ),
    );
  }
}
