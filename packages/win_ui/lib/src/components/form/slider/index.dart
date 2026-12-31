import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show Slider;
import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:core_widgets/style.dart' show LinearGradient, SliderBuilder;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

part 'win7.dart';
part 'win10.dart';

/// Windows 单值滑块。经典对话框用尖角游标和凹槽，现代设置用填充轨道和圆头游标。
/// 除外观外，键盘、读屏、拖动预览与提交均由基础滑块管理。
class const WinSlider({
  super.key,
  required final double value,
  required final ValueChanged<double>? onChanged,
  final ValueChanged<double>? onChangeEnd,
  final double min = 0,
  final double max = 100,
  final double? step,

  /// 设为 true 时，拖动只在滑块内预览，松手才触发 [onChanged]。键盘调节仍逐档提交。
  final bool commitOnEnd = false,
  final Color? color,
  final bool showValue = true,
  final Axis orientation = .horizontal,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => _surface(
    context,
    orientation,
    color,
    showValue,
    (builder) => base.Slider<double>(
      value: value,
      min: min,
      max: max,
      step: step,
      commitOnEnd: commitOnEnd,
      focusNode: focusNode,
      disabled: onChanged == null,
      onChanged: onChanged,
      onChangeEnd: onChangeEnd,
      orientation: orientation,
      builder: builder,
    ),
  );

  /// 单值和区间共用游标、焦点框、提示与 DPI 规则。端点选择与拖动仍只由基础滑块处理。
  static Widget _surface(
    BuildContext context,
    Axis orientation,
    Color? color,
    bool showValue,
    Widget Function(SliderBuilder) build, {
    bool range = false,
  }) {
    final skin = ControlSkin.of(context);
    final vertical = orientation == .vertical;
    final dpr = skin.classic ? MediaQuery.maybeDevicePixelRatioOf(context) ?? 1 : 1.0;
    final motion = !skin.classic && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final accent = skin.contrast ? skin.ink : color ?? (skin.classic ? skin.hotEdge : skin.accent);
    final rail = skin.contrast ? skin.muted : Color(skin.dark ? 0xff888888 : 0xff9a9a9a);
    // 窗口里的凹槽比端点行程多出半个游标。它属于整块表面，数值变化不更新轨道宽度。
    return CustomPaint(
      painter: skin.classic ? _TrackBar(dpr, vertical, skin.dark) : null,
      child: build(
        (_, state) => .new(
          trackHeight: skin.aero ? _AeroThumb.trackHeight : _Thumb.trackHeight,
          thumbSize: skin.classic ? (dpr < 1.5 ? 27 : 39) / dpr : 24,
          minHeight: skin.classic ? 24 : 32,
          settleDuration: motion ? const .new(milliseconds: 80) : .zero,
          style: .new(
            cursor: SystemMouseCursors.basic,
            opacity: state.disabled && !skin.classic && !skin.contrast ? .45 : 1,
            // 区间端点各有自己的 Focus。外框声明焦点变体会凭空多出第三个 Tab 落点。
            onFocusVisible: range ? null : skin.innerFocus,
          ),
          rail: skin.classic ? null : Div(style: .new(bgColor: rail)),
          fill: skin.classic && !range ? null : Div(style: .new(bgColor: state.disabled ? rail : accent)),
          thumbBuilder: (_, index) {
            Widget mark(Widget child) =>
                range && state.isThumbFocused(index) ? Div(style: skin.innerFocus, child: child) : child;
            final hovered = state.isThumbHovered(index);
            final pressed = state.isThumbPressed(index);
            if (skin.classic) {
              final tone = pressed || state.disabled
                  ? Color(skin.dark ? 0xff666666 : 0xffcccccc)
                  : hovered
                  ? Color(skin.dark ? 0xfff5f5f5 : 0xff171717)
                  : accent;
              return mark(CustomPaint(painter: _TrackBar(dpr, vertical, skin.dark, thumb: tone)));
            }
            final tone = state.disabled
                ? rail
                : pressed
                ? skin.muted
                : hovered
                ? skin.ink
                : accent;
            return mark(
              CustomPaint(painter: skin.aero && !skin.contrast ? _AeroThumb(tone, vertical) : _Thumb(tone, vertical)),
            );
          },
          valueLabelBuilder: !showValue
              ? null
              : (_, _, text) => Div(
                  style: .new(transform: vertical ? const .translate(34, 0) : const .translate(0, -30)),
                  child: Div(
                    style: .new(
                      bgColor: skin.paper,
                      border: .all(borderColor: skin.edge),
                    ),
                    child: Padding(
                      padding: const .symmetric(horizontal: 7, vertical: 3),
                      child: Text(text, style: .new(fontSize: 12, color: skin.ink)),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// 双游标区间滑块。两个端点分别可用 Tab 和方向键调整；[values] 从小到大排列。
/// [commitOnEnd] 让昂贵的筛选或图表只在松开时提交，拖动时仍会在本地预览。
class const WinRangeSlider({
  super.key,
  required final List<double> values,
  required final ValueChanged<List<double>>? onChanged,
  final ValueChanged<List<double>>? onChangeEnd,
  final double min = 0,
  final double max = 100,
  final double? step,
  final bool disableSwap = true,
  final bool commitOnEnd = false,
  final Color? color,
  final bool showValue = true,
  final Axis orientation = .horizontal,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    assert(values.length == 2, '区间滑块需要两个端点');
    return WinSlider._surface(
      context,
      orientation,
      color,
      showValue,
      (builder) => base.Slider<List<double>>.range(
        value: values,
        min: min,
        max: max,
        step: step,
        focusNode: focusNode,
        disabled: onChanged == null,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
        orientation: orientation,
        disableSwap: disableSwap,
        commitOnEnd: commitOnEnd,
        builder: builder,
      ),
      range: true,
    );
  }
}

// 命中盒由基础滑块分配，滑块图案始终沿轨道居中。
extension on Size {
  Rect _thumbBounds(bool vertical) =>
      .fromCenter(center: center(.zero), width: vertical ? width : 8, height: vertical ? 8 : height);
}
