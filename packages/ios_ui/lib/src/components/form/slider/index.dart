import 'package:core_widgets/base_widgets.dart' show Slider;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../skin/thumb/index.dart';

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
    this.commitOnEnd = false,
    this.activeColor,
    this.track,
    this.trackHeight,
    this.focusNode,
    this.valueLabelFormat,
    this.style,
  }) : assert(value == null || modelValue == null),
       assert(trackHeight == null || trackHeight > 0 && trackHeight < double.infinity),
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

  /// 开启后拖动只预览，正常松手才写入；取消时保留原值。
  final bool commitOnEnd;

  /// 已选轨道颜色，默认使用主题强调色。
  final Color? activeColor;

  /// 完整轨道视图，例如取色器的渐变色带。传入时不再叠加 [activeColor]。
  /// 自定义色带可通过 Directionality 判断低值端是否在右侧。
  final Widget? track;

  /// 可见轨道高度。不会缩小滑块的触摸区域。
  final double? trackHeight;

  /// 调用方管理的焦点节点。
  final FocusNode? focusNode;

  /// 为读屏输出带单位的数值，例如百分比。
  final String Function(double value)? valueLabelFormat;

  /// 控制交互区域的尺寸与样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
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
      commitOnEnd: commitOnEnd,
      focusNode: focusNode,
      valueLabelDisplay: .off,
      valueLabelFormat: format == null ? null : (value, _) => format(value),
      builder: _SliderSkin.of(context, min, max, activeColor, style, track: track, trackHeight: trackHeight),
    );
  }
}

/// 由两个端点确定一个区间。拖动、焦点、键盘和读屏复用 [Slider.range]。
class CupertinoRangeSlider extends StatelessWidget {
  /// 两个值使用同一单位。默认选中整个区间，拖动时两个端点不能互相穿过。
  const CupertinoRangeSlider({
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
    this.disableSwap = true,
    this.commitOnEnd = false,
    this.activeColor,
    this.focusNode,
    this.valueLabelFormat,
    this.style,
  }) : assert(value == null || modelValue == null),
       assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step == null || step > 0 && step < double.infinity);

  /// 初始区间 `[lower, upper]`，按步长对齐、限制到范围内并排序。
  final List<double>? value;

  /// 双向模型，与 [value] 互斥。更新时请替换列表，不要原地修改。
  final ValueNotifier<List<double>>? modelValue;

  /// 提交有序区间、或双向模型从外部更新时通知。
  final ValueChanged<List<double>>? onChanged;

  /// 交互开始与正常结束时的区间。系统取消不会发送结束通知。
  final ValueChanged<List<double>>? onChangeStart, onChangeEnd;

  /// 有限的数值范围。两端相等时不可调节。
  final double min, max;

  /// 省略时连续调节。
  final double? step;

  /// 同时禁用两个端点。
  final bool disabled;

  /// 设为 false 允许穿过另一端，拖动中的端点会自动交换身份。
  final bool disableSwap;

  /// 按下拖动时只显示预览，正常松手时才提交新值。适用于耗时的筛选、裁剪等操作。
  final bool commitOnEnd;

  /// 区间内的轨道颜色。默认使用主题强调色。
  final Color? activeColor;

  /// 下限的焦点节点由调用方管理，上限由控件管理。
  final FocusNode? focusNode;

  /// 端点读屏文案，索引 0 表示下限，1 表示上限。
  final String Function(double value, int index)? valueLabelFormat;

  /// 交互区域的尺寸与样式。
  final Style? style;

  @override
  Widget build(BuildContext context) => Slider<List<double>>.range(
    value: value,
    modelValue: modelValue,
    onChanged: onChanged,
    onChangeStart: onChangeStart,
    onChangeEnd: onChangeEnd,
    min: min,
    max: max,
    step: step,
    disabled: disabled,
    disableSwap: disableSwap,
    commitOnEnd: commitOnEnd,
    focusNode: focusNode,
    valueLabelDisplay: .off,
    valueLabelFormat: valueLabelFormat,
    builder: _SliderSkin.of(context, min, max, activeColor, style),
  );
}

/// 单值、双端点共用材质与尺寸。按端点取预览值，只有当前操作的滑钮抬起。
abstract final class _SliderSkin {
  static SliderBuilder of(
    BuildContext context,
    double min,
    double max,
    Color? activeColor,
    Style? style, {
    Widget? track,
    double? trackHeight,
  }) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final thumb = modern ? const Size(38, 24) : const Size.square(28);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    return (_, state) {
      final values = state.previewValues;
      return .new(
        style: Style(
          cursor: state.disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
          onDisabled: .new(opacity: .42),
        ).merge(style),
        thumbSize: thumb.width,
        trackHeight: trackHeight ?? (modern ? 6 : 4),
        settleDuration: reduce ? .zero : const .new(milliseconds: 120),
        rail:
            track ??
            Div(
              style: .new(borderRadius: .circular(999), bgColor: .new(vars.isDark ? 0xff39393d : 0xffe5e5ea)),
            ),
        fill: track != null
            ? null
            : Div(
                style: .new(borderRadius: .circular(999), bgColor: activeColor ?? vars.primary),
              ),
        thumbBuilder: (_, index) => Center(
          child: ControlThumb(
            modern: modern,
            pressed: state.isThumbPressed(index),
            progress: min == max ? 0 : (values[index] - min) / (max - min),
            focused: state.isThumbFocused(index),
            size: thumb,
          ),
        ),
      );
    };
  }
}
