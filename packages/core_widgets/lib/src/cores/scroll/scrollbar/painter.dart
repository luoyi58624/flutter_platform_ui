part of 'scrollbar.dart';

/// 保留官方画笔的几何与命中协议，供选区、输入法和表格的独立条带共用。
class _TrackPainter extends ScrollbarPainter {
  _TrackPainter({required super.fadeoutOpacityAnimation}) : super(color: const .new(0x00000000));

  bool _ready = false;
  double _scale = 1;
  ScrollMetrics? _metrics;
  double _extent = 0;

  bool get canScroll => _metrics != null;
  double get _range => _metrics!.maxScrollExtent - _metrics!.minScrollExtent;

  /// 只接受当前宿主的完整指标；短视口也要给滑块留下移动空间。
  void sync(FixedScrollMetrics? metrics, Scrollbar config) {
    if (metrics == null) return _clear();
    final range = metrics.maxScrollExtent - metrics.minScrollExtent;
    final extent = metrics.viewportDimension - 2 * config.mainAxisMargin;
    if (!range.isFinite || range <= precisionErrorTolerance || !extent.isFinite || extent <= 0) return _clear();
    final wasEmpty = !canScroll;
    _extent = extent;
    minLength = math.min(config.minThumbLength, extent * .75);
    minOverscrollLength = math.min(minLength, 8);
    _metrics = metrics;
    update(metrics, metrics.axisDirection);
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
    // builder 可能让正文比轨道短。画笔仍用正文指标计算可见比例，只映射主轴，
    // 命中和拖动再作逆变换；不要用外框尺寸篡改真实视口或滚动范围。
    final vertical = _metrics!.axis == .vertical;
    _scale = (vertical ? size.height : size.width) / _metrics!.viewportDimension;
    if (_scale != 1) canvas.scale(vertical ? 1 : _scale, vertical ? _scale : 1);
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

  double mainCoordinate(Offset point) => (_metrics!.axis == .vertical ? point.dy : point.dx) / _scale;

  Offset _logical(Offset point) {
    if (_scale == 1) return point;
    return _metrics!.axis == .vertical ? .new(point.dx, point.dy / _scale) : .new(point.dx / _scale, point.dy);
  }

  /// 绘制和拖动共用同一换算，负起点、反向列表和 RTL 均从屏幕左/上侧算起。
  double _orient(double fraction) {
    final t = fraction.clamp(0.0, 1.0);
    return axisDirectionIsReversed(_metrics!.axisDirection) ? 1 - t : t;
  }

  double get thumbStart => mainAxisMargin + _orient((_metrics!.pixels - _metrics!.minScrollExtent) / _range) * travel;

  /// 视口或虚拟列表估算长度改变时，仍锚定滑块内最初抓住的比例。
  double? target(double main, double grab) {
    final distance = travel;
    if (distance <= 0) return null;
    final start = main - mainAxisMargin - grab * thumbLength;
    return _metrics!.minScrollExtent + _range * _orient(start / distance);
  }

  /// 已命中轨道后只比较滑块的主轴范围；尚未淡入的滑块也能在首次悬停时加宽。
  bool overThumb(Offset position) {
    final main = mainCoordinate(position);
    final start = thumbStart;
    return main >= start && main < start + thumbLength;
  }

  @override
  bool hitTest(Offset? position) => _ready && position != null && super.hitTest(_logical(position)) == true;

  @override
  bool hitTestInteractive(Offset position, PointerDeviceKind kind, {bool forHover = false}) =>
      _ready && super.hitTestInteractive(_logical(position), kind, forHover: forHover);

  @override
  bool hitTestOnlyThumbInteractive(Offset position, PointerDeviceKind kind) {
    if (!_ready) return false;
    if (super.hitTestOnlyThumbInteractive(_logical(position), kind)) return true;
    // 轨道内的两侧留白也是滑块抓取区，按住边缘不能被误判为点击轨道并跳转。
    return crossAxisMargin > 0 && hitTest(position) && overThumb(position);
  }
}
