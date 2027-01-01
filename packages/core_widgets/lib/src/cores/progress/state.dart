part of 'progress.dart';

/// 统一驱动完成量、缓冲量与不确定进度，布局只随组件配置更新。
class ProgressState extends State<Progress> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, value: 1);
  Tween<double> _fill = .new(begin: 0, end: 0);
  late Tween<double> _buffer = _fill;
  (ProgressShape, ProgressMotion?, bool, double?, double?)? _last;

  /// 平台只补本端的默认外观；祖先与实例优先。
  @protected
  Style buildDefaultStyle() => StyleContext(context).getStyle(Tokens.progress, widget.style) ?? const .new();

  /// 完成、轨道、缓冲三层画笔。无显式颜色时才读取主题。
  @protected
  (Color, Color, Color) get colors => (
    widget.color ?? Div.of(context).primary,
    widget.trackColor ?? const .new(0),
    widget.bufferColor ?? const .new(0),
  );

  /// 环形的笔宽，省略时默认按实际外径缩放。
  @protected
  double? strokeWidth(double size) => widget.strokeWidth;

  /// 已知进度变化的插值时长。
  @protected
  Duration get duration => widget.duration ?? const .new(milliseconds: 200);

  /// 条形等待动效，不改变确定进度。
  @protected
  ProgressMotion get motion => widget.motion ?? .sweep;

  /// 一个完整等待周期。平台可覆盖不确定进度的运动轨迹和画笔。
  @protected
  Duration get period => widget.shape == .circle
      ? _ProgressPainter._circlePeriod
      : .new(milliseconds: motion == .bounce ? 1600 : _ProgressPainter._lineMs);

  /// 复用同一个时钟，连续更新时从当前画面过渡；重复构建不重启动画。
  ProgressValue _update() {
    final total = widget.max.isFinite && widget.max > 0 ? widget.max : 100.0;
    final amount = widget.value?.isFinite == true ? widget.value!.clamp(0.0, total) : null;
    final ratio = (amount ?? 0) / total;
    final buffered = amount != null && widget.buffer?.isFinite == true
        ? widget.buffer!.clamp(amount, total) / total
        : null;
    final indefinite = amount == null;
    final data = ProgressValue(value: amount, max: total, percentage: ratio * 100);
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _clock.duration = reduced ? .zero : duration;
    if (!indefinite && _clock.duration == Duration.zero && _clock.isAnimating) _clock.value = 1;
    final current = (widget.shape, widget.motion, reduced, indefinite ? null : ratio, buffered);
    if (_last == current) return data;
    final t = Curves.ease.transform(_clock.value);
    _fill = Tween(begin: _last == null ? ratio : _fill.transform(t), end: ratio);
    _buffer = buffered != null ? Tween(begin: _last == null ? buffered : _buffer.transform(t), end: buffered) : _fill;
    _last = current;
    _clock.stop();
    if (indefinite && reduced) {
      // 首帧扫描条几乎不可见。减少动态效果时取中段，不再请求后续帧。
      _clock.value = widget.shape == .circle
          ? _ProgressPainter._arcMs / (2 * _ProgressPainter._circlePeriod.inMilliseconds)
          : motion == .bounce
          ? .5
          : .3;
    } else if (indefinite) {
      _clock.value = 0;
      _clock.repeat(reverse: widget.shape == .line && motion == .bounce, period: period);
    } else if (_clock.duration == Duration.zero || (_fill.begin == _fill.end && _buffer.begin == _buffer.end)) {
      _clock.value = 1;
    } else {
      _clock.forward(from: 0);
    }
    return data;
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  /// 读屏使用与中心内容一致的归一化读数，不跟随动画逐帧播报。
  @protected
  String? semanticValue(ProgressValue data) => data.value == null ? null : '${data.percentage.round()}%';

  /// 无法用扫描或往返表示的等待轨迹，由平台提供独立画笔。
  @protected
  CustomPainter? buildWaiting(Animation<double> clock, Color fill, Color track, bool rtl) => null;

  @override
  Widget build(BuildContext context) {
    final data = _update();
    final circle = widget.shape == .circle;
    final style = buildDefaultStyle().resolveEnvironment(context);
    final content = widget.contentBuilder?.call(context, data);
    double? dimension(Object? value) => value is num && value.isFinite && value > 0 ? value.toDouble() : null;
    final width = dimension(style.width), height = dimension(style.height);
    final size = math.min(width ?? height ?? 96, height ?? width ?? 96);
    final direction = Directionality.maybeOf(context) ?? .ltr;
    final rtl = !circle && (widget.reverse ?? direction == .rtl);
    final (ink, track, buffer) = colors;
    final waiting = data.value == null;
    final custom = waiting ? buildWaiting(_clock, ink, track, rtl) : null;
    // 时钟直接通知绘制，不逐帧 build/layout；缓冲层也不额外创建 Widget。
    final visual = RepaintBoundary(
      child: CustomPaint(
        // Div 指定的是外框尺寸；画布没有自然尺寸，需主动申请可用宽度和轨道高度。
        size: circle ? .square(size) : .fromHeight(height ?? 6),
        painter:
            custom ??
            _ProgressPainter(_clock, _fill, _buffer, (
              circle: circle,
              waiting: waiting,
              reverse: rtl,
              motion: motion,
              stroke: strokeWidth(size),
              color: ink,
              trackColor: track,
              bufferColor: buffer,
              fillGradient: widget.fillGradient,
              borderRadius: style.borderRadius?.resolve(direction),
            )),
      ),
    );
    final surface = circle ? Style(width: size, height: size).merge(style) : style;
    final value = semanticValue(data);
    final result = Div(
      semantics: !circle && value != null ? .new(value: value) : null,
      // 有尾部读数时，height 只描述轨道，外层按轨道与内容中的较高者排版。
      style: !circle && content != null ? surface.copyWith(height: null) : surface,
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
                    style: const .new(alignment: .center),
                    child: content,
                  ),
                ),
              ],
            )
          : LayoutBuilder(
              builder: (_, box) {
                if (!box.hasBoundedWidth) {
                  return Row(
                    mainAxisSize: .min,
                    children: [
                      SizedBox(width: 0, child: visual),
                      content,
                    ],
                  );
                }
                // 窄卡片改为上下排列，不能让一个较长的读数把整条画布挤到零宽。
                if (box.maxWidth < 96 && !box.hasBoundedHeight) {
                  return Column(mainAxisSize: .min, crossAxisAlignment: .end, spacing: 4, children: [visual, content]);
                }
                final gap = math.min(12.0, box.maxWidth * .15);
                final reserve = math.min(32.0, box.maxWidth / 3);
                return Row(
                  children: [
                    Expanded(child: visual),
                    SizedBox(width: gap),
                    Div(
                      style: .new(maxWidth: box.maxWidth - gap - reserve),
                      child: content,
                    ),
                  ],
                );
              },
            ),
    );
    return circle
        ? Div(
            semantics: value == null ? null : .new(value: value),
            style: .new(
              widthFactor: 1,
              heightFactor: 1,
              alignment: AlignmentDirectional.centerStart.resolve(direction),
            ),
            child: result,
          )
        : result;
  }
}
