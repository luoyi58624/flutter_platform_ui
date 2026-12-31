part of 'scrollbar.dart';

/// 保留官方画笔的几何与命中协议，供选区、输入法和表格的独立条带共用。
class _TrackPainter extends ScrollbarPainter {
  _TrackPainter({required super.fadeoutOpacityAnimation}) : super(color: const .new(0x00000000));

  bool thumbOnly = false;
  bool _ready = false;
  ScrollMetrics? _metrics;
  double _extent = 0;

  bool get canScroll => _metrics != null;
  double get _range => _metrics!.maxScrollExtent - _metrics!.minScrollExtent;

  /// 只接受当前宿主的完整指标；短视口也要给滑块留下移动空间。
  void sync(ScrollHostPosition? metrics, Scrollbar config) {
    if (metrics == null || !metrics.hasDimensions) {
      _clear();
      return;
    }
    final range = metrics.maxScrollExtent - metrics.minScrollExtent;
    final extent = metrics.viewportDimension - 2 * config.mainAxisMargin;
    if (!range.isFinite || range <= precisionErrorTolerance || !extent.isFinite || extent <= 0) {
      _clear();
      return;
    }
    final wasEmpty = !canScroll;
    _extent = extent;
    minLength = math.min(config.minThumbLength, extent * .75);
    minOverscrollLength = math.min(minLength, 8);
    // 通知自带快照。只有首次挂载或热切换拿到的是可变的滚动位置。
    _metrics = FixedScrollMetrics(
      minScrollExtent: metrics.minScrollExtent,
      maxScrollExtent: metrics.maxScrollExtent,
      pixels: metrics.pixels,
      viewportDimension: metrics.viewportDimension,
      axisDirection: metrics.axisDirection,
      devicePixelRatio: View.of(metrics.context).devicePixelRatio,
    );
    update(_metrics!, metrics.axisDirection);
    // 溢出消失后又恢复到相同指标时，官方画笔会跳过相同快照。
    if (wasEmpty) notifyListeners();
  }

  void _clear() {
    if (!canScroll) return;
    _ready = false;
    _metrics = null;
    notifyListeners();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _ready = false;
    if (!canScroll || size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    super.paint(canvas, size);
    canvas.restore();
    _ready = true;
  }

  /// 由实际绘制后的映射反推可移动行程，避免拖动与绘制各写一份最小长度、越界压缩算法。
  double get travel {
    if (!_ready) return 0;
    final scale = getTrackToScroll(1);
    return scale.isFinite && scale > 0 ? _range / scale : 0;
  }

  double get thumbLength => math.max(0, _extent - travel);

  /// 负起点、反向列表和 RTL 与屏幕上的滑块统一使用从左/上算起的距离。
  double thumbStart(ScrollHostPosition position) {
    final fraction = ((position.pixels - position.minScrollExtent) / _range).clamp(0.0, 1.0);
    return mainAxisMargin + (axisDirectionIsReversed(position.axisDirection) ? 1 - fraction : fraction) * travel;
  }

  @override
  bool hitTest(Offset? position) {
    if (!_ready || position == null) return false;
    if (thumbOnly) return hitTestOnlyThumbInteractive(position, .mouse);
    return super.hitTest(position) ?? false;
  }

  @override
  bool hitTestInteractive(Offset position, PointerDeviceKind kind, {bool forHover = false}) {
    if (!_ready) return false;
    if (thumbOnly && !forHover) return hitTestOnlyThumbInteractive(position, kind);
    return super.hitTestInteractive(position, kind, forHover: forHover);
  }

  @override
  bool hitTestOnlyThumbInteractive(Offset position, PointerDeviceKind kind) {
    if (!_ready) return false;
    if (super.hitTestOnlyThumbInteractive(position, kind)) return true;
    // 轨道内的两侧留白也是滑块抓取区，按住边缘不能被误判为点击轨道并跳转。
    if (thumbOnly || crossAxisMargin == 0 || super.hitTest(position) != true) return false;
    final metrics = _metrics!;
    final main = metrics.axis == .vertical ? position.dy : position.dx;
    final fraction = ((metrics.pixels - metrics.minScrollExtent) / _range).clamp(0.0, 1.0);
    final start = mainAxisMargin + (axisDirectionIsReversed(metrics.axisDirection) ? 1 - fraction : fraction) * travel;
    return main >= start && main < start + thumbLength;
  }
}
