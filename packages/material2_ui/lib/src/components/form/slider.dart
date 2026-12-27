import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show PopupBubble, Slider, SliderState, SliderValueLabelDisplay, Tooltip;
import 'package:flutter/widgets.dart' as flutter show Animation, Opacity, Transform;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useEffect, useMemoized;

import '../../commons/shadow.dart';
import '../../theme.dart';
import '../feedback/tooltip.dart' show M2TooltipThemeData;

/// 单值与区间滑块共用的尺寸、颜色和吸附外观。
@immutable
class M2SliderThemeData {
  const M2SliderThemeData({
    this.color,
    this.thumbSize,
    this.height,
    this.trackHeight,
    this.settleDuration,
    this.settleCurve,
  }) : assert(height == null || height >= 0 && height < double.infinity),
       assert(trackHeight == null || trackHeight >= 0 && trackHeight < double.infinity),
       assert(settleDuration == null || settleDuration >= Duration.zero);

  /// 默认使用辅助色。
  final Color? color;

  /// 滑块尺寸，默认 20×20，使用短边作为圆形标记直径。
  final Size? thumbSize;

  /// 交互区最小厚度，默认 48。
  final double? height;

  /// 轨道厚度，默认 4。
  final double? trackHeight;

  /// 吸附时间，默认 120 毫秒。
  final Duration? settleDuration;

  /// 吸附曲线，默认 easeOut。
  final Curve? settleCurve;

  /// 合并非空配置，局部主题不会清空祖先未覆盖的字段。
  M2SliderThemeData merge(M2SliderThemeData? other) => other == null
      ? this
      : M2SliderThemeData(
          color: other.color ?? color,
          thumbSize: other.thumbSize ?? thumbSize,
          height: other.height ?? height,
          trackHeight: other.trackHeight ?? trackHeight,
          settleDuration: other.settleDuration ?? settleDuration,
          settleCurve: other.settleCurve ?? settleCurve,
        );
}

/// Material 2 滑块，数值、手势、焦点与读屏全部交给基础 [Slider]。
class M2Slider<D> extends StatelessWidget {
  const M2Slider({
    super.key,
    double? value,
    this.modelValue,
    this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step,
    this.buffer,
    this.disabled = false,
    this.focusNode,
    this.onChangeStart,
    this.onChangeEnd,
    this.marks = false,
    this.valueLabelDisplay = .auto,
    this.valueLabelFormat,
    this.orientation = .horizontal,
    this.relativeDrag = false,
    this.commitOnEnd = false,
    this.style,
    this.themeData,
    this.controlKey,
  }) : assert(0.0 is D),
       assert(value == null || modelValue == null),
       _value = value,
       isRange = false,
       disableSwap = false;

  /// 双端点区间，使用 `M2Slider<List<double>>.range`。
  const M2Slider.range({
    super.key,
    List<double>? value,
    this.modelValue,
    this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step,
    this.buffer,
    this.disabled = false,
    this.focusNode,
    this.onChangeStart,
    this.onChangeEnd,
    this.marks = false,
    this.valueLabelDisplay = .auto,
    this.valueLabelFormat,
    this.orientation = .horizontal,
    this.relativeDrag = false,
    this.commitOnEnd = false,
    this.disableSwap = false,
    this.style,
    this.themeData,
    this.controlKey,
  }) : assert(const <double>[] is D),
       assert(value == null || modelValue == null),
       _value = value,
       isRange = true;

  final Object? _value;

  /// 初始值，后续传入不同值时由基础模型同步。
  D? get value => _value as D?;

  /// 双向模型，与 value 二选一。
  final ValueNotifier<D>? modelValue;

  /// 已提交值的变化通知。
  final ValueChanged<D>? onChanged;

  /// 可选取值区间。
  final double min, max;

  /// null 连续取值；否则沿步长吸附。
  final double? step;

  /// 缓冲值。
  final double? buffer;

  /// 禁止交互与焦点请求。
  final bool disabled;

  /// 首个端点的外部焦点节点。
  final FocusNode? focusNode;

  /// 指针调节开始与正常结束时通知。
  final ValueChanged<D>? onChangeStart, onChangeEnd;

  /// true 按步长生成刻度，列表可传 SliderMark。
  final Object marks;

  /// 数值浮层显示方式。
  final SliderValueLabelDisplay valueLabelDisplay;

  /// 提示和读屏共用的数值格式。
  final String Function(double value, int index)? valueLabelFormat;

  /// 竖向从下向上递增，横向遵循文字方向。
  final Axis orientation;

  /// 起拖后按位移增减，不跳到初始指针落点。
  final bool relativeDrag;

  /// 只预览，直到正常松手才提交值。
  final bool commitOnEnd;

  /// 区间端点相遇时禁止交换。
  final bool disableSwap;

  /// 是否为区间模式。
  final bool isRange;

  /// 交互区域局部样式。
  final Style? style;

  /// 局部外观配置，覆盖祖先 M2SliderThemeData。
  final M2SliderThemeData? themeData;

  /// 需要程序化预览、提交或读取端点状态时使用基础控制键。
  final GlobalKey<SliderState<D>>? controlKey;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    if (isRange) {
      return Slider<D>.range(
        key: controlKey,
        value: _value as List<double>?,
        modelValue: modelValue,
        onChanged: onChanged,
        min: min,
        max: max,
        step: step,
        buffer: buffer,
        disabled: disabled,
        focusNode: focusNode,
        onChangeStart: onChangeStart,
        onChangeEnd: onChangeEnd,
        marks: marks,
        valueLabelDisplay: valueLabelDisplay,
        valueLabelFormat: valueLabelFormat,
        orientation: orientation,
        relativeDrag: relativeDrag,
        disableSwap: disableSwap,
        commitOnEnd: commitOnEnd,
        builder: _skin,
      );
    }
    return Slider<D>(
      key: controlKey,
      value: _value as double?,
      modelValue: modelValue,
      onChanged: onChanged,
      min: min,
      max: max,
      step: step,
      buffer: buffer,
      disabled: disabled,
      focusNode: focusNode,
      onChangeStart: onChangeStart,
      onChangeEnd: onChangeEnd,
      marks: marks,
      valueLabelDisplay: valueLabelDisplay,
      valueLabelFormat: valueLabelFormat,
      orientation: orientation,
      relativeDrag: relativeDrag,
      commitOnEnd: commitOnEnd,
      builder: _skin,
    );
  });

  /// 外观只读取基础端点状态，不维护第二套拖动或选择模型。
  SliderStyle _skin(BuildContext context, SliderState state) {
    final vars = Div.of(context);
    final config = M2SliderThemeData(
      color: vars.secondary,
      thumbSize: Size.square(20),
      height: 48,
      trackHeight: 4,
      settleDuration: Duration(milliseconds: 120),
      settleCurve: Curves.easeOut,
    ).merge(vars.getVar<M2SliderThemeData>(M2SliderThemeData)).merge(themeData);
    assert(
      config.thumbSize!.width > 0 &&
          config.thumbSize!.width.isFinite &&
          config.thumbSize!.height > 0 &&
          config.thumbSize!.height.isFinite,
    );
    final active = state.disabled ? vars.currentColor.withValues(alpha: .38) : config.color!;
    final radius = BorderRadius.circular(config.trackHeight! / 2);
    return SliderStyle(
      style: Style(
        cursor: state.disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        onDisabled: Style(opacity: .5),
      ).merge(vars.getVar<Style>(M2Slider)).merge(style),
      thumbSize: config.thumbSize!.shortestSide,
      minHeight: config.height!,
      trackHeight: config.trackHeight!,
      settleDuration: config.settleDuration!,
      settleCurve: config.settleCurve!,
      rail: Div(
        style: Style(
          borderRadius: radius,
          bgColor: state.disabled ? vars.currentColor.withValues(alpha: .12) : active.withValues(alpha: .24),
        ),
      ),
      fill: Div(
        style: Style(borderRadius: radius, bgColor: active),
      ),
      buffer: Div(
        style: Style(borderRadius: radius, bgColor: active.withValues(alpha: .25)),
      ),
      markBuilder: (_, mark, selected) => Div(
        style: Style(width: 2, height: 2, borderRadius: .circular(1), bgColor: selected ? vars.currentBgColor : active),
      ),
      thumbBuilder: (_, index) => _SliderThumb(state: state, index: index, active: active, config: config),
    );
  }
}

/// 每个端点保留自己的提示浮层，退出动画不受卡片或滑块边界裁剪。
class _SliderThumb extends HookWidget {
  const _SliderThumb({required this.state, required this.index, required this.active, required this.config});

  final SliderState state;
  final int index;
  final Color active;
  final M2SliderThemeData config;

  @override
  Widget build(BuildContext context) {
    final key = useMemoized(() => GlobalKey<PopupState>());
    final show = state.showValueLabel(index);
    useEffect(() {
      var alive = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!alive) return;
        final popup = key.currentState;
        if (popup == null || popup.isOpen == show) return;
        if (show) {
          popup.open();
        } else {
          popup.close();
        }
      });
      return () => alive = false;
    }, [show]);
    final theme = Div.of(context);
    final arrow = theme.getVar<M2TooltipThemeData>(M2TooltipThemeData)?.arrow ?? true;
    final pressed = state.isThumbPressed(index);
    return Tooltip(
      popupKey: key,
      triggers: {},
      message: state.valueText(index),
      placement: state.widget.orientation == .vertical ? .right : .top,
      spacing: 4 + (arrow ? 6 : 0),
      popupBuilder: (context, child) => _bubble(context, arrow, child),
      transition: _SliderTooltipTransition(arrow),
      child: Stack(
        clipBehavior: .none,
        children: [
          Positioned.fill(
            child: OverflowBox(
              minWidth: 50,
              maxWidth: 50,
              minHeight: 50,
              maxHeight: 50,
              child: Div(
                style: Style(
                  width: 50,
                  height: 50,
                  borderRadius: .circular(25),
                  bgColor: active.withValues(alpha: .14),
                  opacity: pressed ? 1 : 0,
                  transform: Transform.scale(pressed ? 1 : .4),
                  transition: [Transition.all(Duration(milliseconds: 150), Curves.ease)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Div(
              style: Style(
                bgColor: active,
                borderRadius: .circular(config.thumbSize!.shortestSide / 2),
                boxShadow: M2Shadow.thumb,
                outline: state.isThumbFocused(index)
                    ? Outline(outlineColor: config.color, outlineWidth: 2, outlineOffset: 2)
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(BuildContext context, bool arrow, Widget child) {
    final theme = Div.of(context);
    final dark = theme.isDark;
    return PopupBubble(
      arrow: arrow,
      size: 6,
      radius: .circular(4),
      color: Color.alphaBlend(
        (dark ? theme.white : theme.black).withAlpha(153),
        (dark ? theme.bgColor : theme.white).withAlpha(229),
      ),
      child: Div(
        style: Style(
          minWidth: 32,
          minHeight: 32,
          widthFactor: 1,
          heightFactor: 1,
          alignment: .center,
          padding: EdgeInsets.symmetric(horizontal: 12),
          color: dark ? theme.black : theme.white,
          fontSize: 14,
          fontWeight: .w400,
          letterSpacing: .25,
          lineHeight: 20 / 14,
        ),
        child: child,
      ),
    );
  }
}

/// 还原原生数值提示的 83/117 毫秒缩放，以及延后到 19% 才出现的文字。
class _SliderTooltipTransition extends PopupTransition {
  const _SliderTooltipTransition(this.arrow)
    : super(duration: const Duration(milliseconds: 83), reverseDuration: const Duration(milliseconds: 117));
  final bool arrow;

  double _scale(flutter.Animation<double> animation) => animation.status == .reverse
      ? FlippedCurve(Cubic(.4, 0, 1, 1)).transform(animation.value)
      : Curves.decelerate.transform(animation.value);

  @override
  Widget build(BuildContext context, flutter.Animation<double> animation, Widget child) => AnimatedBuilder(
    animation: animation,
    builder: (context, _) {
      final edge = switch (Popup.watch(context)?.geometry?.direction) {
        .down => Alignment.topCenter,
        .left => Alignment.centerRight,
        .right => Alignment.centerLeft,
        _ => Alignment.bottomCenter,
      };
      return flutter.Transform.scale(
        alignment: edge * 1.4,
        origin: arrow ? Offset(edge.x, edge.y) * 6 : null,
        scale: _scale(animation),
        child: child,
      );
    },
  );

  @override
  Widget buildContent(BuildContext context, flutter.Animation<double> animation, Widget child) => AnimatedBuilder(
    animation: animation,
    builder: (_, _) => flutter.Opacity(opacity: Interval(.19, 1).transform(_scale(animation)), child: child),
  );
}
