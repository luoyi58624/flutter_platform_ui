import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Slider, SliderState;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useEffect, useMemoized;

import '../../../commons/shadow.dart';
import '../../feedback/tooltip/index.dart';

part 'm2.dart';
part 'm3.dart';

/// 单值和区间都直接使用基础滑块。通过 [Tokens.slider] 获取当前版本的外观。
typedef AndroidSlider<D> = Slider<D>;

/// 只组装轨道与端点的样式，基础滑块持有数值、布局、手势及语义。
abstract final class AndroidSliderStyle {
  static SliderStyle build(BuildContext context, SliderState state) {
    final theme = state.theme;
    final vars = Div.of(context);
    assert(
      theme.thumbSize!.width > 0 &&
          theme.thumbSize!.width.isFinite &&
          theme.thumbSize!.height > 0 &&
          theme.thumbSize!.height.isFinite,
    );
    final m3 = context.useM3;
    final active = state.disabled
        ? vars.currentColor.withValues(alpha: .38)
        : theme.color ?? (m3 ? vars.primary : vars.secondary);
    final inactive = state.disabled
        ? vars.currentColor.withValues(alpha: .12)
        : m3
        ? vars.secondaryContainer
        : active.withValues(alpha: .24);
    final radius = BorderRadius.circular(theme.trackHeight! / 2);
    Div track(Color color) => Div(
      style: .new(borderRadius: radius, bgColor: color),
    );
    return SliderStyle(
      style: Style(
        cursor: state.disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        onDisabled: m3 ? null : const .new(opacity: .5),
      ).merge(theme.style),
      thumbSize: m3 ? theme.thumbSize!.longestSide : theme.thumbSize!.shortestSide,
      minHeight: theme.height!,
      trackHeight: theme.trackHeight!,
      settleDuration: theme.settleDuration!,
      settleCurve: theme.settleCurve!,
      rail: track(inactive),
      fill: track(active),
      buffer: track(active.withValues(alpha: m3 ? .54 : .25)),
      markBuilder: (_, mark, selected) => Div(
        style: .new(
          width: m3 ? 4 : 2,
          height: m3 ? 4 : 2,
          borderRadius: .circular(2),
          bgColor: selected ? vars.currentBgColor : active,
        ),
      ),
      thumbBuilder: (_, index) => _SliderThumb(state: state, index: index, active: active),
    );
  }
}

/// 每个端点保留自己的提示浮层，退出动画不受卡片或滑块边界裁剪。
class const _SliderThumb({required final SliderState state, required final int index, required final Color active})
    extends HookWidget {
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
        popup.toggle();
      });
      return () => alive = false;
    }, [show]);
    final theme = Div.of(context);
    final config = theme.getVar<TooltipThemeData>(Tokens.tooltip);
    final m3 = context.useM3;
    final arrow = config?.arrow ?? !m3;
    final pressed = state.isThumbPressed(index);
    return AndroidTooltip(
      arrow: arrow,
      popupKey: key,
      triggers: {},
      message: state.valueText(index),
      placement: state.widget.orientation == .vertical ? .right : .top,
      spacing: 4 + (arrow ? 6 : 0),
      style: m3 ? null : _m2Tooltip(theme).merge(config?.style),
      transition: _SliderTooltipTransition(arrow),
      child: m3 ? _m3Handle(context, pressed) : _m2Handle(pressed),
    );
  }
}

/// 还原原生数值提示的 83/117 毫秒缩放，以及延后到 19% 才出现的文字。
class _SliderTooltipTransition extends PopupTransition {
  const _SliderTooltipTransition(this.arrow)
    : super(duration: const .new(milliseconds: 83), reverseDuration: const .new(milliseconds: 117));
  final bool arrow;

  double _scale(double value, bool reverse) =>
      reverse ? const FlippedCurve(Cubic(.4, 0, 1, 1)).transform(value) : Curves.decelerate.transform(value);

  @override
  Widget build(BuildContext context, animation, Widget child) {
    final edge = switch (Popup.watch(context)?.geometry?.direction) {
      .down => Alignment.topCenter,
      .left => Alignment.centerRight,
      .right => Alignment.centerLeft,
      _ => Alignment.bottomCenter,
    };
    // Popup 已逐帧驱动；缩放中心还需沿箭头方向向外移 6 个逻辑像素。
    final scale = _scale(animation.value, animation.status == .reverse);
    final shift = arrow ? (1 - scale) * 6 : 0.0;
    return Div(
      style: .new(transform: .matrix(scale, 0, 0, scale, edge.x * shift, edge.y * shift), transformOrigin: edge * 1.4),
      child: child,
    );
  }

  @override
  Widget buildContent(BuildContext context, animation, Widget child) => Div(
    style: .new(opacity: const Interval(.19, 1).transform(_scale(animation.value, animation.status == .reverse))),
    child: child,
  );
}
