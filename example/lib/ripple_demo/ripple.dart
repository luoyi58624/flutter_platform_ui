import 'dart:ui' as ui;

import 'package:flutter/gestures.dart'
    show PointerCancelEvent, PointerDownEvent, PointerMoveEvent, PointerUpEvent, kPrimaryButton, kTouchSlop;
import 'package:flutter/services.dart' show LogicalKeyboardKey, MouseCursor, SystemMouseCursors;
import 'package:flutter/widgets.dart';

/// 一个包住任意 [child] 的通用波纹。
///
/// 波纹只负责交互，不暴露颜色、圆角、透明度、形状等视觉参数：
/// - 颜色读取当前 [DefaultTextStyle] 的前景色；
/// - 形状和裁剪交给祖先的 `ClipRRect` / `ClipPath`；
/// - hover / 按下的透明度、焦点环颜色由实现内置。
///
/// 因此它不依赖 `Div`、`material_ui`、`core_widgets` 或 `android_ui`。
class Ripple extends StatefulWidget {
  const Ripple({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.focusNode,
    this.autofocus = false,
  });

  /// 画在波纹下方的内容。
  final Widget child;

  /// 点击、键盘激活或读屏点击后调用。
  ///
  /// 为 null 时只负责显示指针反馈，不额外添加点击、焦点或读屏行为。
  final VoidCallback? onTap;

  /// 是否启用交互。
  final bool enabled;

  /// 键盘激活使用的焦点节点。
  final FocusNode? focusNode;

  /// 首次构建时是否请求焦点。
  final bool autofocus;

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
  static const _pressOpacity = 0.25;
  static const _hoverOpacity = 0.04;

  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false): ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space, includeRepeats: false): ActivateIntent(),
  };

  final List<_RippleWave> _waves = <_RippleWave>[];
  final Map<int, _RippleWave> _wavesByPointer = <int, _RippleWave>{};
  final Set<int> _pressedPointers = <int>{};
  final _RippleRepaint _repaint = _RippleRepaint();
  late final AnimationController _hover;
  bool _hovered = false;
  bool _focused = false;
  bool _reduceMotion = false;

  bool get _enabled => widget.enabled;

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
      _pressedPointers.clear();
      for (final wave in List<_RippleWave>.of(_waves)) {
        wave.released = true;
        _startFadeOut(wave, cancel: true);
      }
      _hovered = false;
      _focused = false;
      _hover.reverse();
    }
    if ((oldWidget.onTap == null) != (widget.onTap == null)) {
      _hovered = false;
      _focused = false;
      _hover.reverse();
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
    _pressedPointers.clear();
    _hover.dispose();
    _repaint.dispose();
    super.dispose();
  }

  Color _rippleColor(BuildContext context) => DefaultTextStyle.of(context).style.color ?? const Color(0xff000000);

  void _setHover(bool value) {
    if (!mounted) return;
    if (!_enabled) value = false;
    if (_hovered == value) return;
    setState(() => _hovered = value);
    if (value) {
      _hover.forward();
    } else {
      _hover.reverse();
    }
    _repaint.ping();
  }

  void _setFocus(bool value) {
    if (_focused == value) return;
    setState(() => _focused = value);
    _repaint.ping();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (!_enabled) return;
    if ((event.buttons & kPrimaryButton) == 0) return;
    if (_pressedPointers.add(event.pointer)) setState(() {});
    _createWave(pointer: event.pointer, origin: event.localPosition, start: event.localPosition);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final wave = _wavesByPointer[event.pointer];
    final start = wave?.start;
    if (wave == null || start == null) return;
    if ((event.localPosition - start).distance > kTouchSlop) {
      wave.released = true;
      _startFadeOut(wave, cancel: true);
      if (_pressedPointers.remove(event.pointer)) setState(() {});
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (_pressedPointers.remove(event.pointer)) setState(() {});
    final wave = _wavesByPointer[event.pointer];
    if (wave == null) return;
    wave.released = true;
    if (wave.expand.value >= 1) _startFadeOut(wave);
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_pressedPointers.remove(event.pointer)) setState(() {});
    final wave = _wavesByPointer[event.pointer];
    if (wave == null) return;
    wave.released = true;
    _startFadeOut(wave, cancel: true);
  }

  void _handlePointerTap() {
    if (_enabled) widget.onTap?.call();
  }

  void _activateFromCenter() {
    if (!_enabled || widget.onTap == null) return;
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
      color: _rippleColor(context),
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

  MouseCursor _cursor() {
    if (!_enabled) return SystemMouseCursors.forbidden;
    return widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer;
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final color = _rippleColor(context);
    final painter = _RipplePainter(
      repaint: _repaint,
      waves: _waves,
      hover: _hover,
      color: color,
      opacity: _pressOpacity,
      hoverOpacity: _hoverOpacity,
      focusVisible: _focused,
      textDirection: textDirection,
      showHover: _hovered && _enabled,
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
        onTap: _enabled ? _handlePointerTap : null,
        child: content,
      );
      content = FocusableActionDetector(
        enabled: _enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        mouseCursor: _cursor(),
        onShowHoverHighlight: _setHover,
        onShowFocusHighlight: _setFocus,
        shortcuts: _shortcuts,
        actions: _actions,
        child: content,
      );
      content = Semantics(
        button: true,
        enabled: _enabled,
        onTap: _enabled ? _activateFromCenter : null,
        child: content,
      );
    } else {
      content = MouseRegion(
        cursor: _cursor(),
        onEnter: (_) => _setHover(true),
        onExit: (_) => _setHover(false),
        child: content,
      );
    }

    return Listener(
      behavior: widget.onTap != null ? HitTestBehavior.opaque : HitTestBehavior.translucent,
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
    required this.color,
    required this.opacity,
    required this.hoverOpacity,
    required this.focusVisible,
    required this.textDirection,
    required this.showHover,
  }) : super(repaint: repaint);

  final List<_RippleWave> waves;
  final Animation<double> hover;
  final Color color;
  final double opacity;
  final double hoverOpacity;
  final bool focusVisible;
  final TextDirection textDirection;
  final bool showHover;

  @override
  void paint(ui.Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    final hoverValue = hover.value;
    final hasHover = showHover && hoverValue > 0 && hoverOpacity > 0;
    final hasWaves = waves.isNotEmpty;
    final hasFocus = focusVisible && color.a > 0;
    if (!hasHover && !hasWaves && !hasFocus) return;

    if (hasHover || hasWaves) {
      canvas.save();
      canvas.clipRect(bounds);
      if (hasHover) {
        final hoverColor = color.withValues(alpha: color.a * hoverOpacity * hoverValue);
        canvas.drawRect(bounds, ui.Paint()..color = hoverColor);
      }

      final targetRadius = bounds.bottomRight.distance / 2;
      final targetCenter = bounds.center;
      for (final wave in waves) {
        final progress = wave.expand.value;
        final t = _RippleState._curve.transform(progress);
        final start = wave.origin ?? targetCenter;
        final center = Offset.lerp(start, targetCenter, t)!;
        final radius = ui.lerpDouble(targetRadius * 0.3, targetRadius, t)!;
        final fade = wave.fade.value;
        if (radius <= 0 || fade <= 0) continue;
        final waveColor = wave.color.withValues(alpha: wave.color.a * opacity * fade);
        canvas.drawCircle(center, radius, ui.Paint()..color = waveColor);
      }
      canvas.restore();
    }

    if (hasFocus) {
      canvas.drawRect(
        bounds.deflate(1),
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = ui.StrokeJoin.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.hoverOpacity != hoverOpacity ||
      oldDelegate.focusVisible != focusVisible ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.showHover != showHover;
}
