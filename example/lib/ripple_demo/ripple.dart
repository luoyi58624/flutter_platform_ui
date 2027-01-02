import 'dart:ui' as ui;

import 'package:flutter/gestures.dart'
    show PointerCancelEvent, PointerDownEvent, PointerMoveEvent, PointerUpEvent, kPrimaryButton, kTouchSlop;
import 'package:flutter/services.dart' show LogicalKeyboardKey, MouseCursor, SystemMouseCursors;
import 'package:flutter/widgets.dart';

/// 一个可以包住任意 [child] 的通用波纹。
///
/// 波纹画在 [child] 上方，因此不透明内容（例如 [ColoredBox]）不会把它盖住。
/// 实现只使用 Flutter 自带的 widget 层，不依赖 Material、`material_ui`
/// 或当前项目里的任何组件体系。
class Ripple extends StatefulWidget {
  const Ripple({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.autofocus = false,
    this.focusNode,
    this.mouseCursor,
    this.color,
    this.hoverColor,
    this.focusColor = const Color(0xff6ea8ff),
    this.opacity = 0.25,
    this.hoverOpacity = 0.04,
    this.borderRadius = BorderRadius.zero,
    this.shape,
    this.clipBehavior = Clip.antiAlias,
    this.center = false,
    this.hitTestBehavior = HitTestBehavior.opaque,
  }) : assert(opacity >= 0 && opacity <= 1),
       assert(hoverOpacity >= 0 && hoverOpacity <= 1);

  /// 画在波纹下方的内容。
  final Widget child;

  /// 指针点击、键盘激活或读屏点击后调用。
  ///
  /// 为 null 时只负责显示指针反馈，不额外添加点击、焦点或读屏行为。
  final VoidCallback? onTap;

  /// 是否启用指针、键盘和读屏激活。
  final bool enabled;

  /// 首次构建时是否请求焦点。
  final bool autofocus;

  /// 键盘激活使用的焦点节点。
  final FocusNode? focusNode;

  /// 鼠标悬停时的指针样式。设置 [onTap] 时默认为点击手势，
  /// 否则为 [MouseCursor.defer]。
  final MouseCursor? mouseCursor;

  /// 波纹颜色。默认使用当前文字颜色。
  final Color? color;

  /// 悬停底色。默认与 [color] 相同。
  final Color? hoverColor;

  /// 键盘焦点环颜色。
  final Color focusColor;

  /// 按压波纹的透明度。
  final double opacity;

  /// 悬停底色的透明度。
  final double hoverOpacity;

  /// 波纹和悬停底色的圆角矩形裁剪范围；提供 [shape] 时忽略。
  final BorderRadius borderRadius;

  /// 可选的形状裁剪。可以是 [CircleBorder]、[StadiumBorder] 或任意
  /// [ShapeBorder]；[child] 自己负责绘制对应形状的背景。
  final ShapeBorder? shape;

  /// 波纹和悬停底色如何裁剪到 [shape] / [borderRadius]。
  final Clip clipBehavior;

  /// 指针波纹是否总是从控件中心扩散。
  final bool center;

  /// 控件如何参与命中测试。默认 [HitTestBehavior.opaque]，整个区域都能响应；
  /// 如果只希望子控件作为命中目标，可以传 [HitTestBehavior.translucent]。
  final HitTestBehavior hitTestBehavior;

  @override
  State<Ripple> createState() => _RippleState();
}

class _RippleState extends State<Ripple> with TickerProviderStateMixin {
  static const _expandDuration = Duration(milliseconds: 250);
  static const _fadeInDuration = Duration(milliseconds: 100);
  static const _fadeOutDuration = Duration(milliseconds: 300);
  static const _cancelDuration = Duration(milliseconds: 75);
  static const _hoverDuration = Duration(milliseconds: 150);
  static const _curve = Cubic(0, 0, 0.2, 1);

  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space, includeRepeats: false): ActivateIntent(),
  };

  final List<_RippleWave> _waves = <_RippleWave>[];
  final Map<int, _RippleWave> _wavesByPointer = <int, _RippleWave>{};
  final _RippleRepaint _repaint = _RippleRepaint();
  late final AnimationController _hover;
  bool _hovered = false;
  bool _focused = false;
  bool _reduceMotion = false;

  Map<Type, Action<Intent>> get _actions => <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (_) {
        _activateFromCenter();
        return null;
      },
    ),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
      onInvoke: (_) {
        _activateFromCenter();
        return null;
      },
    ),
  };

  @override
  void initState() {
    super.initState();
    _hover = AnimationController(vsync: this, duration: _hoverDuration);
    _hover.addListener(_repaint.ping);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      _repaint.ping();
    }
  }

  @override
  void didUpdateWidget(Ripple oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      for (final wave in List<_RippleWave>.of(_waves)) {
        wave.released = true;
        _startFadeOut(wave, cancel: true);
      }
      _setHover(false);
      _focused = false;
    }
    if ((oldWidget.onTap == null) != (widget.onTap == null)) {
      _setHover(false);
      _focused = false;
    }
    _repaint.ping();
  }

  @override
  void dispose() {
    for (final wave in _waves) {
      wave.disposed = true;
      wave.expand.dispose();
      wave.fade.dispose();
    }
    _waves.clear();
    _wavesByPointer.clear();
    _hover.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _setHover(bool value) {
    if (!mounted) return;
    if (!widget.enabled) value = false;
    if (_hovered == value) return;
    _hovered = value;
    if (value) {
      _hover.forward();
    } else {
      _hover.reverse();
    }
    _repaint.ping();
  }

  void _setFocus(bool value) {
    if (_focused == value) return;
    _focused = value;
    _repaint.ping();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled) return;
    if ((event.buttons & kPrimaryButton) == 0) return;
    _createWave(pointer: event.pointer, origin: widget.center ? null : event.localPosition, start: event.localPosition);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final wave = _wavesByPointer[event.pointer];
    final start = wave?.start;
    if (wave == null || start == null) return;
    if ((event.localPosition - start).distance > kTouchSlop) {
      wave.released = true;
      _startFadeOut(wave, cancel: true);
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    final wave = _wavesByPointer[event.pointer];
    if (wave == null) return;
    wave.released = true;
    if (wave.expand.value >= 1) _startFadeOut(wave);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    final wave = _wavesByPointer[event.pointer];
    if (wave == null) return;
    wave.released = true;
    _startFadeOut(wave, cancel: true);
  }

  void _handlePointerTap() {
    if (widget.enabled) widget.onTap?.call();
  }

  void _activateFromCenter() {
    if (!widget.enabled || widget.onTap == null) return;
    _createWave(released: true);
    widget.onTap?.call();
  }

  void _createWave({int? pointer, Offset? origin, Offset? start, bool released = false}) {
    final expand = AnimationController(vsync: this, duration: _reduceMotion ? Duration.zero : _expandDuration);
    final fade = AnimationController(vsync: this, duration: _reduceMotion ? Duration.zero : _fadeInDuration);
    final wave = _RippleWave(
      pointer: pointer,
      origin: origin,
      start: start,
      color: widget.color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xff000000),
      expand: expand,
      fade: fade,
      released: released,
    );
    expand.addListener(_repaint.ping);
    fade.addListener(_repaint.ping);
    expand.addStatusListener((status) {
      if (status == AnimationStatus.completed && wave.released) _startFadeOut(wave);
    });
    fade.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && wave.fading) _removeWave(wave);
    });
    _waves.add(wave);
    if (pointer != null) _wavesByPointer[pointer] = wave;

    if (_reduceMotion) {
      expand.value = 1;
      fade.value = 1;
      if (released) _startFadeOut(wave);
    } else {
      expand.forward();
      fade.forward();
    }
    _repaint.ping();
  }

  void _startFadeOut(_RippleWave wave, {bool cancel = false}) {
    if (wave.disposed || wave.fading) return;
    wave.fading = true;
    if (wave.fade.value <= 0) {
      _removeWave(wave);
      return;
    }
    wave.fade.animateBack(
      0,
      duration: _reduceMotion ? Duration.zero : (cancel ? _cancelDuration : _fadeOutDuration),
      curve: _curve,
    );
    _repaint.ping();
  }

  void _removeWave(_RippleWave wave) {
    if (wave.disposed) return;
    wave.disposed = true;
    _waves.remove(wave);
    if (wave.pointer != null && identical(_wavesByPointer[wave.pointer], wave)) {
      _wavesByPointer.remove(wave.pointer);
    }
    wave.expand.dispose();
    wave.fade.dispose();
    _repaint.ping();
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final defaultColor = DefaultTextStyle.of(context).style.color ?? const Color(0xff000000);
    final rippleColor = widget.color ?? defaultColor;
    final painter = _RipplePainter(
      repaint: _repaint,
      waves: _waves,
      hover: _hover,
      hoverColor: widget.hoverColor ?? rippleColor,
      focusColor: widget.focusColor,
      opacity: widget.opacity,
      hoverOpacity: widget.hoverOpacity,
      borderRadius: widget.borderRadius,
      shape: widget.shape,
      clipBehavior: widget.clipBehavior,
      focusVisible: _focused,
      textDirection: textDirection,
    );

    Widget content = Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: <Widget>[
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: painter, child: const SizedBox.expand()),
          ),
        ),
      ],
    );

    if (widget.onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.enabled ? _handlePointerTap : null,
        child: content,
      );
      content = FocusableActionDetector(
        enabled: widget.enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        mouseCursor: widget.mouseCursor ?? (widget.enabled ? SystemMouseCursors.click : MouseCursor.defer),
        onShowHoverHighlight: _setHover,
        onShowFocusHighlight: _setFocus,
        shortcuts: _shortcuts,
        actions: _actions,
        child: content,
      );
      content = Semantics(
        button: true,
        enabled: widget.enabled,
        onTap: widget.enabled ? _activateFromCenter : null,
        child: content,
      );
    } else {
      content = MouseRegion(
        cursor: widget.mouseCursor ?? MouseCursor.defer,
        onEnter: (_) => _setHover(true),
        onExit: (_) => _setHover(false),
        child: content,
      );
    }

    return Listener(
      behavior: widget.hitTestBehavior,
      onPointerDown: _handlePointerDown,
      onPointerMove: _handlePointerMove,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: content,
    );
  }
}

class _RippleRepaint extends ChangeNotifier {
  /// `notifyListeners` 是受保护的成员，用一个公开方法转发给绘制监听者。
  void ping() => notifyListeners();
}

class _RippleWave {
  _RippleWave({
    required this.pointer,
    required this.origin,
    required this.start,
    required this.color,
    required this.expand,
    required this.fade,
    required this.released,
  });

  final int? pointer;
  final Offset? origin;
  final Offset? start;
  final Color color;
  final AnimationController expand;
  final AnimationController fade;
  bool released;
  bool fading = false;
  bool disposed = false;
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({
    required Listenable repaint,
    required this.waves,
    required this.hover,
    required this.hoverColor,
    required this.focusColor,
    required this.opacity,
    required this.hoverOpacity,
    required this.borderRadius,
    required this.shape,
    required this.clipBehavior,
    required this.focusVisible,
    required this.textDirection,
  }) : super(repaint: repaint);

  final List<_RippleWave> waves;
  final Animation<double> hover;
  final Color hoverColor;
  final Color focusColor;
  final double opacity;
  final double hoverOpacity;
  final BorderRadius borderRadius;
  final ShapeBorder? shape;
  final Clip clipBehavior;
  final bool focusVisible;
  final TextDirection textDirection;

  @override
  void paint(ui.Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = _pathFor(size);
    final hoverValue = hover.value;
    final hasHover = hoverValue > 0 && hoverOpacity > 0;
    final hasWaves = waves.isNotEmpty;
    final hasFocus = focusVisible && focusColor.a > 0;
    if (!hasHover && !hasWaves && !hasFocus) return;

    if (hasHover || hasWaves) {
      canvas.save();
      if (clipBehavior != Clip.none) {
        canvas.clipPath(path, doAntiAlias: clipBehavior != Clip.hardEdge);
      }
      if (hasHover) {
        final color = hoverColor.withValues(alpha: hoverColor.a * hoverOpacity * hoverValue);
        canvas.drawPath(path, ui.Paint()..color = color);
      }

      final targetRadius = size.bottomRight(Offset.zero).distance / 2;
      final targetCenter = size.center(Offset.zero);
      for (final wave in waves) {
        final progress = wave.expand.value;
        final t = _RippleState._curve.transform(progress);
        final start = wave.origin ?? targetCenter;
        final center = Offset.lerp(start, targetCenter, t)!;
        final radius = ui.lerpDouble(targetRadius * 0.3, targetRadius, t)!;
        final fade = wave.fade.value;
        if (radius <= 0 || fade <= 0) continue;
        final color = wave.color.withValues(alpha: wave.color.a * opacity * fade);
        canvas.drawCircle(center, radius, ui.Paint()..color = color);
      }
      canvas.restore();
    }

    if (hasFocus) {
      final focusPath = _pathFor(size, inset: 1);
      canvas.drawPath(
        focusPath,
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = ui.StrokeJoin.round
          ..color = focusColor,
      );
    }
  }

  Path _pathFor(Size size, {double inset = 0}) {
    final rect = (Offset.zero & size).deflate(inset);
    final currentShape = shape;
    if (currentShape != null) {
      return currentShape.getOuterPath(rect, textDirection: textDirection);
    }
    return Path()..addRRect(borderRadius.toRRect(rect));
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) =>
      oldDelegate.hoverColor != hoverColor ||
      oldDelegate.focusColor != focusColor ||
      oldDelegate.opacity != opacity ||
      oldDelegate.hoverOpacity != hoverOpacity ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.shape != shape ||
      oldDelegate.clipBehavior != clipBehavior ||
      oldDelegate.focusVisible != focusVisible ||
      oldDelegate.textDirection != textDirection;
}
