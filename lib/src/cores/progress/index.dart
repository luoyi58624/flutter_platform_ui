import 'dart:math' as math;

import 'package:flutter/animation.dart' show Animation;

import '../../official_widgets.dart';
import '../div/index.dart' show Div;
import '../div/render/box_painter.dart' show ViewBoxPainter;
import '../div/style/style.dart' show Border, Style;

/// 进度展示方式。

enum ProgressShape {
  /// 条形。
  line,

  /// 环形。
  circle,
}

/// 条形不确定进度的运动方式。
enum ProgressMotion {
  /// 两段色条依次加速伸展、收缩。
  sweep,

  /// 三成宽的色块在槽内来回往返。
  bounce,
}

/// 自定义内容收到的归一化进度值。
@immutable
class ProgressValue {
  /// 创建包含完成量、总量和百分比的读数值。
  const ProgressValue({required this.value, required this.max, required this.percentage});

  /// 合法完成量，不确定时为 `null`。
  final double? value;

  /// 合法总量。
  final double max;

  /// 0 到 100 的完成百分比，不确定时为 0。
  final double percentage;
}

/// 只负责绘制进度、缓冲层及过渡动画的视图，配色由调用方提供。
class Progress extends StatefulWidget {
  /// 创建条形进度，省略 [value] 时显示不确定进度。
  const Progress({
    super.key,
    required this.color,
    this.trackColor = const Color(0x00000000),
    this.bufferColor = const Color(0x00000000),
    this.value,
    this.buffer,
    this.max = 100,
    this.duration = const Duration(milliseconds: 200),
    this.fillEndOffset = 0,
    this.fillGradient,
    this.fillBorder,
    this.motion = .sweep,
    this.foregroundPainter,
    this.shape = .line,
    this.strokeWidth,
    this.contentBuilder,
    this.style,
  }) : assert(strokeWidth == null || (strokeWidth > 0 && strokeWidth < double.infinity));

  /// 创建环形进度。圆弧默认使用圆头，设置 style.borderRadius 为 [BorderRadius.zero] 时使用方头。
  const Progress.circle({
    super.key,
    required this.color,
    this.strokeWidth,
    this.trackColor = const Color(0x00000000),
    this.bufferColor = const Color(0x00000000),
    this.value,
    this.buffer,
    this.max = 100,
    this.duration = const Duration(milliseconds: 200),
    this.fillGradient,
    this.foregroundPainter,
    this.contentBuilder,
    this.style,
  }) : assert(strokeWidth == null || (strokeWidth > 0 && strokeWidth < double.infinity)),
       shape = .circle,
       fillEndOffset = 0,
       fillBorder = null,
       motion = .sweep;

  /// 进度、轨道及缓冲层颜色，不参与主题或状态配色计算。
  final Color color, trackColor, bufferColor;

  /// 完成量，为空或非有限值时显示不确定进度。
  final double? value;

  /// 缓冲量，与完成量使用相同单位，绘制时限制在完成量与总量之间。
  final double? buffer;

  /// 总量，非正数或非有限值时使用 100。
  final double max;

  /// 确定进度的过渡时间，滑块等跟手场景使用 [Duration.zero]。
  final Duration duration;

  /// 条形完成层和缓冲层末端的像素偏移；例如填充到滑块中心后再延伸半个圆头。
  final double fillEndOffset;

  /// 完成层渐变，提供时代替 [color] 填充；着色范围为完成层自身的矩形，例如纵向渐变形成光泽。
  final Gradient? fillGradient;

  /// 条形完成层的描边，画在完成层内侧并沿用其圆角。
  final Border? fillBorder;

  /// 条形不确定进度的运动方式，环形忽略。
  final ProgressMotion motion;

  /// 可选前景绘制，供刻度、指示点等视觉元素共用同一绘制节点。
  final CustomPainter? foregroundPainter;

  /// 条形或环形。
  final ProgressShape shape;

  /// 圆环线宽，单位为逻辑像素。指定后沿外径向内绘制，省略时沿用默认留白和比例。
  final double? strokeWidth;

  /// 可选内容，条形放在尾部，环形放在中央；视图不生成文字或图标。
  final Widget Function(BuildContext context, ProgressValue value)? contentBuilder;

  /// 根视图样式，圆环默认边长为 96。
  final Style? style;

  @override
  State<Progress> createState() => _ProgressState();
}

class _ProgressState extends State<Progress> with SingleTickerProviderStateMixin {
  // 确定进度与缓冲共用一次插值；不确定进度复用同一时钟。
  late final _clock = AnimationController(vsync: this, value: 1, duration: const Duration(milliseconds: 200));
  Tween<double> _fill = Tween(begin: 0, end: 0);
  late Tween<double> _buffer = _fill;
  late ProgressValue _data;
  ProgressShape? _shape;
  ProgressMotion? _motion;
  bool _indeterminate = false;
  double _size = 96, _height = 6;
  BorderRadius? _borderRadius;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(Progress oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() {
    final total = widget.max.isFinite && widget.max > 0 ? widget.max : 100.0;
    final amount = widget.value?.isFinite == true ? widget.value!.clamp(0.0, total) : null;
    final ratio = (amount ?? 0) / total;
    final buffered = amount != null && widget.buffer?.isFinite == true
        ? widget.buffer!.clamp(amount, total) / total
        : ratio;
    final indefinite = amount == null;
    _data = ProgressValue(value: amount, max: total, percentage: ratio * 100);
    double? dimension(Object? value) => value is num && value.isFinite && value > 0 ? value.toDouble() : null;
    final width = dimension(widget.style?.width), height = dimension(widget.style?.height);
    _size = math.min(width ?? height ?? 96, height ?? width ?? 96);
    _height = height ?? 6;
    _borderRadius = widget.style?.borderRadius?.resolve(Directionality.maybeOf(context) ?? TextDirection.ltr);
    _clock.duration = widget.duration;
    if (!indefinite && widget.duration == Duration.zero && _clock.isAnimating) _clock.value = 1;
    if (_shape == widget.shape &&
        _motion == widget.motion &&
        _indeterminate == indefinite &&
        _fill.end == ratio &&
        _buffer.end == buffered) {
      return;
    }

    final t = Curves.ease.transform(_clock.value);
    _fill = Tween(begin: _shape == null ? ratio : _fill.transform(t), end: ratio);
    _buffer = amount != null && widget.buffer?.isFinite == true
        ? Tween(begin: _shape == null ? buffered : _buffer.transform(t), end: buffered)
        : _fill;
    _shape = widget.shape;
    _motion = widget.motion;
    _indeterminate = indefinite;
    _clock.stop();
    if (indefinite) {
      _clock.value = 0;
      if (_shape == .circle) {
        _clock.repeat(period: _ProgressPainter._circlePeriod);
      } else if (_motion == .bounce) {
        _clock.repeat(reverse: true, period: const Duration(milliseconds: 1600));
      } else {
        _clock.repeat(period: const Duration(milliseconds: _ProgressPainter._lineMs));
      }
    } else if (widget.duration == Duration.zero || (_fill.begin == _fill.end && _buffer.begin == _buffer.end)) {
      _clock.value = 1;
    } else {
      _clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final circle = widget.shape == .circle;
    final content = widget.contentBuilder?.call(context, _data);
    // 时钟直接通知绘制，不逐帧 build/layout；缓冲层也不额外创建 Widget。
    final visual = RepaintBoundary(
      child: CustomPaint(
        // Div 指定的是外框尺寸；画布没有自然尺寸，需主动申请可用宽度和轨道高度。
        size: circle ? Size.square(_size) : Size.fromHeight(_height),
        painter: _ProgressPainter(widget, _clock, _fill, _buffer, _indeterminate, _borderRadius),
        foregroundPainter: widget.foregroundPainter,
      ),
    );
    final result = Div(
      style: Style(width: circle ? _size : '100%', height: circle ? _size : null).merge(widget.style),
      // Row 等无界环境没有可供条形填满的宽度，此时保留零宽而不是申请无限宽。
      child: content == null
          ? (circle ? visual : LimitedBox(maxWidth: 0, child: visual))
          : circle
          ? Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                visual,
                Positioned.fill(
                  child: Div(
                    style: Style(alignment: Alignment.center),
                    child: content,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: visual),
                const Div(style: Style(width: 12)),
                content,
              ],
            ),
    );
    return circle ? UnconstrainedBox(constrainedAxis: .vertical, alignment: .centerLeft, child: result) : result;
  }
}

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
    final rect = Rect.fromLTWH(start * size.width, 0, width, size.height);
    _setFill(rect, color, fill ? view.fillGradient : null);
    canvas.drawRRect(_shape(rect), _paint);
    _paint.shader = null;
    final border = fill ? view.fillBorder : null;
    if (border != null) {
      ViewBoxPainter.paintBorder(canvas, rect: rect, border: border, borderRadius: _radius(rect));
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
      view.motion != old.view.motion ||
      view.shape != old.view.shape ||
      view.strokeWidth != old.view.strokeWidth ||
      view.color != old.view.color ||
      view.trackColor != old.view.trackColor ||
      view.bufferColor != old.view.bufferColor ||
      view.buffer?.isFinite != old.view.buffer?.isFinite;
}
