part of 'progress.dart';

/// 根据动画时钟绘制条形或圆环，逐帧重绘不触发组件重建。
class _ProgressPainter extends CustomPainter {
  _ProgressPainter(this.view, this.clock, this.fill, this.buffer, this.indeterminate, this.borderRadius)
    : super(repaint: clock);

  final Progress view;
  final Animation<double> clock;
  final Tween<double> fill, buffer;
  final bool indeterminate;
  final BorderRadius? borderRadius;
  final _paint = Paint();

  // Material 圆弧伸缩与旋转各自循环，使用公共周期避免弧长归零时旋转角度跳回起点。
  static const _arcMs = 1333, _rotationMs = 2222;
  static const _circlePeriod = Duration(milliseconds: _arcMs * _rotationMs);
  static const _arcHead = Interval(0, .5, curve: Curves.fastOutSlowIn);
  static const _arcTail = Interval(.5, 1, curve: Curves.fastOutSlowIn);

  // Material 条形动画的两段色条各有独立的头尾时序。
  static const _lineMs = 1800;
  static const _firstHead = Interval(0, 750 / _lineMs, curve: Cubic(.2, 0, .8, 1));
  static const _firstTail = Interval(333 / _lineMs, 1083 / _lineMs, curve: Cubic(.4, 0, 1, 1));
  static const _secondHead = Interval(1000 / _lineMs, 1567 / _lineMs, curve: Cubic(0, 0, .65, 1));
  static const _secondTail = Interval(1267 / _lineMs, 1, curve: Cubic(.1, 0, .45, 1));

  @override
  void paint(Canvas canvas, Size size) {
    final t = indeterminate ? 0.0 : Curves.ease.transform(clock.value);
    final ratio = fill.transform(t), buffered = buffer.transform(t);
    final hasBuffer = !indeterminate && view.buffer?.isFinite == true;
    if (view.shape == .circle) {
      final extent = math.min(size.width, size.height);
      if (extent <= 0) return;
      final stroke = math.min(view.strokeWidth ?? extent * .06, extent / 2);
      final radius = view.strokeWidth == null ? extent * .44 : (extent - stroke) / 2;
      final center = size.center(Offset.zero);
      final rect = Rect.fromCircle(center: center, radius: radius);
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = view.trackColor;
      canvas.drawCircle(center, radius, _paint);
      _paint.strokeCap = borderRadius == BorderRadius.zero ? StrokeCap.square : StrokeCap.round;
      if (hasBuffer && buffered > 0) {
        _paint.color = view.bufferColor;
        canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * buffered, false, _paint);
      }
      if (indeterminate || ratio > 0) {
        _setFill(rect, view.color, view.fillGradient);
        var start = -math.pi / 2;
        var sweep = math.pi * 2 * (indeterminate ? .28 : ratio);
        if (indeterminate) {
          final elapsed = clock.value * _circlePeriod.inMilliseconds;
          final phase = (elapsed / _arcMs) % 1;
          final rotation = (elapsed / _rotationMs) % 1;
          final head = _arcHead.transform(phase), tail = _arcTail.transform(phase);
          start += math.pi * (1.5 * tail + 2 * rotation + .5 * phase);
          sweep = math.max(.001, 1.5 * math.pi * (head - tail));
        }
        canvas.drawArc(rect, start, sweep, false, _paint);
        _paint.shader = null;
      }
    } else {
      _paint
        ..style = PaintingStyle.fill
        ..color = view.trackColor;
      final bounds = _shape(Offset.zero & size);
      canvas.drawRRect(bounds, _paint);
      if (hasBuffer) _line(canvas, size, 0, buffered, view.bufferColor);
      if (indeterminate) {
        canvas.save();
        canvas.clipRRect(bounds);
        if (view.motion == .bounce) {
          final position = Curves.easeInOut.transform(clock.value);
          _line(canvas, size, .7 * position, .3, view.color, fill: true);
        } else {
          final t = clock.value;
          final first = _firstTail.transform(t), second = _secondTail.transform(t);
          _line(canvas, size, first, _firstHead.transform(t) - first, view.color, fill: true);
          _line(canvas, size, second, _secondHead.transform(t) - second, view.color, fill: true);
        }
        canvas.restore();
      } else {
        _line(canvas, size, 0, ratio, view.color, fill: true);
      }
    }
  }

  void _line(Canvas canvas, Size size, double start, double length, Color color, {bool fill = false}) {
    if (length <= 0) return;
    final width = indeterminate
        ? length * size.width
        : (length * size.width + view.fillEndOffset).clamp(0.0, size.width);
    if (width <= 0) return;
    final offset = start * size.width;
    final rect = Rect.fromLTWH(view.reverse ? size.width - offset - width : offset, 0, width, size.height);
    _setFill(rect, color, fill ? view.fillGradient : null);
    canvas.drawRRect(_shape(rect), _paint);
    _paint.shader = null;
    final border = fill ? view.fillBorder : null;
    if (border != null) {
      DivBorderPainter.paint(canvas, rect: rect, border: border, borderRadius: _radius(rect));
    }
  }

  /// Paint 的透明度会乘到着色器上。使用渐变时只保留渐变自身的透明度。
  void _setFill(Rect rect, Color color, Gradient? gradient) {
    _paint
      ..color = gradient == null ? color : const Color(0xffffffff)
      ..shader = gradient?.createShader(rect);
  }

  BorderRadius _radius(Rect rect) => borderRadius ?? BorderRadius.circular(rect.height / 2);

  RRect _shape(Rect rect) => _radius(rect).toRRect(rect);

  @override
  bool shouldRepaint(_ProgressPainter old) =>
      fill != old.fill ||
      buffer != old.buffer ||
      indeterminate != old.indeterminate ||
      borderRadius != old.borderRadius ||
      view.fillEndOffset != old.view.fillEndOffset ||
      view.fillGradient != old.view.fillGradient ||
      view.fillBorder != old.view.fillBorder ||
      view.reverse != old.view.reverse ||
      view.motion != old.view.motion ||
      view.shape != old.view.shape ||
      view.strokeWidth != old.view.strokeWidth ||
      view.color != old.view.color ||
      view.trackColor != old.view.trackColor ||
      view.bufferColor != old.view.bufferColor ||
      view.buffer?.isFinite != old.view.buffer?.isFinite;
}
