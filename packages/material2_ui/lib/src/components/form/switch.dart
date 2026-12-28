import 'dart:async';

import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show LoadingWidget, Switch;
import 'package:flutter_hooks/flutter_hooks.dart' show HookWidget, useMemoized, useValueNotifier;
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';
import '../data/list_tile.dart';

/// 开关轨道与滑块的独立样式，支持 onSelected、onDisabled 等状态。
@immutable
class M2SwitchThemeData {
  const M2SwitchThemeData({this.trackStyle, this.thumbStyle});

  /// 轨道的颜色、圆角和过渡，outline 可覆盖键盘焦点轮廓。
  final Style? trackStyle;

  /// 滑块的颜色、阴影和轮廓，iconColor 控制异步加载图标。
  final Style? thumbStyle;

  /// 按字段合并；未声明的字段保留原样。
  M2SwitchThemeData merge(M2SwitchThemeData? other) => other == null
      ? this
      : M2SwitchThemeData(
          trackStyle: trackStyle?.merge(other.trackStyle) ?? other.trackStyle,
          thumbStyle: thumbStyle?.merge(other.thumbStyle) ?? other.thumbStyle,
        );
}

/// Material 2 开关。拖动时滑块和轨道随行程变色，不提前提交值。
/// 基础 [Switch] 负责表单与异步确认；等待成功前滑块回到原位。
class M2Switch extends HookWidget {
  const M2Switch({
    super.key,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.themeData,
  }) : title = null,
       subtitle = null,
       assert(value == null || modelValue == null);

  /// 整行开关。标题、说明和滑块共用一个焦点和一次切换，横向拖动只从滑块区开始。
  /// 放在有宽度约束的容器中；需要独立操作的标题或按钮时改用 M2ListTile 和普通开关。
  const M2Switch.tile({
    super.key,
    required String this.title,
    this.subtitle,
    this.value,
    this.modelValue,
    this.onChanged,
    this.disabled = false,
    this.focusNode,
    this.style,
    this.themeData,
  }) : assert(value == null || modelValue == null);

  /// 整行模式的主标题。独立开关为 null。
  final String? title;

  /// 整行模式的补充说明，可随剩余宽度换行。
  final String? subtitle;

  /// 初始值；父级传入不同值时同步更新。
  final bool? value;

  /// 双向模型，由调用方释放，与 value 二选一。
  final ValueNotifier<bool>? modelValue;

  /// 返回 Future 时先等待确认，失败保留原值；不在样式层重复处理生命周期。
  final FutureOr<void> Function(bool)? onChanged;

  /// 禁止操作和聚焦。
  final bool disabled;

  /// 调用方持有的焦点，异步等待时保留。
  final FocusNode? focusNode;

  /// 热区样式，默认至少 48×48。
  final Style? style;

  /// 局部轨道与滑块样式，优先于祖先 M2SwitchThemeData 变量。
  final M2SwitchThemeData? themeData;

  @override
  Widget build(BuildContext context) {
    final link = useMemoized(LayerLink.new);
    final drag = useValueNotifier<double?>(null);
    return M2Theme.withDefaults(context, (context) {
      final theme = Div.of(context);
      final custom = theme.getVar<M2SwitchThemeData>(M2SwitchThemeData)?.merge(themeData) ?? themeData;
      final tint = custom?.thumbStyle?.onSelected?.bgColor ?? theme.secondary;
      final local = theme.getVar<Style>(M2Switch)?.merge(style) ?? style;
      final background = local?.bgColor ?? theme.currentBgColor;
      // 同色或低透明度的波纹仍需要可辨的反馈；不让透明度和波纹自身的 .16 相乘。
      final checkedInk = tint.a == 1 && tint != background ? tint : theme.currentColor;
      return Switch(
        value: value,
        modelValue: modelValue,
        onChanged: onChanged,
        disabled: disabled,
        focusNode: focusNode,
        drag: (extent: (size) => _dragExtent(size, link), preview: (position) => drag.value = position),
        style: Style(
          minWidth: 48,
          minHeight: 48,
          widthFactor: 1,
          heightFactor: 1,
          alignment: .center,
          clipBehavior: .none,
          cursor: disabled ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        ).merge(local),
        // 保留按下时的颜色；切换途中只跟随滑块位置，不把灰色余波突然染成紫色。
        itemBuilder: (item) =>
            item.withRipple(follow: link, followSpread: 12, opacity: .16, color: item.selected ? checkedInk : null),
        labelBuilder: title == null
            ? null
            : (indicator) => M2ListTile(title: title!, subtitle: subtitle, disabled: disabled, trailing: indicator),
        builder: (context, loading) {
          final indicator = _indicator(context, loading, link, drag, custom, local);
          return title == null ? indicator : SizedBox.square(dimension: 48, child: Center(child: indicator));
        },
      );
    });
  }

  // 沿用 el 的几何：圆心停在轨道边缘。静止时只露出一个半径，34 是可见宽度，不是布局宽度。
  static const _trackWidth = 24.0;
  static const _thumbSize = 20.0;
  static const _indicatorWidth = _trackWidth + _thumbSize;

  // 热区可以大于轨道；窄父级会反过来挤压轨道。复用波纹的布局信息，起拖时只读一次。
  static double _dragExtent(Size size, LayerLink link) =>
      (size.width.clamp(0.0, _indicatorWidth) - (link.leaderSize?.width ?? _thumbSize)).clamp(0.0, _indicatorWidth);

  // 过宽的主题滑块不能占满整条轨道；按指示器高度限宽，窄容器再留出至少五分之一的行程。
  static BoxConstraints _thumbBounds(BoxConstraints box) {
    if (box.maxWidth >= 25 && box.maxHeight >= 20) return const BoxConstraints(maxWidth: 20, maxHeight: 20);
    final side = (box.maxWidth * .8).clamp(0.0, box.maxHeight);
    return BoxConstraints(maxWidth: side, maxHeight: side);
  }

  /// 普通模式还原原版明暗配色，只有系统要求高对比度时才给滑块加分界线。
  Widget _indicator(
    BuildContext context,
    bool loading,
    LayerLink link,
    ValueNotifier<double?> drag,
    M2SwitchThemeData? custom,
    Style? local,
  ) {
    final theme = Div.of(context);
    final selected = theme.isSelected;
    final bg = local?.resolveEnvironment(context, selected: selected, disabled: disabled).bgColor;
    final surface = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    final luminance = surface.computeLuminance();
    final light = M2Contrast.prefersBlack(luminance);
    final highContrast = MediaQuery.highContrastOf(context);
    // 只在主题或状态变化时计算。滑块跨过轨道和卡面两种底色，半透明强调色须先合成实色。
    Color readable(Color color, double minimum) =>
        M2Contrast.readableInk(color, surface, luminance: luminance, minimum: minimum);
    // 仅给热区换底色时，原前景色可能与新底色同明暗。先选对前景，再按旧版透明度混色。
    final ink = bg == null || M2Contrast.isReadable(theme.currentColor.computeLuminance(), luminance, minimum: 3)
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
        width: _thumbSize,
        height: _thumbSize,
        alignment: .center,
        borderRadius: .circular(_thumbSize / 2),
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
    // 只让光晕所在的动画层订阅悬停。鼠标起拖上锁时退出悬停，不重建轨道和滑块。
    double halo(BuildContext context) {
      if (disabled || loading || thumbFill.style.boxShadow != null) return 0;
      if (focus) return .16;
      return Div.of(context).hasHover ? .08 : 0;
    }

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
      width: _indicatorWidth,
      height: _thumbSize,
      // 位置和颜色共用一个进度。拖动当帧直达，松手或取消从最后的预览值续播。
      child: ValueListenableBuilder<double?>(
        valueListenable: drag,
        builder: (_, position, _) => TweenAnimationBuilder<double>(
          duration: position == null ? duration : .zero,
          curve: Curves.easeInOutSine,
          tween: Tween(end: position ?? (selected ? 1.0 : 0.0)),
          builder: (context, progress, _) {
            // 拖动取代悬停，不叠两层光晕，同一位置正拖和回拖的颜色一致。
            final opacity = position == null ? halo(context) : .16;
            final feedback = opacity == 0 ? null : Color.lerp(ink, thumbFill.on, progress)!.withValues(alpha: opacity);
            return Stack(
              alignment: .center,
              clipBehavior: .none,
              children: [
                SizedBox(width: _trackWidth, height: 14, child: trackFill.paint(progress, direction, rail)),
                Div(
                  style: .new(
                    alignment: AlignmentDirectional(progress * 2 - 1, 0).resolve(direction),
                    clipBehavior: .none,
                  ),
                  child: ConstraintsTransformBox(
                    constraintsTransform: _thumbBounds,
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
    return M2Contrast.prefersBlack(Color.alphaBlend(bg, surface).computeLuminance())
        ? const Color(0xff000000)
        : const Color(0xffffffff);
  }
}

/// 两端配色只在主题或状态改变时解析。将填色从静态 Div 分离，拖动不重建滑块内容、轮廓或表单。
class _SwitchFill {
  const _SwitchFill(this.style, this.off, this.on);

  final Style style;
  final Color off;
  final Color on;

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
class _SwitchSurface extends CustomPainter {
  const _SwitchSurface({required this.fill, required this.radius, required this.elevated, required this.halo});

  final Color? fill;
  final BorderRadius radius;
  final bool elevated;
  final Color? halo;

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
      for (final shadow in M2Shadow.thumb) {
        canvas.drawRRect(shape.shift(shadow.offset).inflate(shadow.spreadRadius), shadow.toPaint());
      }
    }
    if (fill case final color?) canvas.drawRRect(shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SwitchSurface old) =>
      fill != old.fill || radius != old.radius || elevated != old.elevated || halo != old.halo;
}
