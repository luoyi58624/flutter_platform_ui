import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ContainerRenderObjectMixin;
import 'package:flutter/services.dart' show PhysicalKeyboardKey;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:android_ui/src/core.dart';

/// 在原视图上方绘制波纹。不复制视图，不接管点击、焦点或语义。
extension AndroidRippleExt on Div {
  /// 只开放 Style 的部位（如表格行、输入框）复用同一组反馈色，不添加手势。
  static Style feedback(Color ink, {double hoverOpacity = .04, double? pressOpacity, Color? background}) {
    Color tint(double opacity) {
      final color = ink.withValues(alpha: ink.a * opacity);
      return background == null ? color : Color.alphaBlend(color, background);
    }

    return Style(
      onHover: .new(bgColor: tint(hoverOpacity)),
      onTap: pressOpacity == null ? null : .new(bgColor: tint(pressOpacity)),
    );
  }

  /// 指针默认从落点扩散，键盘和 [center] 从中心扩散。[radius] 可指定固定半径。
  /// 默认沿视图圆角或路径裁剪，视图声明的裁剪方式优先于 [clipBehavior]。
  /// 默认沿用实际文字色。M2 悬停 / 按压为 4% / 25%，M3 为 8% / 10%。
  /// [color]、[hoverColor] 可分别换色，
  /// [opacity]、[hoverOpacity] 调整强度。[hoverRadius] 仅限制圆形悬停区。
  /// 视图已有悬停底色时不再叠加。[followColor] 允许播放中的波纹随颜色更新。
  /// [opacityFor] 可按目标按下时的状态覆盖 [opacity]。
  /// [foreground] 是波纹上方的居中装饰（如加载环），不参与布局、点击或读屏。
  ///
  /// [indicator] 将波纹对准选择标记；[follow] 让它跟随移动的滑块，
  /// [followSpread] 是滑块半径以外的留白。使用 [controller] 时由独立热区转发事件。
  Widget withRipple({
    Color? color,
    Color? hoverColor,
    double? hoverOpacity,
    double? hoverRadius,
    bool followColor = false,
    bool center = false,
    double? radius,
    double? opacity,
    double Function(DivElement target)? opacityFor,
    Clip clipBehavior = .hardEdge,
    GlobalKey? indicator,
    LayerLink? follow,
    double? followSpread,
    AndroidRippleController? controller,
    Widget? foreground,
  }) {
    assert(opacity == null || opacity >= 0 && opacity <= 1);
    assert(hoverOpacity == null || hoverOpacity >= 0 && hoverOpacity <= 1);
    assert(hoverRadius == null || hoverRadius > 0 && hoverRadius.isFinite);
    assert(radius == null || radius > 0 && radius.isFinite);
    assert(followSpread == null || follow != null && followSpread >= 0 && followSpread.isFinite);

    /// 只裁剪反馈层，阴影、边框、内容和命中范围由原视图自己处理。
    Widget overlay(DivElement host, List<_Wave> waves, Color? hover, Color? tint) {
      final style = host.currentStyle;
      final box = style.box;
      final circle = indicator != null || follow != null || hoverRadius != null;
      return Div(
        style: .new(
          margin: box.margin,
          direction: style.inheritedBox.direction,
          borderRadius: box.borderRadius,
          clipPath: box.clipPath,
          clipBehavior: box.clipBehavior ?? clipBehavior,
          transform: box.transform,
          transformOrigin: box.transformOrigin,
          bgColor: circle ? null : hover,
        ),
        child: !circle && waves.isEmpty
            ? null
            : LayoutBuilder(
                builder: (_, constraints) {
                  final size = constraints.biggest;
                  var origin = size.center(.zero);
                  var r = radius ?? size.bottomRight(.zero).distance / 2;
                  if (indicator?.currentContext?.findRenderObject() case final RenderBox marker when marker.hasSize) {
                    final box = host.renderObject;
                    origin = marker.localToGlobal(marker.size.center(.zero), ancestor: box) - box.selfHitRect.topLeft;
                    r = math.max(20, marker.size.shortestSide / 2);
                  } else if (follow != null) {
                    final leader = follow.leaderSize;
                    r = leader == null || followSpread == null ? 20 : leader.shortestSide / 2 + followSpread;
                  }
                  Widget place(Widget child, double radius, Key key) => Positioned(
                    key: key,
                    left: origin.dx - radius,
                    top: origin.dy - radius,
                    child: follow == null
                        ? child
                        : CompositedTransformFollower(
                            link: follow,
                            showWhenUnlinked: false,
                            targetAnchor: .center,
                            followerAnchor: .center,
                            child: child,
                          ),
                  );
                  final h = hoverRadius == null ? r : math.min(hoverRadius, size.shortestSide / 2);
                  return Stack(
                    clipBehavior: .none,
                    children: [
                      if (circle && hover != null)
                        place(
                          Div(
                            style: .new(width: h * 2, height: h * 2, borderRadius: .circular(h), bgColor: hover),
                          ),
                          h,
                          const ValueKey(#hover),
                        ),
                      for (final wave in waves) place(wave.paint(r, tint ?? wave.color), r, ObjectKey(wave)),
                    ],
                  );
                },
              ),
      );
    }

    return HookBuilder(
      key: key == null ? null : ValueKey(key),
      builder: (context) {
        final m3 = context.useM3;
        final hoverAlpha = hoverOpacity ?? (m3 ? .08 : .04);
        final pressAlpha = opacity ?? (m3 ? .10 : .25);
        final stack = useMemoized(GlobalKey.new);
        final waves = useState(<_Wave>[]);
        final hover = useState(false);
        final inactive = disabled || semantics?.properties.enabled == false;

        // 第一项始终是原 Div，读取它实际提交的样式，包括子类和按压态提供的变量。
        DivElement? target() {
          final box = stack.currentContext?.findRenderObject() as ContainerRenderObjectMixin?;
          return DivElement.from(box?.firstChild);
        }

        Color ink(DivElement host) => color ?? host.targetStyle.currentColor ?? StyleContext(context).currentColor;

        void down(TapEventDetails event) {
          if (inactive || event.defaultPrevented) return;
          final host = target();
          if (host == null || host.disabled) return;
          final strength = opacityFor?.call(host) ?? pressAlpha;
          if (strength == 0) return;
          final box = host.renderObject;
          final rect = box.selfHitRect;
          if (rect.isEmpty) return;
          final delta = center || event.pointerEvent == null || indicator != null || follow != null
              ? Offset.zero
              : box.globalToContent(event.globalPosition) + box.contentOrigin - rect.center;
          final source = event.keyEvent?.physicalKey ?? event.pointer;
          final wave = _Wave(source, delta, strength, ink(host), waves);
          waves.value = [...waves.value, wave];
        }

        void end(Object? source, {bool cancel = false}) {
          for (final wave in waves.value) {
            if (source == null ? wave.source is PhysicalKeyboardKey : wave.source == source) {
              wave.release(cancel: cancel);
            }
          }
        }

        final event = Event(
          behavior: .deferToChild,
          onPointerEnter: (_) => hover.value = true,
          onPointerExit: (_) => hover.value = false,
          onTapDown: down,
          onTapUp: (e) => end(e.keyEvent?.physicalKey ?? e.pointer),
          onTapCancel: (e) => end(e?.pointer, cancel: true),
        );
        useEffect(() {
          if (controller == null) return null;
          controller._attach(event);
          return () => controller._listener = null;
        });
        useEffect(
          () => () {
            for (final wave in waves.value) {
              wave.dispose();
            }
          },
          const [],
        );
        if (inactive) {
          for (final wave in waves.value) {
            wave.release();
          }
        }

        final showHover = hover.value && !inactive && hoverAlpha > 0 && style?.onHover?.bgColor == null;
        final host = showHover || waves.value.isNotEmpty ? target() : null;
        final body = Stack(
          key: stack,
          fit: .passthrough,
          clipBehavior: .none,
          children: [
            this,
            if (host != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: ListenableBuilder(
                    listenable: host.styleChanges,
                    builder: (_, _) {
                      final inkColor = ink(host);
                      final tint = hoverColor ?? inkColor;
                      final shade = showHover ? tint.withValues(alpha: tint.a * hoverAlpha) : null;
                      return overlay(host, waves.value, shade, followColor ? inkColor : null);
                    },
                  ),
                ),
              ),
            if (foreground != null)
              Positioned.fill(
                key: const ValueKey(#foreground),
                child: IgnorePointer(
                  child: ExcludeSemantics(child: Center(child: foreground)),
                ),
              ),
          ],
        );
        return controller == null ? Div(event: event, child: body) : body;
      },
    );
  }
}

/// 独立热区向较小的视觉盒转发按压。普通视图不需要控制器。
class AndroidRippleController {
  Event? _listener;
  bool _disposed = false;

  void _attach(Event listener) {
    assert(!_disposed && _listener == null, '控制器已释放或已连接其他视图');
    if (!_disposed) _listener = listener;
  }

  /// 只监听热区中冒泡的按压，不增加点击或键盘动作。
  late final event = Event(
    behavior: .deferToChild,
    onPointerEnter: (e) => _listener?.onPointerEnter?.call(e),
    onPointerExit: (e) => _listener?.onPointerExit?.call(e),
    onTapDown: down,
    onTapUp: up,
    onTapCancel: cancel,
  );

  /// 按下。已取消默认动作时不创建波纹。
  void down(TapEventDetails details) => _listener?.onTapDown?.call(details);

  /// 结束对应指针或按键的波纹。
  void up(TapEventDetails details) => _listener?.onTapUp?.call(details);

  /// 取消指针按压，或在键盘失焦时传 null。
  void cancel(PointerEvent? details) => _listener?.onTapCancel?.call(details);

  /// 断开热区和视觉盒的连接。
  void dispose() {
    _disposed = true;
    _listener = null;
  }
}

/// 每个指针或物理按键独立计时。短按也完成扩散，长按保持到释放。
class _Wave {
  _Wave(this.source, Offset delta, double opacity, this.color, this.waves)
    : fadeIn = Animation(
        keyframes: {
          0: const .new(opacity: 0),
          100: .new(opacity: opacity),
        },
        animationDuration: const .new(milliseconds: 100),
        animationFillMode: .forwards,
        animationTimingFunction: _curve,
      ),
      expansion = Animation(
        keyframes: {
          0: .new(transform: .matrix(.3, 0, 0, .3, delta.dx, delta.dy)),
          100: const .new(transform: .scale(1)),
        },
        animationDuration: _duration,
        animationFillMode: .forwards,
        animationTimingFunction: _curve,
      ) {
    _timer = Timer(_duration, () {
      if (_released) _fade(false);
    });
  }

  static const _curve = Cubic(0, 0, .2, 1);
  static const _duration = Duration(milliseconds: 250);
  final Object source;
  final Color color;
  final ValueNotifier<List<_Wave>> waves;
  final Animation fadeIn, expansion;
  late Timer _timer;
  bool _released = false;
  Duration? _exit;

  void release({bool cancel = false}) {
    if (_released) return;
    _released = true;
    if (cancel || !_timer.isActive) _fade(cancel);
  }

  void _fade(bool cancel) {
    _timer.cancel();
    _exit = Duration(milliseconds: cancel ? 75 : 300);
    waves.value = [...waves.value];
    _timer = Timer(_exit!, () => waves.value = [...waves.value]..remove(this));
  }

  void dispose() => _timer.cancel();

  /// 动画由 Div 执行。扩散、淡入和退出各自保留进度。
  Widget paint(double r, Color tint) => Div(
    style: .new(
      width: r * 2,
      height: r * 2,
      opacity: _exit == null ? 1 : 0,
      transition: [.field(.opacity, _exit ?? const .new(milliseconds: 300), _curve)],
      animation: [expansion],
    ),
    child: Div(
      style: .new(width: r * 2, height: r * 2, borderRadius: .circular(r), bgColor: tint, animation: [fadeIn]),
    ),
  );
}
