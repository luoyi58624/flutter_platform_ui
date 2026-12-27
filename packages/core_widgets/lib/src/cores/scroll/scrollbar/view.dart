part of 'scrollbar.dart';

/// 每个轴独立维护显隐、悬停和拖动，正文不随滑块刷新而重建。
class _ScrollbarView extends StatefulWidget {
  const _ScrollbarView({required this.controller, required this.direction, required this.config, required this.child});

  final ScrollController controller;
  final AxisDirection direction;
  final Scrollbar config;
  final Widget child;

  @override
  State<_ScrollbarView> createState() => _ScrollbarViewState();
}

class _ScrollbarViewState extends State<_ScrollbarView> with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(vsync: this, value: _config.alwaysVisible ? 1 : 0);
  final _fade = CurveTween(curve: Curves.linear);
  late final _painter = _TrackPainter(fadeoutOpacityAnimation: _opacity.drive(_fade));
  Timer? _timer;
  _ThumbDrag? _drag;
  bool _hovered = false;
  bool _thumbHovered = false;
  bool _scrolling = false;
  late Color _normalColor, _hoverColor, _dragColor;

  Scrollbar get _config => widget.config;
  Axis get _axis => axisDirectionToAxis(widget.direction);
  ScrollPosition? get _position => widget.controller.positions.singleOrNull;

  double _main(Offset point) => _axis == Axis.vertical ? point.dy : point.dx;

  @override
  void initState() {
    super.initState();
    _syncAfterLayout();
  }

  /// 动态插入滚动条时正文可能沿用原位置，不一定再次发送尺寸通知。
  void _syncAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync();
    });
  }

  @override
  void didUpdateWidget(_ScrollbarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final replaced = widget.controller != oldWidget.controller || widget.direction != oldWidget.direction;
    if (replaced || !_config.interactive) {
      _hovered = _thumbHovered = false;
      _endAfterLayout();
    }
    if (replaced) _scrolling = false;
    if (replaced || oldWidget.config != _config) _syncAfterLayout();
    if (replaced ||
        oldWidget.config.alwaysVisible != _config.alwaysVisible ||
        oldWidget.config.interactive != _config.interactive) {
      _timer?.cancel();
      _opacity.value = _config.alwaysVisible || _hovered || _scrolling ? 1 : 0;
    }
  }

  /// 在重挂、停用期间不能同步向正在构建的祖先派发滚动结束通知。
  void _endAfterLayout() {
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => drag.finish());
  }

  @override
  void dispose() {
    _endAfterLayout();
    _timer?.cancel();
    _painter.dispose();
    _opacity.dispose();
    super.dispose();
  }

  void _sync([ScrollMetrics? metrics]) {
    _painter.sync(metrics ?? _position, _config);
    if (!_painter.canScroll) {
      _hovered = _thumbHovered = false;
      _scrolling = false;
      _endAfterLayout();
      _style();
      _hideLater();
    }
  }

  /// 两个方向可共用一个通知深度，嵌套列表也可以与外层同轴，必须同时过滤。
  bool _notify(Notification notification) {
    if (notification is ScrollMetricsNotification && notification.depth == 0 && notification.metrics.axis == _axis) {
      _sync(notification.metrics);
    } else if (notification is ScrollNotification && notification.depth == 0 && notification.metrics.axis == _axis) {
      _sync(notification.metrics);
      if (!_painter.canScroll) return false;
      if (notification is ScrollEndNotification) {
        _scrolling = false;
        _hideLater();
      } else if (notification is ScrollUpdateNotification || notification is OverscrollNotification) {
        _scrolling = true;
        _show();
      }
    }
    return false;
  }

  void _show() {
    _timer?.cancel();
    if (_opacity.status == .dismissed || _opacity.status == .reverse) _opacity.forward();
  }

  void _hideLater() {
    _timer?.cancel();
    if (_config.alwaysVisible || _drag != null || _hovered || _scrolling || _opacity.isDismissed) return;
    _timer = Timer(_config.fadeDelay, _opacity.reverse);
  }

  void _style() {
    final active = _thumbHovered || _drag != null;
    _painter
      ..thickness = active ? _config.activeThickness ?? _config.thickness : _config.thickness
      ..color = _drag != null
          ? _dragColor
          : _thumbHovered
          ? _hoverColor
          : _hovered
          ? _config.trackHoverThumbColor ?? _normalColor
          : _normalColor;
  }

  /// 悬停轨道可唤出滑块；直接定位模式或独立轨道配色仅在进入滑块后高亮。
  bool get _hoverTogether => _config.trackTap != .jump && _config.trackHoverThumbColor == null;

  void _hover(bool value, {bool thumb = false}) {
    if (value == _hovered && thumb == _thumbHovered) return;
    _hovered = value;
    _thumbHovered = thumb;
    _style();
    value ? _show() : _hideLater();
  }

  // 由前景画笔决定轨道是否挡住正文；普通内容命中时仍能在隐藏的轨道附近唤出滑块。
  late final _input = Event(
    behavior: .deferToChild,
    onPointerHover: _onHover,
    onPointerExit: (_) => _hover(false),
    onPointerDown: _onDown,
    onPointerMove: (event) {
      if (event.pointer == _drag?.pointer) _drag?.move(_main(event.localPosition), _painter);
    },
    onPointerUp: (event) => _onUp(event.pointerEvent),
    onPointerCancel: _onUp,
    onPointerSignal: _onSignal,
  );

  void _onHover(PointerEventDetails event) {
    final point = event.localPosition;
    final kind = event.pointerEvent.kind;
    final over = _painter.hitTestInteractive(point, kind, forHover: true);
    _hover(over, thumb: over && (_hoverTogether || _painter.hitTestOnlyThumbInteractive(point, kind)));
  }

  void _onDown(PointerEventDetails event) {
    if (event.buttons != kPrimaryButton || _drag != null || !_painter.hitTest(event.localPosition)) return;
    final position = _position;
    if (position is! ScrollPositionWithSingleContext || !position.physics.shouldAcceptUserOffset(position)) return;
    if (_painter.travel <= 0 || _painter.thumbLength <= 0) return;
    final main = _main(event.localPosition);
    final start = _painter.thumbStart(position);
    final onThumb = _painter.hitTestOnlyThumbInteractive(event.localPosition, event.pointerEvent.kind);
    // 只有可操作的轨道才立即独占本次按下，不让外层 Scroll 同时开始拖动。
    if (!event.eagerGesture()) return;
    if (!onThumb && _config.trackTap == .page) {
      final forward = (main > start) != axisDirectionIsReversed(position.axisDirection);
      final distance = position.viewportDimension * (forward ? .8 : -.8);
      final target = (position.pixels + distance).clamp(position.minScrollExtent, position.maxScrollExtent);
      position.animateTo(target, duration: const Duration(milliseconds: 120), curve: Curves.easeOut);
      return;
    }
    final grab = onThumb ? ((main - start) / _painter.thumbLength).clamp(0.0, 1.0) : .5;
    late final _ThumbDrag drag;
    drag = _ThumbDrag(position, event.pointer, grab, () {
      if (_drag != drag) return;
      _drag = null;
      _style();
      _hideLater();
    });
    _drag = drag;
    _style();
    _show();
    position.beginActivity(drag);
    if (!onThumb) drag.move(main, _painter);
  }

  void _onUp(PointerEvent event) {
    if (event.pointer != _drag?.pointer) return;
    // 按住期间没有 Hover 事件，拖出轨道但仍停在视口内时也要恢复常态。
    final over = event is PointerUpEvent && event.kind == .mouse && _painter.hitTest(event.localPosition);
    _hover(
      over,
      thumb: over && (_hoverTogether || _painter.hitTestOnlyThumbInteractive(event.localPosition, event.kind)),
    );
    _drag?.finish();
  }

  /// 前景轨道命中后视口不在事件路径中，将滚轮信号交还同一位置的平滑滚动管线。
  void _onSignal(PointerEventDetails event) {
    if (!_painter.hitTest(event.localPosition)) return;
    final position = _position;
    if (position is ScrollHostPosition) position.handlePointerSignal(event.pointerEvent as PointerSignalEvent);
  }

  @override
  Widget build(BuildContext context) {
    _normalColor = _config.resolveThumbColor(context, hovered: false, dragging: false);
    _hoverColor = _config.resolveThumbColor(context, hovered: true, dragging: false);
    _dragColor = _config.resolveThumbColor(context, hovered: true, dragging: true);
    _opacity.duration = _config.fadeDuration;
    _fade.curve = _config.fadeCurve;
    // 画笔要求圆角和自定义形状互斥。热切换时先清除上一种，不更换画笔或拖动会话。
    if (_config.thumbShape case final shape?) {
      _painter
        ..radius = null
        ..shape = shape;
    } else {
      _painter
        ..shape = null
        ..radius = .circular(_config.radius);
    }
    _painter
      ..textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr
      ..ignorePointer = !_config.interactive
      ..thumbOnly = _config.trackTap == .none
      ..trackColor = _config.trackColor ?? const Color(0x00000000)
      ..mainAxisMargin = _config.mainAxisMargin
      ..crossAxisMargin = _config.crossAxisMargin;
    _style();
    return NotificationListener<Notification>(
      onNotification: _notify,
      child: RepaintBoundary(
        child: Div(
          event: _config.interactive ? _input : null,
          child: CustomPaint(
            foregroundPainter: _painter,
            child: RepaintBoundary(child: widget.child),
          ),
        ),
      ),
    );
  }
}
