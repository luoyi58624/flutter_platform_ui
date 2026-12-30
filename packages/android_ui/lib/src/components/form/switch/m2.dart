part of 'index.dart';

extension on AndroidSwitch {
  /// 普通模式还原原版明暗配色，只有系统要求高对比度时才给滑块加分界线。
  Widget _indicator(
    BuildContext context,
    bool loading,
    LayerLink link,
    ValueNotifier<double?> drag,
    SwitchThemeData? custom,
    Style? local,
  ) {
    final theme = Div.of(context);
    final selected = theme.isSelected;
    final bg = local?.resolveEnvironment(context, selected: selected, disabled: disabled).bgColor;
    final surface = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    final luminance = surface.computeLuminance();
    final light = AndroidContrast.prefersBlack(luminance);
    final highContrast = MediaQuery.highContrastOf(context);
    // 只在主题或状态变化时计算。滑块跨过轨道和卡面两种底色，半透明强调色须先合成实色。
    Color readable(Color color, double minimum) =>
        AndroidContrast.readableInk(color, surface, luminance: luminance, minimum: minimum);
    // 仅给热区换底色时，原前景色可能与新底色同明暗。先选对前景，再按旧版透明度混色。
    final ink = bg == null || AndroidContrast.isReadable(theme.currentColor.computeLuminance(), luminance, minimum: 3)
        ? theme.currentColor
        : light
        ? theme.black
        : theme.white;
    final accent = surface == theme.secondary ? ink : theme.secondary;
    final active = Color.alphaBlend(readable(accent, highContrast ? 4.5 : 3), surface);
    Color track(Color color) => highContrast ? readable(color, 3.1) : color;
    final focus = !disabled && theme.hasFocusVisible;
    // 普通开关直接使用两个端点。仅有自定义样式时，依照 Div 的主题和断点顺序各求值一次。
    _SwitchFill fill(Style shape, Style? overrides, {required Color off, required Color on}) {
      if (overrides == null || disabled) return _SwitchFill(shape.merge(overrides), off, on);
      final colors = Style(
        bgColor: off,
        onSelected: .new(bgColor: on),
      ).merge(overrides);
      final normal = colors.resolveEnvironment(context);
      final checked = colors.resolveEnvironment(context, selected: true);
      // 颜色由行程控制，不能让静态 Div 再次叠加已解析的状态色。
      final shell = (selected ? checked : normal).copyWith(
        bgColor: null,
        onSelected: null,
        onDark: null,
        xs: null,
        sm: null,
        md: null,
        lg: null,
        xl: null,
      );
      // 填色绘制在 Div 下方，须分别带上两端的整体透明度，避免透明轨道重新显色。
      Color tone(Style state) {
        final color = state.bgColor!;
        final opacity = state.opacity;
        return opacity == null ? color : color.withValues(alpha: color.a * opacity.clamp(0.0, 1.0));
      }

      return _SwitchFill(shape.merge(shell), tone(normal), tone(checked));
    }

    final trackFill = fill(
      Style(
        borderRadius: .circular(7),
        onDisabled: .new(bgColor: ink.withValues(alpha: .12)),
        outline: focus ? .new(outlineColor: readable(active, 4.5), outlineWidth: 2, outlineOffset: 6) : null,
      ),
      custom?.trackStyle,
      off: track(ink.withValues(alpha: .32)),
      on: track(active.withValues(alpha: .54)),
    );
    final thumbFill = fill(
      Style(
        width: AndroidSwitch._thumbSize,
        height: AndroidSwitch._thumbSize,
        alignment: .center,
        borderRadius: .circular(AndroidSwitch._thumbSize / 2),
        onDisabled: .new(bgColor: light ? const .new(0xffbdbdbd) : const .new(0xff616161)),
        outline: !highContrast || disabled
            ? null
            : selected
            ? .new(outlineColor: surface, outlineWidth: 1.25)
            : const .new(outlineColor: .new(0xb3000000), outlineWidth: 1.25, align: .inside),
      ),
      custom?.thumbStyle,
      off: light
          ? const .new(0xfffafafa)
          : highContrast
          ? readable(const .new(0xffbdbdbd), 4.5)
          : const .new(0xffbdbdbd),
      on: active,
    );
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reducedMotion ? Duration.zero : const Duration(milliseconds: 250);
    final focused = focus && !loading && thumbFill.style.boxShadow == null;
    final rail = Div(selected: selected, disabled: disabled, style: trackFill.style);
    final face = Div(
      selected: selected,
      disabled: disabled,
      style: loading
          ? Style(iconColor: _loadingInk(selected ? thumbFill.on : thumbFill.off, surface)).merge(thumbFill.style)
          : thumbFill.style,
      child: loading
          ? LoadingWidget(
              child: Div(style: .new(iconSize: 16), child: Icons.refresh),
            )
          : null,
    );
    final elevated = !highContrast && thumbFill.style.boxShadow == null;
    final direction = Directionality.of(context);
    return SizedBox(
      width: AndroidSwitch._indicatorWidth,
      height: AndroidSwitch._thumbSize,
      // 位置和颜色共用一个进度。拖动当帧直达，松手或取消从最后的预览值续播。
      child: ValueListenableBuilder<double?>(
        valueListenable: drag,
        builder: (_, position, _) => TweenAnimationBuilder<double>(
          duration: position == null ? duration : .zero,
          curve: Curves.easeInOutSine,
          tween: Tween(end: position ?? (selected ? 1.0 : 0.0)),
          builder: (context, progress, _) {
            // 拖动取代悬停，不叠两层光晕，同一位置正拖和回拖的颜色一致。
            final opacity = position != null || focused ? .16 : 0.0;
            final feedback = opacity == 0 ? null : Color.lerp(ink, thumbFill.on, progress)!.withValues(alpha: opacity);
            return Stack(
              alignment: .center,
              clipBehavior: .none,
              children: [
                SizedBox(
                  width: AndroidSwitch._trackWidth,
                  height: 14,
                  child: trackFill.paint(progress, direction, rail),
                ),
                Div(
                  style: .new(
                    alignment: AlignmentDirectional(progress * 2 - 1, 0).resolve(direction),
                    clipBehavior: .none,
                  ),
                  child: ConstraintsTransformBox(
                    constraintsTransform: AndroidSwitch._thumbBounds,
                    child: CompositedTransformTarget(
                      link: link,
                      child: thumbFill.paint(progress, direction, face, elevated: elevated, halo: feedback),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 只在等待期间读取最终状态色。显式的 iconColor 仍由滑块样式覆盖。
  static Color _loadingInk(Color bg, Color surface) {
    return AndroidContrast.prefersBlack(Color.alphaBlend(bg, surface).computeLuminance())
        ? const Color(0xff000000)
        : const Color(0xffffffff);
  }
}

/// 两端配色只在主题或状态改变时解析。将填色从静态 Div 分离，拖动不重建滑块内容、轮廓或表单。
class const _SwitchFill(final Style style, final Color off, final Color on) {
  Widget paint(double progress, TextDirection direction, Div child, {bool elevated = false, Color? halo}) =>
      CustomPaint(
        painter: _SwitchSurface(
          fill: child.disabled ? null : Color.lerp(off, on, progress),
          radius: style.borderRadius?.resolve(direction) ?? .zero,
          elevated: elevated,
          halo: halo,
        ),
        child: child,
      );
}

/// 在同一张画布上按光晕、投影、填色的顺序绘制，位置和颜色共用当前帧进度。
class const _SwitchSurface({
  required final Color? fill,
  required final BorderRadius radius,
  required final bool elevated,
  required final Color? halo,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    if (halo case final color?) {
      canvas.drawCircle(bounds.center, size.shortestSide / 2 + 12, Paint()..color = color);
    }
    final shape = radius.toRRect(bounds);
    if (elevated) {
      // 使用固定逻辑像素的紧贴投影；场景光源会让同一滑钮在不同位置出现不同的投影偏移。
      for (final shadow in AndroidShadow.thumb) {
        canvas.drawRRect(shape.shift(shadow.offset).inflate(shadow.spreadRadius), shadow.toPaint());
      }
    }
    if (fill case final color?) canvas.drawRRect(shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SwitchSurface old) =>
      fill != old.fill || radius != old.radius || elevated != old.elevated || halo != old.halo;
}
