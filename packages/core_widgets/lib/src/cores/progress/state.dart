part of 'progress.dart';

/// 统一驱动完成量、缓冲量与不确定进度，布局只随组件配置更新。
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

  /// 归一化读数和尺寸，切换模式时复用同一时钟，连续更新时从当前画面过渡。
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
