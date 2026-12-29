import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Slider, SliderState;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useEffect, useMemoized;

import '../../commons/shadow.dart';
import '../feedback/tooltip.dart';

/// 单值和区间都直接使用基础滑块。通过 [Tokens.slider] 获取 Material 2 外观。
typedef M2Slider<D> = Slider<D>;

/// 只组装轨道与端点的样式，基础滑块持有数值、布局、手势及语义。
abstract final class MaterialSliderStyle {
  static SliderStyle build(BuildContext context, SliderState state) {
    final theme = state.theme;
    final vars = Div.of(context);
    assert(
      theme.thumbSize!.width > 0 &&
          theme.thumbSize!.width.isFinite &&
          theme.thumbSize!.height > 0 &&
          theme.thumbSize!.height.isFinite,
    );
    final active = state.disabled ? vars.currentColor.withValues(alpha: .38) : theme.color ?? vars.secondary;
    final radius = BorderRadius.circular(theme.trackHeight! / 2);
    Div track(Color color) => Div(
      style: .new(borderRadius: radius, bgColor: color),
    );
    return SliderStyle(
      style: Style(
        cursor: state.disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        onDisabled: .new(opacity: .5),
      ).merge(theme.style),
      thumbSize: theme.thumbSize!.shortestSide,
      minHeight: theme.height!,
      trackHeight: theme.trackHeight!,
      settleDuration: theme.settleDuration!,
      settleCurve: theme.settleCurve!,
      rail: track(state.disabled ? vars.currentColor.withValues(alpha: .12) : active.withValues(alpha: .24)),
      fill: track(active),
      buffer: track(active.withValues(alpha: .25)),
      markBuilder: (_, mark, selected) => Div(
        style: .new(width: 2, height: 2, borderRadius: .circular(1), bgColor: selected ? vars.currentBgColor : active),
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
    final arrow = config?.arrow ?? true;
    final pressed = state.isThumbPressed(index);
    final ink = theme.isDark ? theme.white : theme.black;
    final base = theme.isDark ? theme.bgColor : theme.white;
    return M2Tooltip(
      arrow: arrow,
      popupKey: key,
      triggers: {},
      message: state.valueText(index),
      placement: state.widget.orientation == .vertical ? .right : .top,
      spacing: 4 + (arrow ? 6 : 0),
      style: Style(
        minWidth: 32,
        padding: .symmetric(horizontal: 12),
        bgColor: .alphaBlend(ink.withAlpha(153), base.withAlpha(229)),
        fontWeight: .w400,
        letterSpacing: .25,
      ).merge(config?.style),
      transition: _SliderTooltipTransition(arrow),
      child: Stack(
        alignment: .center,
        clipBehavior: .none,
        children: [
          Positioned(
            width: 50,
            height: 50,
            child: Div(
              style: .new(
                borderRadius: .circular(25),
                bgColor: active.withValues(alpha: .14),
                opacity: pressed ? 1 : 0,
                transform: .scale(pressed ? 1 : .4),
                transition: [.all(.new(milliseconds: 150), Curves.ease)],
              ),
            ),
          ),
          Positioned.fill(
            child: Div(
              style: .new(
                bgColor: active,
                borderRadius: .circular(state.theme.thumbSize!.shortestSide / 2),
                boxShadow: M2Shadow.thumb,
                outline: state.isThumbFocused(index)
                    ? Outline(outlineColor: active, outlineWidth: 2, outlineOffset: 2)
                    : null,
              ),
            ),
          ),
        ],
      ),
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
