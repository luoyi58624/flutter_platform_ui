import 'package:core_widgets/base_widgets.dart' as base show Slider, SliderState;
import 'package:core_widgets/style.dart' as core show Style, SliderStyle;
import 'package:flutter/widgets.dart';

import 'skin.dart';

/// Windows 单值滑块。轨道为 2 像素，窄矩形滑块与命中区域独立。
/// 除外观外，键盘、读屏、拖动预览与提交均由基础滑块管理。
class const WinSlider({
  super.key,
  required final double value,
  required final ValueChanged<double>? onChanged,
  final ValueChanged<double>? onChangeEnd,
  final double min = 0,
  final double max = 100,
  final double? step,
  final Color? color,
  final bool showValue = true,
  final Axis orientation = Axis.horizontal,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => base.Slider<double>(
    value: value,
    min: min,
    max: max,
    step: step,
    focusNode: focusNode,
    disabled: onChanged == null,
    onChanged: onChanged,
    onChangeEnd: onChangeEnd,
    orientation: orientation,
    builder: _appearance,
  );

  core.SliderStyle _appearance(BuildContext context, base.SliderState state) {
    final skin = ControlSkin.of(context);
    final accent = color ?? skin.accent;
    final vertical = orientation == Axis.vertical;
    final rail = Color(skin.dark ? 0xff888888 : 0xff9a9a9a);
    return core.SliderStyle(
      trackHeight: skin.aero ? 4 : 2,
      thumbSize: 24,
      minHeight: 32,
      settleDuration: const Duration(milliseconds: 80),
      style: core.Style(
        cursor: SystemMouseCursors.basic,
        opacity: state.disabled ? .45 : 1,
        onFocusVisible: core.Style(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
      ),
      rail: ColoredBox(color: rail),
      fill: ColoredBox(color: state.disabled ? rail : accent),
      thumbBuilder: (_, index) {
        final hovered = state.isThumbHovered(index);
        final pressed = state.isThumbPressed(index);
        final tone = state.disabled
            ? rail
            : pressed
            ? skin.muted
            : hovered
            ? skin.ink
            : accent;
        return Center(
          child: Container(
            height: vertical ? 8 : 24,
            width: vertical ? 24 : 8,
            decoration: BoxDecoration(
              color: tone,
              borderRadius: BorderRadius.circular(skin.aero ? 1 : 4),
              gradient: !skin.aero
                  ? null
                  : LinearGradient(colors: [Color.lerp(tone, const Color(0xffffffff), .52)!, tone]),
            ),
          ),
        );
      },
      valueLabelBuilder: !showValue
          ? null
          : (_, _, text) => Transform.translate(
              offset: vertical ? const Offset(34, 0) : const Offset(0, -30),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: skin.paper,
                  border: Border.all(color: skin.edge),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  child: Text(text, style: TextStyle(fontSize: 12, color: skin.ink)),
                ),
              ),
            ),
    );
  }
}
