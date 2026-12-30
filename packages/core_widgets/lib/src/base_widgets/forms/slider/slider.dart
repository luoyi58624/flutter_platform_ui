import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:core_widgets/widgets.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, listEquals;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPrimaryButton;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent, LogicalKeyboardKey;

import '../form/index.dart' show FormModelValueMixin;

part 'interaction.dart';
part 'layout.dart';
part 'scale.dart';

/// [Tokens.slider]：单值、区间滑块共用的尺寸与吸附动效。
@immutable
class const SliderThemeData({
  /// 交互区样式。
  final Style? style,

  /// 组装轨道、填充、刻度和端点的样式，不参与数值与事件处理。
  final SliderBuilder? builder,

  /// 激活色。
  final Color? color,

  /// 圆形滑块用短边作为直径。
  final Size? thumbSize,

  /// 交互区的最小厚度。
  final double? height,

  /// 轨道厚度。
  final double? trackHeight,

  /// 定位和松手吸附的时间。
  final Duration? settleDuration,

  /// 吸附曲线。
  final Curve? settleCurve,
}) implements ElMergeModel<SliderThemeData> {
  this
    : assert(height == null || height >= 0 && height < double.infinity),
      assert(trackHeight == null || trackHeight >= 0 && trackHeight < double.infinity),
      assert(settleDuration == null || settleDuration >= Duration.zero);

  @override
  SliderThemeData merge(SliderThemeData? other) => other == null
      ? this
      : .new(
          style: style?.merge(other.style) ?? other.style,
          builder: other.builder ?? builder,
          color: other.color ?? color,
          thumbSize: other.thumbSize ?? thumbSize,
          height: other.height ?? height,
          trackHeight: other.trackHeight ?? trackHeight,
          settleDuration: other.settleDuration ?? settleDuration,
          settleCurve: other.settleCurve ?? settleCurve,
        );
}

/// 数值浮层的显示方式。
enum SliderValueLabelDisplay { off, auto, on }

/// 刻度的值和可选可见内容。
class const SliderMark({required final double value, final Object? label});

/// 单值用 `Slider<double>`，区间用 `Slider<List<double>>.range`。
///
/// 默认绘制轨道、填充和圆形端点。[builder] 可完整替换外观，
/// 返回空的 [SliderStyle] 时只保留布局、焦点、读屏和手势。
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
    this.builder,
    this.style,
    this.themeData,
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
       assert(value == null || modelValue == null, 'value 与 modelValue 互斥，二选一'),
       disableSwap = false,
       isRange = false,
       _declaredValue = value;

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
    this.builder,
    this.style,
    this.themeData,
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
       assert(value == null || modelValue == null, 'value 与 modelValue 互斥，二选一'),
       isRange = true,
       _declaredValue = value;

  // 保留 const 构造和 double/List<double> 的参数上下文；在读取时转换到模型类型。
  final Object? _declaredValue;

  /// 整份替换交互区的外观，不影响轨道和端点。
  final Style? style;

  /// 局部尺寸和动效，优先于 [Tokens.slider]。
  final SliderThemeData? themeData;

  /// 构建轨道、滑块和数值浮层。
  final SliderBuilder? builder;

  @override
  D? get value => _declaredValue as D?;

  /// 有限值区间；两端相等时禁止交互。
  final double min, max;

  /// 步长。null 为连续模式；显式 marks 列表且 step 为 null 时只选择刻度。
  final double? step;

  /// 与值使用相同单位的缓冲量。
  final double? buffer;

  /// 是否禁止交互和焦点请求。
  final bool disabled;

  /// 调用方持有的首个滑块焦点节点，区间另一端由组件管理。
  final FocusNode? focusNode;

  /// 调节开始与正常结束时通知当前值。
  final ValueChanged<D>? onChangeStart, onChangeEnd;

  /// false 不显示刻度，true 按步长生成，列表指定刻度。
  final Object marks;

  /// 数值浮层的显示时机，默认在悬停、按压或键盘聚焦时显示。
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

  @override
  SliderState<D> createState() => SliderState<D>();
}

/// 单值和区间共用的数值逻辑。通过 GlobalKey 读写已提交值，也可以分阶段预览、提交或取消。
class SliderState<D> extends State<Slider<D>>
    with ModelValueMixin<Slider<D>, D>, FormModelValueMixin<Slider<D>, D>, SingleTickerProviderStateMixin {
  bool _setting = false, _skipNotification = false;

  bool _sameValue(D a, D b) => a is List && b is List ? listEquals(a, b) : a == b;

  @override
  D get defaultValue => (widget.isRange ? <double>[widget.min, widget.max] : widget.min) as D;

  @override
  D get initialValue => _normalizeModel(super.initialValue);

  @override
  D? coerceFormValue(Object? raw) => (widget.isRange ? raw is List : raw is num) ? _normalizeModel(raw) : null;

  /// 当前已提交的规范化值。
  @override
  D get value => _normalizeModel(super.value);

  @override
  void setValue(D next) {
    final normalized = _normalizeModel(next);
    if (_sameValue(normalized, value)) return;
    _setting = true;
    try {
      super.setValue(normalized);
    } finally {
      _setting = false;
    }
  }

  @override
  void receiveValue(D next) {
    final normalized = _normalizeModel(next);
    if (!_sameValue(normalized, value)) super.receiveValue(normalized);
  }

  @override
  void didChangeValue(D previous) {
    super.didChangeValue(previous);
    _skipNotification = !_setting && _sameValue(_normalizeModel(previous), value);
    if (!_setting && !_skipNotification) {
      _preview = null;
      _reset();
    }
  }

  @override
  void notifyChanged(D next) {
    if (_skipNotification) {
      _skipNotification = false;
      return;
    }
    super.notifyChanged(_normalizeModel(next));
  }

  int _activeIndex = 0;
  List<double>? _preview;
  late int _stepDigits = _gridPrecision();
  late List<SliderMark> _marks = List.unmodifiable(_createMarks());

  // 不绘制刻度、仅用来吸附时，拖动和动画都不需要逐项检查标签。
  bool? _hasLabels;
  bool get _hasMarkLabels => _hasLabels ??= marks.any((mark) => mark.label != null);

  D _model(List<double> values) => (widget.isRange ? List<double>.of(values) : values.first) as D;

  List<double> _valuesOf(Object? raw) {
    if (!widget.isRange) {
      return [_normalize(raw is num ? raw.toDouble() : widget.min)];
    }
    final list = raw is List ? raw : const [];
    return [
      _normalize(list.firstOrNull is num ? (list.first as num).toDouble() : widget.min),
      _normalize(list.elementAtOrNull(1) is num ? (list[1] as num).toDouble() : widget.max),
    ]..sort();
  }

  /// 模型写入、表单回填和指针交互共用同一套范围与步长规则。
  D _normalizeModel(Object? raw) => _model(_valuesOf(raw));

  /// 已提交的有序端点，单值模式只有一个元素。
  List<double> get values => _valuesOf(super.value);

  /// 尚未提交的吸附预览值；无操作时与 value 一致。
  D get previewValue => _model(_preview ?? values);

  /// 按端点读取预览值，单值模式只有一个元素。
  List<double> get previewValues => List<double>.unmodifiable(_preview ?? values);

  /// 当前操作的端点编号。
  int get activeThumbIndex => _activeIndex;

  /// 是否存在正在编辑的端点。
  bool get changing => _preview != null;

  /// 清洗后的刻度表，按数值升序。
  List<SliderMark> get marks => _marks;

  /// 当前有效禁用状态，包含退化区间。
  bool get disabled =>
      widget.disabled ||
      widget.min == widget.max ||
      !(widget.max - widget.min).isFinite ||
      (_marksOnly && marks.isEmpty);

  /// 开始调整指定端点。单值滑块使用索引 0。
  void beginChange(int index) {
    if (disabled || changing) return;
    final current = values;
    RangeError.checkValidIndex(index, current);
    setState(() {
      _activeIndex = index;
      _preview = current;
    });
    widget.onChangeStart?.call(value);
  }

  /// 应用边界、交换与步长约束，返回吸附前的位置供平台跟手显示。
  double updateChange(double amount) {
    final current = _preview;
    if (current == null || disabled) return values[_activeIndex];
    final previousIndex = _activeIndex;
    var raw = (amount.isFinite ? amount : widget.min).clamp(widget.min, widget.max);
    if (widget.isRange) {
      final other = current[1 - _activeIndex];
      if (widget.disableSwap) {
        raw = _activeIndex == 0 ? math.min(raw, other) : math.max(raw, other);
      } else if (_activeIndex == 0 ? raw > other : raw < other) {
        current[_activeIndex] = other;
        _activeIndex = 1 - _activeIndex;
      }
    }
    final snapped = _normalize(raw);
    if (previousIndex != _activeIndex || current[_activeIndex] != snapped) {
      setState(() => current[_activeIndex] = snapped);
      if (!widget.commitOnEnd) setValue(_model(current));
    }
    return raw;
  }

  /// 结束调节，延迟提交模式只在这里写入模型。
  void endChange() {
    final next = _preview;
    if (next == null) return;
    setState(() => _preview = null);
    if (widget.commitOnEnd) setValue(_model(next));
    widget.onChangeEnd?.call(value);
  }

  /// 放弃未提交的预览，不发送正常结束通知。
  void cancelChange() {
    if (changing) setState(() => _preview = null);
  }

  /// 一次完成调节，返回是否发生变化。交叉后的端点索引见 [activeThumbIndex]。
  bool adjust(int index, double next) {
    if (disabled || changing || _limit(index, next) == values[index]) return false;
    beginChange(index);
    updateChange(next);
    endChange();
    return true;
  }

  int _downIndex = 0;
  FocusNode? _ownedFocus;
  final _control = GlobalKey();
  FocusNode? _endFocus;
  FocusVisibility? _startVisibility;
  FocusVisibility? _endVisibility;
  double? _hoverAxis;
  VoidCallback? _stopObserving;
  late final _motion = AnimationController(vsync: this, value: 1);
  Offset _from = Offset.zero;
  Offset? _target;
  bool _touchDrag = false;
  List<double>? _rawValues;
  List<double> _displayValues = const [];
  int? _pointer;
  bool _pointerDown = false;
  double _width = 0;
  bool _downOnThumb = false;
  bool _active = false, _dragging = false;
  bool _tapping = false, _focusVisible = false;

  late SliderStyle _skin;

  /// 当前样式构建器可直接使用的合并结果。
  SliderThemeData get theme => _theme;
  late SliderThemeData _theme;

  SliderStyle _defaultStyle() {
    const base = SliderStyle();
    final accent = theme.color ?? const Color(0xff2861dd);
    return .new(
      style:
          theme.style ??
          const .new(
            cursor: SystemMouseCursors.click,
            onDisabled: .new(opacity: .45, cursor: SystemMouseCursors.forbidden),
          ),
      minHeight: theme.height ?? base.minHeight,
      trackHeight: theme.trackHeight ?? base.trackHeight,
      thumbSize: theme.thumbSize?.shortestSide ?? base.thumbSize,
      settleDuration: theme.settleDuration ?? base.settleDuration,
      settleCurve: theme.settleCurve ?? base.settleCurve,
      rail: const Div(
        style: .new(bgColor: .new(0xffc6d0df), borderRadius: .all(.circular(4))),
      ),
      buffer: const Div(
        style: .new(bgColor: .new(0xff99b7ee), borderRadius: .all(.circular(4))),
      ),
      fill: Div(
        style: .new(bgColor: accent, borderRadius: const .all(.circular(4))),
      ),
      thumbBuilder: (_, index) => Div(
        style: .new(
          bgColor: const .new(0xffffffff),
          borderRadius: const .all(.circular(100)),
          border: .all(borderWidth: isThumbPressed(index) ? 5 : 3, borderColor: accent),
          outline: isThumbFocused(index) || isThumbHovered(index)
              ? .new(outlineWidth: 3, outlineColor: accent.withValues(alpha: .35))
              : null,
        ),
      ),
    );
  }

  bool _desktop = false, _rtl = false;

  // 指针按下但拖动手势还未胜出时，仅高亮命中的端点。
  int get _activeThumb => _pointerDown && !_active ? _downIndex : _activeIndex;
  FocusNode get _focusNode => widget.focusNode ?? (_ownedFocus ??= FocusNode(debugLabel: 'Slider'));
  FocusNode _focusFor(int index) => index == 0 ? _focusNode : (_endFocus ??= FocusNode(debugLabel: 'Slider end'));

  /// 指定端点是否正被按压或拖动。
  bool isThumbPressed(int index) => !disabled && (_active || (_pointerDown && _tapping)) && _activeThumb == index;

  /// 指定端点是否需要显示键盘焦点指示。
  bool isThumbFocused(int index) {
    if (disabled) return false;
    if (!widget.isRange) return _focusVisible;
    final visibility = index == 0 ? _startVisibility : _endVisibility;
    return !_active && visibility!.value;
  }

  /// 指针是否悬停在指定端点上，而不是仅停留在轨道内。
  bool isThumbHovered(int index) {
    final x = _hoverAxis;
    return !disabled &&
        x != null &&
        _displayValues.length == (widget.isRange ? 2 : 1) &&
        _nearest(x) == index &&
        (x - _physical(_position(_displayValues[index]))).abs() <= _skin.thumbSize / 2;
  }

  bool _showValueLabel(int index) =>
      !disabled &&
      switch (widget.valueLabelDisplay) {
        .off => false,
        .on => true,
        .auto => isThumbPressed(index) || isThumbFocused(index) || isThumbHovered(index),
      };

  /// 当前端点是否应显示数值提示。外观可据此驱动独立浮层的进退场。
  bool showValueLabel(int index) {
    RangeError.checkValidIndex(index, previewValues);
    return _showValueLabel(index);
  }

  /// 端点当前预览值的格式化文本，与读屏和内联标签保持一致。
  String valueText(int index) => _valueText(index, previewValues[index]);

  /// 浮层和读屏共用数值格式；拖动期间浮层使用吸附后的预览值。
  String _valueText(int index, double value) =>
      widget.valueLabelFormat?.call(value, index) ??
      (value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toString());

  /// 单值滑块读取外层 Div 的状态；区间端点各自持有原生 Focus，独立观察来源。
  FocusVisibility? _bindThumb(FocusVisibility? old, int index) {
    final node = widget.isRange ? _focusFor(index) : null;
    if (identical(old?.node, node)) return old;
    old?.dispose();
    if (node == null) return null;
    return FocusVisibility(node)..addListener(_refresh);
  }

  @override
  void initState() {
    super.initState();
    _startVisibility = _bindThumb(null, 0);
    _endVisibility = _bindThumb(null, 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final desktop = defaultTargetPlatform.isDesktop;
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    if (desktop != _desktop || rtl != _rtl) _discardPointer();
    _desktop = desktop;
    _rtl = rtl;
  }

  @override
  void didUpdateWidget(covariant Slider<D> oldWidget) {
    if (widget.isRange != oldWidget.isRange || !identical(widget.focusNode, oldWidget.focusNode)) {
      _startVisibility = _bindThumb(_startVisibility, 0);
      _endVisibility = _bindThumb(_endVisibility, 1);
    }
    final scaleChanged =
        widget.min != oldWidget.min ||
        widget.max != oldWidget.max ||
        widget.step != oldWidget.step ||
        widget.marks != oldWidget.marks;
    if (scaleChanged) {
      _stepDigits = _gridPrecision();
      _marks = List.unmodifiable(_createMarks());
      _hasLabels = null;
    }
    if (disabled ||
        scaleChanged ||
        widget.isRange != oldWidget.isRange ||
        widget.orientation != oldWidget.orientation ||
        widget.relativeDrag != oldWidget.relativeDrag ||
        widget.commitOnEnd != oldWidget.commitOnEnd ||
        widget.disableSwap != oldWidget.disableSwap ||
        !identical(widget.modelValue, oldWidget.modelValue)) {
      _preview = null;
      _reset();
      if (widget.isRange != oldWidget.isRange) {
        _displayValues = const [];
        _activeIndex = _downIndex = 0;
      }
    }
    super.didUpdateWidget(oldWidget);
  }

  /// 宿主或方向切换时同步清理旧指针，不能让后续抬起事件提交预览。
  void _discardPointer() {
    if (_active) _preview = null;
    _reset();
  }

  @override
  void deactivate() {
    _discardPointer();
    super.deactivate();
  }

  @override
  void dispose() {
    _motion.dispose();
    _startVisibility?.dispose();
    _endVisibility?.dispose();
    _ownedFocus?.dispose();
    _endFocus?.dispose();
    super.dispose();
  }

  bool _refreshScheduled = false;

  /// 焦点节点在重建时换绑会同步失焦。等当前帧结束再刷新，避免让正在重建的宿主重新变脏。
  /// 延迟通知还可能晚于卸载，因此调度和执行时都检查 mounted。
  void _refresh() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_refreshScheduled) return;
      _refreshScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshScheduled = false;
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final shared = StyleContext(context).getVar<SliderThemeData>(Tokens.slider);
    _theme = shared?.merge(widget.themeData) ?? widget.themeData ?? const .new();
    _skin = (widget.builder ?? theme.builder)?.call(context, this) ?? _defaultStyle();
    final single = !widget.isRange;
    final style = widget.style ?? _skin.style ?? const Style();
    Widget host = Div(
      disabled: disabled,
      focusNode: single ? _focusNode : null,
      style: style.copyWith(
        width: style.width ?? (_vertical ? null : '100%'),
        userSelect: style.userSelect ?? UserSelect.none,
      ),
      event: _events(single),
      semantics: single ? Semantics(container: true, properties: _semantics(0)) : null,
      child: LayoutBuilder(builder: _layout),
    );
    if (_hasMarkLabels) {
      host = Padding(
        padding: _vertical ? const EdgeInsets.only(right: 24) : const EdgeInsets.only(bottom: 24),
        child: host,
      );
    }
    return host;
  }
}
