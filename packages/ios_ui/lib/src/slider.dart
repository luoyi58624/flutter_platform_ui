import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';
import 'thumb.dart';

/// 水平单值滑块。轨道点击、拖动、键盘步进和读屏调节由基础 [Slider] 处理。
class CupertinoSlider extends StatelessWidget {
  /// 默认连续调节 0 到 1；显式 [step] 使用与数值相同的单位。
  const CupertinoSlider({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.step,
    this.disabled = false,
    this.activeColor,
    this.focusNode,
    this.valueLabelFormat,
    this.style,
  }) : assert(value == null || modelValue == null),
       assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step == null || step > 0 && step < double.infinity);

  /// 初值，省略时从 [min] 开始。父级传入不同值时同步。
  final double? value;

  /// 双向模型，与 [value] 二选一。
  final ValueNotifier<double>? modelValue;

  /// 数值变化时回调。
  final ValueChanged<double>? onChanged;

  /// 开始调节时的值与正常结束时的最终值。
  final ValueChanged<double>? onChangeStart, onChangeEnd;

  /// 有限的数值范围。端点相等时不可调节。
  final double min, max;

  /// 步长，省略时连续调节。
  final double? step;

  /// 禁止调节和聚焦。
  final bool disabled;

  /// 已选轨道颜色，默认使用主题强调色。
  final Color? activeColor;

  /// 调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 为读屏输出带单位的数值，例如百分比。
  final String Function(double value)? valueLabelFormat;

  /// 控制交互区域的尺寸与样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final thumb = modern ? const Size(38, 24) : const Size.square(28);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final format = valueLabelFormat;
    return Slider<double>(
      value: value,
      modelValue: modelValue,
      onChanged: onChanged,
      onChangeStart: onChangeStart,
      onChangeEnd: onChangeEnd,
      min: min,
      max: max,
      step: step,
      disabled: disabled,
      focusNode: focusNode,
      valueLabelDisplay: .off,
      valueLabelFormat: format == null ? null : (value, _) => format(value),
      builder: (_, state) => .new(
        style: Style(
          cursor: state.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
          onDisabled: .new(opacity: .42),
        ).merge(style),
        thumbSize: thumb.width,
        trackHeight: modern ? 6 : 4,
        settleDuration: reduce ? .zero : const .new(milliseconds: 120),
        rail: Div(
          style: .new(borderRadius: .circular(999), bgColor: .new(vars.isDark ? 0xff39393d : 0xffe5e5ea)),
        ),
        fill: Div(
          style: .new(borderRadius: .circular(999), bgColor: activeColor ?? vars.primary),
        ),
        thumbBuilder: (_, index) => Center(
          child: ControlThumb(
            modern: modern,
            pressed: state.isThumbPressed(index),
            progress: min == max ? 0 : (state.previewValue - min) / (max - min),
            focused: state.isThumbFocused(index),
            size: thumb,
          ),
        ),
      ),
    );
  }
}
