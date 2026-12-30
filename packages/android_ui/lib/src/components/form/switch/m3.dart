part of 'index.dart';

extension on AndroidSwitch {
  // 轨道两端的圆心相距 20。受窄父级约束时，行程与轨道等比例缩小。
  double _m3Travel(Size size) => size.width.clamp(0.0, 52.0) * 20 / 52;

  /// 位置、轨道描边和滑块尺寸共用拖动进度，不提前改变值或重新创建基础开关。
  Widget _m3Indicator(
    BuildContext context,
    bool loading,
    LayerLink link,
    ValueNotifier<double?> drag,
    SwitchThemeData? theme,
  ) {
    final vars = Div.of(context);
    final selected = vars.isSelected;
    final pressed = !disabled && !loading && vars.hasTap;
    final focus = !disabled && !loading && vars.hasFocusVisible;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final line = disabled ? vars.textColor.withValues(alpha: .12) : vars.outline;
    final track = _fill(
      context,
      const .new(),
      theme?.trackStyle,
      off: disabled ? vars.surfaceContainer : vars.surfaceContainerHighest,
      on: disabled ? line : vars.primary,
    );
    final thumb = _fill(
      context,
      const .new(),
      theme?.thumbStyle,
      off: disabled
          ? vars.textColor.withValues(alpha: .38)
          : pressed || focus
          ? vars.iconColor
          : vars.outline,
      on: disabled ? vars.bgColor : vars.onFill(track.on),
    );
    return FittedBox(
      fit: .scaleDown,
      child: SizedBox(
        width: 52,
        height: 32,
        child: ValueListenableBuilder<double?>(
          valueListenable: drag,
          builder: (_, position, _) => TweenAnimationBuilder<double>(
            duration: reduced || position != null ? .zero : const .new(milliseconds: 200),
            curve: Curves.easeOutCubic,
            tween: Tween(end: position ?? (selected ? 1.0 : 0.0)),
            builder: (context, t, _) {
              final dragging = position != null;
              final size = pressed || dragging ? 28.0 : 16 + 8 * t;
              final fill = Color.lerp(track.off, track.on, t);
              final dot = Color.lerp(thumb.off, thumb.on, t)!;
              return Stack(
                alignment: AlignmentDirectional(t * 2 - 1, 0),
                clipBehavior: .none,
                children: [
                  Positioned.fill(
                    child: Div(
                      selected: selected,
                      disabled: disabled,
                      style: Style(
                        bgColor: fill,
                        borderRadius: .circular(16),
                        border: .all(
                          borderWidth: 2,
                          borderColor: line.withValues(alpha: line.a * (1 - t)),
                          align: .inside,
                        ),
                        outline: focus ? .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: 2) : null,
                      ).merge(track.style),
                    ),
                  ),
                  // 锚定固定的 32×32 圆心，按压时变径也不会推动波纹。
                  CompositedTransformTarget(
                    link: link,
                    child: SizedBox.square(
                      dimension: 32,
                      child: Center(
                        child: Div(
                          selected: selected,
                          disabled: disabled,
                          style: Style(
                            width: size,
                            height: size,
                            alignment: .center,
                            bgColor: dot,
                            borderRadius: .circular(14),
                            iconSize: 14,
                            iconColor: vars.onFill(dot),
                          ).merge(thumb.style),
                          child: loading ? const LoadingWidget(child: Div(child: Icons.refresh)) : null,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
