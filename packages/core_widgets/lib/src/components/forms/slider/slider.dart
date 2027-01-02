import 'dart:math' as math;

import 'package:collection/collection.dart' show lowerBound;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;

import '../../app/index.dart' show Components, Tokens;
import '../form/index.dart' show FormModelValueMixin;

part 'state.dart';
part 'theme.dart';

/// 数值浮层的显示方式。
enum SliderValueLabelDisplay { off, auto, on }

/// 刻度的值和可选可见内容。
class const SliderMark({required final double value, final Object? label});

/// 单值用 `Slider<double>`，区间用 `Slider<List<double>>.range`。
///
/// 普通构造沿用平台预设，可通过 [SliderThemeData.builder] 替换绘制层。
/// [Slider.raw] 和 [Slider.rawRange] 不读取预设，由调用方提供 [SliderStyle]。
class Slider<D> extends ModelValue<D> {
  /// 单值模型为 double；省略值时从 min 开始。
  const Slider({
    super.key,
    double? value,
    super.modelValue,
    super.onChanged,
    this.min = 0,
    this.max = 100,
    this.step,
    this.buffer,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.onChangeStart,
    this.onChangeEnd,
    this.marks = false,
    this.valueLabelDisplay = .auto,
    this.valueLabelFormat,
    this.orientation = .horizontal,
    this.relativeDrag = false,
    this.commitOnEnd = false,
  }) : assert(0.0 is D),
       assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step == null || step > 0 && step < double.infinity),
       assert(marks is bool || marks is List<SliderMark>),
       _rawStyle = null,
       disableSwap = false,
       isRange = false,
       super(value: value == null ? null : value as D);

  /// 自绘单值滑块。保留数值绑定、吸附、手势、焦点和读屏，不读取 [Tokens.slider] 或添加定位动效。
  ///
  /// [builder] 只需返回想绘制的层，返回空的 [SliderStyle] 时只保留交互。
  /// [trackHeight] 是轨道厚度，[SliderStyle.thumbSize] 是端点占位边长（默认 20）。
  /// 更大的热区可通过 [style] 指定。刻度文字由 [SliderStyle.markBuilder] 自行绘制。
  const Slider.raw({
    super.key,
    required SliderBuilder builder,
    double trackHeight = 4,
    double? value,
    super.modelValue,
    super.onChanged,
    this.min = 0,
    this.max = 100,
    this.step,
    this.buffer,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.onChangeStart,
    this.onChangeEnd,
    this.marks = false,
    this.valueLabelDisplay = .auto,
    this.valueLabelFormat,
    this.orientation = .horizontal,
    this.relativeDrag = false,
    this.commitOnEnd = false,
  }) : assert(0.0 is D),
       assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step == null || step > 0 && step < double.infinity),
       assert(marks is bool || marks is List<SliderMark>),
       assert(trackHeight >= 0 && trackHeight < double.infinity),
       _rawStyle = (builder: builder, trackHeight: trackHeight),
       disableSwap = false,
       isRange = false,
       super(value: value == null ? null : value as D);

  /// 区间模型为 `List<double>`；省略值时选择整个区间。
  const Slider.range({
    super.key,
    List<double>? value,
    super.modelValue,
    super.onChanged,
    this.min = 0,
    this.max = 100,
    this.step,
    this.buffer,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.onChangeStart,
    this.onChangeEnd,
    this.marks = false,
    this.valueLabelDisplay = .auto,
    this.valueLabelFormat,
    this.orientation = .horizontal,
    this.relativeDrag = false,
    this.disableSwap = false,
    this.commitOnEnd = false,
  }) : assert(const <double>[] is D),
       assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step == null || step > 0 && step < double.infinity),
       assert(marks is bool || marks is List<SliderMark>),
       _rawStyle = null,
       isRange = true,
       super(value: value == null ? null : value as D);

  /// 自绘区间滑块。外观与尺寸规则见 [Slider.raw]，两端分别保留键盘焦点和读屏调节。
  /// 默认允许端点交叉，设置 [disableSwap] 后只允许移动到另一端。
  const Slider.rawRange({
    super.key,
    required SliderBuilder builder,
    double trackHeight = 4,
    List<double>? value,
    super.modelValue,
    super.onChanged,
    this.min = 0,
    this.max = 100,
    this.step,
    this.buffer,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.onChangeStart,
    this.onChangeEnd,
    this.marks = false,
    this.valueLabelDisplay = .auto,
    this.valueLabelFormat,
    this.orientation = .horizontal,
    this.relativeDrag = false,
    this.disableSwap = false,
    this.commitOnEnd = false,
  }) : assert(const <double>[] is D),
       assert(min > double.negativeInfinity && max < double.infinity && min <= max),
       assert(step == null || step > 0 && step < double.infinity),
       assert(marks is bool || marks is List<SliderMark>),
       assert(trackHeight >= 0 && trackHeight < double.infinity),
       _rawStyle = (builder: builder, trackHeight: trackHeight),
       isRange = true,
       super(value: value == null ? null : value as D);

  // 只有自绘构造指定轨道尺寸和构建器，二者始终成对出现。
  final ({SliderBuilder builder, double trackHeight})? _rawStyle;
  bool get _isRaw => _rawStyle != null;

  /// 交互区的样式。普通构造还可使用 [Style.vars] 中的 [Tokens.slider] 覆盖轨道和端点预设。
  final Style? style;

  /// 有限值区间；两端相等时禁止交互。
  final double min, max;

  /// 步长。null 为连续模式；显式 marks 列表且 step 为 null 时只选择刻度。
  final double? step;

  /// 与值使用相同单位的缓冲量。自绘时只定位 [SliderStyle.buffer]，不附加默认缓冲段。
  final double? buffer;

  /// 是否禁止交互和焦点请求。
  final bool disabled;

  /// 调用方持有的首个滑块焦点节点，区间另一端由组件管理。
  final FocusNode? focusNode;

  /// 开始时通知当前值。正常结束时，受控模式报告手势的最终请求值，其他模式报告提交值。
  final ValueChanged<D>? onChangeStart, onChangeEnd;

  /// false 不显示刻度，true 按步长生成，列表指定刻度。
  final Object marks;

  /// [SliderStyle.valueLabelBuilder] 的显示时机，默认在悬停、按压或键盘聚焦时显示。
  final SliderValueLabelDisplay valueLabelDisplay;

  /// 浮层和读屏共用的数值文本，index 是端点编号。
  final String Function(double value, int index)? valueLabelFormat;

  /// 水平时遵循文字方向，竖直时从下向上递增。
  final Axis orientation;

  /// 默认拖动时跟随指针位置。开启后只累加拖拽激活后的位移，轻点轨道仍可定位。
  final bool relativeDrag;

  /// 是否为双端点区间。
  final bool isRange;

  /// 两个端点相遇时阻止穿越，默认允许交换。
  final bool disableSwap;

  /// 为 true 时指针操作只更新预览，正常结束才写回模型。
  final bool commitOnEnd;

  // 水平和竖直共用同一条数轴，方向只影响屏幕坐标。
  double get _span => max - min;
  bool get _marksOnly => step == null && marks is List<SliderMark>;

  /// 步长和起点都可能含有小数或科学计数法，如 0.05 和 1e-6。
  int get _precision => math.max(_decimals(min), _decimals(step ?? 0));

  static int _decimals(double n) {
    if (n == n.truncateToDouble()) return 0;
    final parts = n.toString().split('e');
    final fraction = parts.first.split('.').elementAtOrNull(1)?.length ?? 0;
    return math.max(0, fraction - (parts.length == 1 ? 0 : int.parse(parts.last)));
  }

  /// 等距选较大值。先还原十进制中点，避免 0.15 离 0.1 看起来比离 0.2 更近。
  static double _closer(double x, double low, double high, [int? precision]) {
    if (x <= low) return low;
    if (x >= high) return high;
    final digits = precision ?? math.max(_decimals(low), _decimals(high));
    if (digits == 0 || digits >= 20) return x - low < high - x ? low : high;
    final midpoint = double.parse((low / 2 + high / 2).toStringAsFixed(digits + 1));
    return x < midpoint ? low : high;
  }

  /// 只吸附到当前档和下一档，末尾不足一个步长时 max 也是合法值。
  double _snap(double amount, int digits) {
    final unit = step;
    if (unit == null || amount == min || amount == max) return amount;
    final ticks = (amount - min) / unit;
    if (!ticks.isFinite) return amount;
    final lower = min + ticks.floorToDouble() * unit;
    final upper = math.min(max, lower + unit);
    final snapped = _closer(amount, lower, upper, upper == max ? math.max(digits, _decimals(max)) : digits);
    if (snapped == max || digits > 20) return snapped.clamp(min, max);
    return double.parse(snapped.toStringAsFixed(digits)).clamp(min, max);
  }

  /// 自定义刻度越界则忽略，重名取最后一项；极密的步长只抽样绘制，不影响吸附。
  List<SliderMark> _createMarks(int digits) {
    if (marks case final List<SliderMark> input) {
      final unique = {
        for (final mark in input)
          if (mark.value >= min && mark.value <= max) mark.value: mark,
      };
      return unique.values.toList()..sort((a, b) => a.value.compareTo(b.value));
    }
    final unit = step;
    if (marks != true || unit == null || !(_span / unit).isFinite) return const [];
    final count = (_span / unit).floorToDouble();
    final stride = math.max(1.0, (count / 1000).ceilToDouble());
    final result = <SliderMark>[];
    for (var i = 0.0; i <= count; i += stride) {
      final value = _snap((min + i * unit).clamp(min, max), digits);
      if (result.isEmpty || result.last.value != value) result.add(.new(value: value));
    }
    if (result.last.value != max) result.add(.new(value: max));
    return result;
  }

  @override
  // ignore: no_logic_in_create_state
  SliderState<D> createState() => Components.instance.createSliderState<D>();
}
