part of 'slider.dart';

extension _SliderStyle<D> on SliderState<D> {
  /// 仅在没有自定义构建器时绘制默认轨道和端点。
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
}
