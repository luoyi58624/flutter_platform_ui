import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

class Ripple extends StatefulWidget {
  const Ripple({super.key, required this.child, this.onTap, this.enabled = true, this.follow, this.controller});

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final LayerLink? follow;
  final RippleController? controller;

  @override
  State<Ripple> createState() => _RippleState();
}

class _RippleState extends State<Ripple> with TickerProviderStateMixin {
  static const _expandDuration = Duration(milliseconds: 250);
  static const _fadeInDuration = Duration(milliseconds: 100);
  static const _fadeOutDuration = Duration(milliseconds: 300);
  static const _cancelDuration = Duration(milliseconds: 75);
  static const _curve = Cubic(0, 0, 0.2, 1);

  late final AnimationController _expand = AnimationController(vsync: this, duration: _expandDuration);
  late final AnimationController _fade = AnimationController(vsync: this, duration: _fadeInDuration);
  Offset? _origin;
  bool _released = false;
  bool _fading = false;

  @override
  void initState() {
    super.initState();
    _expand.addStatusListener((status) {
      if (status == AnimationStatus.completed && _released) _fadeOut(_fadeOutDuration);
    });
    widget.controller?._attach(this);
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _expand.dispose();
    _fade.dispose();
    super.dispose();
  }

  void _down(Offset position) {
    if (!mounted || !widget.enabled) return;
    setState(() => _origin = position);
    _released = false;
    _fading = false;
    _expand.forward(from: 0);
    _fade.forward(from: 0);
  }

  void _release() {
    _released = true;
    if (_expand.isCompleted) _fadeOut(_fadeOutDuration);
  }

  void _cancel() {
    _released = true;
    _fadeOut(_cancelDuration);
  }

  void _fadeOut(Duration duration) {
    if (_fading) return;
    _fading = true;
    _fade.animateBack(0, duration: duration, curve: _curve);
  }

  Widget _paint(Color color, Offset? origin, double? maxRadius, bool fixed) {
    return CustomPaint(
      painter: _Painter(
        repaint: Listenable.merge([_expand, _fade]),
        expand: _expand,
        fade: _fade,
        origin: origin,
        maxRadius: maxRadius,
        fixed: fixed,
        color: color,
      ),
      child: const SizedBox.expand(),
    );
  }

  Widget _overlay(Color color) {
    final follow = widget.follow;
    if (follow != null) {
      final leader = follow.leaderSize;
      final radius = leader == null ? 20.0 : leader.shortestSide / 2;
      return Positioned.fill(
        child: IgnorePointer(
          child: CompositedTransformFollower(
            link: follow,
            showWhenUnlinked: false,
            targetAnchor: Alignment.center,
            followerAnchor: Alignment.center,
            child: Align(
              alignment: Alignment.center,
              child: SizedBox.square(dimension: radius * 2, child: _paint(color, null, radius, true)),
            ),
          ),
        ),
      );
    }
    return Positioned.fill(child: IgnorePointer(child: _paint(color, _origin, null, false)));
  }

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color ?? const Color(0xff000000);
    Widget content = Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [widget.child, _overlay(color)],
    );
    if (widget.controller == null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled ? (details) => _down(details.localPosition) : null,
        onTapUp: widget.enabled ? (_) => _release() : null,
        onTapCancel: widget.enabled ? _cancel : null,
        onTap: widget.enabled ? widget.onTap : null,
        child: content,
      );
    }
    return content;
  }
}

class RippleController {
  _RippleState? _state;

  void _attach(_RippleState state) => _state = state;

  void _detach(_RippleState state) {
    if (identical(_state, state)) _state = null;
  }

  void down(Offset position) => _state?._down(position);

  void up() => _state?._release();

  void cancel() => _state?._cancel();

  void dispose() {
    _state = null;
  }
}

class _Painter extends CustomPainter {
  _Painter({
    required Listenable repaint,
    required this.expand,
    required this.fade,
    required this.origin,
    required this.maxRadius,
    required this.fixed,
    required this.color,
  }) : super(repaint: repaint);

  final Animation<double> expand;
  final Animation<double> fade;
  final Offset? origin;
  final double? maxRadius;
  final bool fixed;
  final Color color;

  @override
  void paint(ui.Canvas canvas, Size size) {
    final fadeValue = fade.value;
    final progress = _RippleState._curve.transform(expand.value);
    if (size.isEmpty || fadeValue <= 0 || progress <= 0) return;
    final bounds = Offset.zero & size;
    canvas.clipRect(bounds);
    final target = bounds.center;
    final center = fixed ? (origin ?? target) : Offset.lerp(origin ?? target, target, progress)!;
    final radius = (maxRadius ?? bounds.bottomRight.distance / 2) * ui.lerpDouble(0.3, 1, progress)!;
    canvas.drawCircle(center, radius, ui.Paint()..color = color.withValues(alpha: color.a * 0.25 * fadeValue));
  }

  @override
  bool shouldRepaint(covariant _Painter oldDelegate) => true;
}
