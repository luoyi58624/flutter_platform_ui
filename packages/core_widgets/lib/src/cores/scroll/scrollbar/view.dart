part of 'scrollbar.dart';

/// 每个轴独立维护显隐、悬停和拖动，正文不随滑块刷新而重建。
class const _ScrollbarView(
  final ScrollHostPosition position,
  final AxisDirection direction,
  final Scrollbar config,
  final Widget child,
) extends StatefulWidget {
  @override
  State<_ScrollbarView> createState() => _ScrollbarViewState();
}

class _ScrollbarViewState extends State<_ScrollbarView> with SingleTickerProviderStateMixin {
  late final _opacity = AnimationController(vsync: this, value: _config.alwaysVisible ? 1 : 0);
  final _fade = CurveTween(curve: Curves.linear);
  late final _painter = _TrackPainter(fadeoutOpacityAnimation: _opacity.drive(_fade));
  Timer? _timer;
  ({PointerEvent down, Timer timer})? _hold;
  _ThumbDrag? _drag;
  bool _hovered = false;
  bool _thumbHovered = false;
  late Color _normalColor, _hoverColor, _dragColor;

  Scrollbar get _config => widget.config;
  ScrollHostPosition? _position;
  Listenable? _dimensions, _offset;
  bool get _scrolling => _position?.isScrollingNotifier.value == true;

  double _main(Offset point) => _painter.canScroll ? _painter.mainCoordinate(point) : 0;

  @override
  void initState() {
    super.initState();
    _syncAfterLayout();
  }

  /// 动态插入滚动条时正文可能沿用原位置，不一定再次发送尺寸通知。
  void _syncAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _listen(widget.position.alive ? widget.position : null);
      _sync();
    });
  }

  @override
  void didUpdateWidget(_ScrollbarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final replaced = widget.position != oldWidget.position || widget.direction != oldWidget.direction;
    if (replaced || !_config.interactive) {
      _hovered = _thumbHovered = false;
      _endAfterLayout();
    }
    if (replaced || oldWidget.config != _config) _syncAfterLayout();
    if (replaced ||
        oldWidget.config.alwaysVisible != _config.alwaysVisible ||
        oldWidget.config.interactive != _config.interactive) {
      _timer?.cancel();
      _opacity.value = _config.alwaysVisible || _hovered || !replaced && _scrolling ? 1 : 0;
    }
  }

  /// 在重挂、停用期间不能同步向正在构建的祖先派发滚动结束通知。
  void _endAfterLayout() {
    _cancelHold();
    final drag = _drag;
    if (drag == null) return;
    _drag = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => drag.finish());
  }

  @override
  void dispose() {
    _endAfterLayout();
    _timer?.cancel();
    _listen(null);
    _painter.dispose();
    _opacity.dispose();
    super.dispose();
  }

  /// 切轴时位置对象可能复用，必须按上次拿到的物理轴订阅解绑，不能再用旧位置反查。
  void _listen(ScrollHostPosition? next) {
    final dimensions = next?.state.dimensionsListenableOf(next.axis);
    final old = _position;
    if (old == next && identical(dimensions, _dimensions)) return;
    _offset?.removeListener(_moved);
    _dimensions?.removeListener(_sync);
    old?.isScrollingNotifier.removeListener(_activity);
    _position = next;
    _dimensions = dimensions;
    if (next == null) {
      _offset = null;
      return;
    }
    final state = next.state;
    _offset = next.axis == state.axis ? state.offsetListenable : state.offset2DListenable;
    _offset!.addListener(_moved);
    dimensions?.addListener(_sync);
    next.isScrollingNotifier.addListener(_activity);
  }

  /// State 的位移包含尺寸不变的布局校正；副轴订阅二维值时跳过只改变主轴的回调。
  void _moved() {
    if (_painter.canScroll && _painter._metrics?.pixels != _position?.pixels) _sync();
  }

  void _activity() => _scrolling ? _show() : _hideLater();

  void _sync() {
    _painter.sync(_position, _config);
    if (!_painter.canScroll) {
      _hovered = _thumbHovered = false;
      _endAfterLayout();
      _style();
      _hideLater();
    }
  }

  /// 滚动、悬停和按住滑块共享同一淡入动画，拖动结束后再按配置延迟淡出。
  void _show() {
    _timer?.cancel();
    if (_opacity.status == .dismissed || _opacity.status == .reverse) _opacity.forward();
  }

  void _hideLater() {
    _timer?.cancel();
    if (_config.alwaysVisible || _hold != null || _drag != null || _hovered || _scrolling || _opacity.isDismissed) {
      return;
    }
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

  void _hover(bool value, {bool thumb = false}) {
    if (value == _hovered && thumb == _thumbHovered) return;
    _hovered = value;
    _thumbHovered = thumb;
    _style();
    value ? _show() : _hideLater();
  }

  // 由前景画笔决定轨道是否挡住正文；普通内容命中时仍能在隐藏的轨道附近唤出滑块。
  late final _input = Event(
    // builder 留白不一定存在可命中的后代。允许鼠标移入唤醒轨道，不阻挡下层的点击。
    behavior: .translucent,
    onPointerHover: _onHover,
    onPointerExit: (_) => _hover(false),
    onPointerDown: _onDown,
    onPointerMove: (event) {
      final down = _hold?.down;
      if (down != null && down.pointer == event.pointer) {
        final slop = Event.defaultConfig.longPressCancelDistance ?? kTouchSlop;
        if ((event.globalPosition - down.position).distance > slop) _cancelHold();
        return;
      }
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
    _hover(over, thumb: over && _painter.overThumb(point));
  }

  void _onDown(PointerEventDetails event) {
    if (event.buttons != kPrimaryButton || _drag != null || _hold != null) return;
    final point = event.localPosition;
    if (!_painter.hitTest(point)) return;
    final position = _position;
    if (position == null || !position.acceptsInput) return;
    if (_painter.travel <= 0 || _painter.thumbLength <= 0) return;
    final down = event.pointerEvent;
    final onThumb = _painter.hitTestOnlyThumbInteractive(point, down.kind);
    // 同一台设备可以同时有触屏和鼠标。皮肤只决定外观，输入按本次指针判断。
    if (down.kind != .mouse && (!onThumb || !TouchHaptics.accepts(down))) return;
    if (!event.eagerGesture()) return;
    if (down.kind == .mouse) {
      _beginDrag(position, down.pointer, _main(point), onThumb: onThumb, unlock: event.lockMouseDrag());
      return;
    }
    // 本节点还包着整个正文，仅命中滑块才等待长按，不能给每个正文触点注册长按。
    _show();
    _hold = (
      down: down,
      timer: Timer(Event.defaultConfig.longPressDelay ?? kLongPressTimeout, () {
        _hold = null;
        if (position != _position ||
            !position.acceptsInput ||
            !_painter.hitTestOnlyThumbInteractive(point, down.kind)) {
          _hideLater();
          return;
        }
        _beginDrag(position, down.pointer, _main(point), onThumb: true);
        if (mounted && _drag?.pointer == down.pointer && TouchHaptics.enabled) {
          unawaited(Feedback.forLongPress(context));
        }
      }),
    );
  }

  /// 未到长按门槛就移动、抬起、取消或卸载，不创建滚动活动，也不发送系统反馈。
  void _cancelHold() {
    if (_hold == null) return;
    _hold!.timer.cancel();
    _hold = null;
    _hideLater();
  }

  void _beginDrag(
    ScrollHostPosition position,
    int pointer,
    double main, {
    required bool onThumb,
    VoidCallback? unlock,
  }) {
    // 抓住滑块保留原抓点；按下空轨立即把中心移到指针下，后续沿用同一次拖动。
    final grab = onThumb ? ((main - _painter.thumbStart) / _painter.thumbLength).clamp(0.0, 1.0) : .5;
    late final _ThumbDrag drag;
    drag = _ThumbDrag(position, pointer, grab, () {
      // 卸载或禁用时 _drag 会先被清空，活动收尾仍须解锁。
      unlock?.call();
      if (_drag != drag) return;
      _drag = null;
      _style();
      _hideLater();
    });
    _drag = drag;
    _style();
    _show();
    position.beginThumb(drag.dispose);
    if (!onThumb) drag.move(main, _painter);
  }

  void _onUp(PointerEvent event) {
    if (event.pointer == _hold?.down.pointer) return _cancelHold();
    if (event.pointer != _drag?.pointer) return;
    // 按住期间没有 Hover 事件，拖出轨道但仍停在视口内时也要恢复常态。
    final over = event is PointerUpEvent && event.kind == .mouse && _painter.hitTest(event.localPosition);
    _hover(over, thumb: over && _painter.overThumb(event.localPosition));
    _drag?.finish();
  }

  /// 前景轨道命中后视口不在事件路径中，将滚轮信号交还同一位置的平滑滚动管线。
  void _onSignal(PointerEventDetails event) {
    if (!_painter.hitTest(event.localPosition)) return;
    final position = _position;
    position?.handlePointerSignal(event.pointerEvent as PointerSignalEvent, event);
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
      ..textDirection = Directionality.maybeOf(context) ?? .ltr
      ..ignorePointer = !_config.interactive
      ..trackColor = _config.trackColor ?? const .new(0x00000000)
      ..mainAxisMargin = _config.mainAxisMargin
      ..crossAxisMargin = _config.crossAxisMargin;
    _style();
    return RepaintBoundary(
      child: Div(
        event: _config.interactive ? _input : null,
        child: CustomPaint(
          foregroundPainter: _painter,
          child: RepaintBoundary(child: widget.child),
        ),
      ),
    );
  }
}
