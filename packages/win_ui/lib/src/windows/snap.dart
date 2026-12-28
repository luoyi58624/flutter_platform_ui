part of 'window.dart';

/// 贴靠框在拖动窗背后，触边光圈在最前。两层共用一次触边的坐标和时钟，
/// 不随之后的指针移动重新计时，也不为动画重新布局窗口或桌面。
class _SnapFeedback {
  _SnapFeedback(TickerProvider vsync)
    : expand = .new(
        vsync: vsync,
        duration: const .new(milliseconds: _duration),
      ),
      fade = .new(vsync: vsync, duration: const .new(milliseconds: 200));

  // 从第一次触边开始计时：先出现光圈，约 24 ms 后开始展开，约 213 ms 时铺满预览框。
  static const _duration = 213;
  static const _outline = Interval(24 / _duration, 1);

  final AnimationController expand, fade;
  late final repaint = Listenable.merge([expand, fade]);
  double get progress => _outline.transform(expand.value);
  WinWindow? _owner;
  Rect? target;
  Offset contact = .zero;

  void update(WinWindow window, Rect? next, Offset point, {required bool animate}) {
    if (next == null) {
      if (animate && _owner == window) {
        fade.forward(from: 0);
      } else {
        clear(window);
      }
      return;
    }
    _owner = window;
    target = next;
    contact = point;
    fade.reset();
    if (animate) {
      expand.forward(from: 0);
    } else {
      expand.value = 1;
    }
  }

  /// 离开热区才淡出。松手、Esc、失焦和关闭窗口必须立即撤销，不能影响下一次拖动。
  void clear(WinWindow window) {
    if (_owner != window) return;
    _owner = null;
    target = null;
    expand.reset();
    fade.reset();
  }

  Widget layer(ControlSkin skin, double? ratio, {bool pulse = false}) => Div(
    style: .new(pointerEvents: .ignore),
    child: RepaintBoundary(child: CustomPaint(painter: _SnapPainter(this, skin, ratio, pulse))),
  );

  void dispose() {
    expand.dispose();
    fade.dispose();
  }
}

class _SnapPainter extends CustomPainter {
  _SnapPainter(this.feedback, this.skin, this.ratio, this.pulse) : super(repaint: feedback.repaint);

  final _SnapFeedback feedback;
  final ControlSkin skin;
  final double? ratio;
  final bool pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final target = feedback.target;
    if (target == null || feedback.fade.isCompleted) return;
    final t = feedback.expand.value;
    final opacity = 1 - feedback.fade.value;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (pulse) {
      if (t < 1) _pulse(canvas, t, opacity);
    } else {
      _outline(canvas, target, feedback.progress, opacity);
    }
    canvas.restore();
  }

  /// Win10 先出现触边反馈，约一帧后从触点附近线性展开。内缩只影响预览，不缩小贴靠结果。
  void _outline(Canvas canvas, Rect target, double progress, double opacity) {
    if (progress == 0) return;
    final end = skin.classic && target.shortestSide > 16
        ? const EdgeInsets.fromLTRB(6, 8, 7, 7).deflateRect(target)
        : target;
    final start = Rect.fromCircle(center: feedback.contact, radius: 40);
    final rect = _Surface(Rect.lerp(start, end, progress)!, ratio, tiled: true).rect;
    final alpha = opacity * math.min(1.0, progress * 3);
    final paint = Paint()..isAntiAlias = false;
    if (skin.classic) {
      canvas.save();
      canvas.clipRect(rect, clipOp: .difference, doAntiAlias: false);
      canvas.drawRect(
        rect.shift(const .new(2, 2)),
        Paint()
          ..color = const Color(0xff000000).withValues(alpha: .34 * alpha)
          ..maskFilter = const .blur(.normal, 7.5),
      );
      canvas.restore();
    }
    final ink = skin.classic ? const Color(0xffffffff) : skin.accent;
    final width = ratio == null ? 2.0 : 1 / ratio!;
    paint.color = ink.withValues(alpha: (skin.classic ? .043 : .16) * alpha);
    canvas.drawRect(rect, paint);
    paint
      ..color = ink.withValues(alpha: (skin.classic ? .3 : 1) * alpha)
      ..strokeWidth = width
      ..style = .stroke;
    canvas.drawRect(rect.deflate(width / 2), paint);
  }

  void _pulse(Canvas canvas, double t, double opacity) {
    final radius = 4 + 28 * t;
    final alpha = opacity * math.min(1.0, (1 - t) * 2);
    final point = feedback.contact;
    final paint = Paint()..color = const Color(0xff1396ff).withValues(alpha: .21 * alpha * alpha);
    canvas.drawCircle(point, radius, paint);
    paint
      ..style = .stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xff547f9b).withValues(alpha: .58 * alpha);
    canvas.drawCircle(point, radius, paint);
  }

  @override
  bool shouldRepaint(_SnapPainter old) =>
      feedback != old.feedback || skin != old.skin || ratio != old.ratio || pulse != old.pulse;
}
