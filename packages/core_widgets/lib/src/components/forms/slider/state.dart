part of 'slider.dart';

/// 单值和区间共用同一套交互。模型存已提交值，拖动只在需要时保留预览。
class SliderState<D> extends State<Slider<D>>
    with ModelValueMixin<Slider<D>, D>, FormModelValueMixin<Slider<D>, D>, SingleTickerProviderStateMixin {
  late int _digits = widget._precision;
  late List<SliderMark> _marks = .unmodifiable(widget._createMarks(_digits));
  late bool _hasMarkLabels = marks.any((mark) => mark.label != null);
  bool get _showMarkLabels => !widget._isRaw && _hasMarkLabels;

  /// 按数值升序排列的有效刻度。
  List<SliderMark> get marks => _marks;

  /// 退化区间和没有可选刻度的滑块不可交互。
  bool get disabled =>
      widget.disabled || widget._span <= 0 || !widget._span.isFinite || widget._marksOnly && marks.isEmpty;

  int _markIndex(double amount) =>
      lowerBound<SliderMark>(marks, .new(value: amount), compare: (a, b) => a.value.compareTo(b.value));

  /// 指针、键盘、读屏和外部模型统一吸附；等距时取较大值。
  double _normalize(double amount) {
    final x = amount.isFinite ? amount.clamp(widget.min, widget.max) : widget.min;
    if (!widget._marksOnly) return widget._snap(x, _digits);
    if (marks.isEmpty) return widget.min;
    final i = _markIndex(x);
    if (i == 0) return marks.first.value;
    if (i == marks.length) return marks.last.value;
    return Slider._closer(x, marks[i - 1].value, marks[i].value);
  }

  /// 每个端点只有一个已提交的位置。外部列表和表单里的整数在入口转换，不在绘制时反复排序。
  late List<double> _current;
  List<double>? _preview;
  int _activeIndex = 0;
  bool _changed = false;

  List<double> _valuesOf(Object? raw) {
    double read(Object? v, double fallback) => _normalize(v is num ? v.toDouble() : fallback);
    if (!widget.isRange) return [read(raw, widget.min)];
    final list = raw is List ? raw : const [];
    return [read(list.firstOrNull, widget.min), read(list.elementAtOrNull(1), widget.max)]..sort();
  }

  D _model(List<double> points) => (widget.isRange ? List<double>.of(points) : points.first) as D;

  @override
  D get defaultValue => (widget.isRange ? <double>[widget.min, widget.max] : widget.min) as D;

  @override
  D? coerceFormValue(Object? raw) => (widget.isRange ? raw is List : raw is num) ? _model(_valuesOf(raw)) : null;

  @override
  D get value => _model(_current);

  @override
  void setValue(D next) => _commit(_valuesOf(next));

  /// 外部赋值先吸附；拖动预览已吸附，可以直接提交。
  void _commit(List<double> points) {
    if (!listEquals(points, _current)) super.setValue(_model(points));
  }

  @override
  void didChangeValue(D previous) {
    final next = _valuesOf(super.value);
    _changed = !listEquals(next, _current);
    if (!_changed) return;
    _current = next;
    // 即时拖动会回写自己的预览；只有外部改值才中断这次操作。
    if (widget.commitOnEnd || !listEquals(next, _preview)) _reset();
  }

  @override
  void notifyChanged(D next) {
    if (widget.value != null) return super.notifyChanged(next);
    if (_changed) super.notifyChanged(value);
  }

  /// 尚未提交的吸附值；没有操作时等同于 [value]。
  D get previewValue => _model(_preview ?? _current);

  /// 各端点的预览快照。
  @protected
  List<double> get previewValues => .unmodifiable(_preview ?? _current);

  /// 当前操作的端点编号。穿过另一端后跟随正在拖动的滑块。
  int get activeThumbIndex => _activeIndex;

  /// 是否正在调整。
  bool get changing => _preview != null;

  /// 开始调整指定端点。单值滑块使用索引 0。
  void beginChange(int index) {
    if (!mounted || disabled || changing) return;
    RangeError.checkValidIndex(index, _current);
    _activeIndex = index;
    setState(() => _preview = .of(_current));
    widget.onChangeStart?.call(value);
  }

  /// 禁止交叉时，另一个端点就是可达边界。
  double _limit(int index, double amount) {
    if (!widget.disableSwap) return amount;
    final other = _current[1 - index];
    return index == 0 ? math.min(other, amount) : math.max(other, amount);
  }

  /// 返回吸附前的连续位置，只有跨档时才提交新值。
  double updateChange(double amount) {
    final points = _preview;
    if (points == null || disabled) return _current[_activeIndex];
    final raw = _limit(_activeIndex, amount.isFinite ? amount.clamp(widget.min, widget.max) : widget.min);
    final next = _normalize(raw);
    final other = 1 - _activeIndex;
    final swap = widget.isRange && (_activeIndex == 0 ? raw > points[1] : raw < points[0]);
    if (!swap && points[_activeIndex] == next) return raw;
    if (swap) {
      points[_activeIndex] = points[other];
      _activeIndex = other;
    }
    setState(() => points[_activeIndex] = next);
    if (!widget.commitOnEnd) {
      // 同一帧拖离再回到原位，也要用最后的请求覆盖上一个待回传值。
      if (widget.value != null) {
        notifyChanged(_model(points));
      } else {
        _commit(points);
      }
    }
    return raw;
  }

  /// 正常结束时才写回延迟提交的值。
  void endChange() {
    final points = _preview;
    if (points == null) return;
    setState(() => _preview = null);
    if (widget.commitOnEnd) _commit(points);
    widget.onChangeEnd?.call(widget.value == null ? value : _model(points));
  }

  /// 取消未提交的预览，不触发结束回调。
  void cancelChange() {
    if (changing) setState(_reset);
  }

  /// 一次完成调节，返回值是否改变。
  bool adjust(int index, double next) {
    if (!mounted || disabled || changing || _limit(index, _normalize(next)) == _current[index]) return false;
    beginChange(index);
    updateChange(next);
    endChange();
    return true;
  }

  // 单值由外层 Div 接收焦点；区间的两个滑块各有独立的 Tab 落点。
  FocusNode? _startFocus, _endFocus;
  final _visibility = List<FocusVisibility?>.filled(2, null);
  bool _focusVisible = false;

  FocusNode _focusFor(int index) => index == 0 ? widget.focusNode ?? (_startFocus ??= .new()) : (_endFocus ??= .new());

  /// 只替换换绑的监听器，不影响另一端已经显示的键盘焦点环。
  void _bindFocus() {
    for (var i = 0; i < _visibility.length; i++) {
      final node = widget.isRange ? _focusFor(i) : null;
      if (_visibility[i]?.node == node) continue;
      _visibility[i]?.dispose();
      _visibility[i] = node == null ? null : (FocusVisibility(node)..addListener(_refresh));
    }
  }

  /// 当前是否应显示键盘焦点环。
  bool isThumbFocused(int index) =>
      !disabled && (widget.isRange ? !_active && _visibility[index]!.value : _focusVisible);

  /// 一档按实际刻度移动，末档不足一个步长时也能返回上一个格点。
  double _adjacent(int index, bool increase, {bool page = false}) {
    final amount = _current[index];
    if (widget._marksOnly) {
      final i = _markIndex(amount) + (increase ? 1 : -1);
      return i < 0 || i >= marks.length ? amount : marks[i].value;
    }
    final step = widget.step ?? widget._span / 100;
    if (!page && !increase && widget.step != null && amount == widget.max) {
      final ticks = (widget._span / step).floorToDouble();
      if (ticks.isFinite) {
        final last = _normalize(widget.min + ticks * step);
        if (last < amount) return last;
      }
    }
    final delta = page ? math.max(step, widget._span / 10) : step;
    return _normalize(amount + (increase ? delta : -delta));
  }

  void _adjust(int index, double next) {
    final focused = _focusFor(index).hasPrimaryFocus;
    if (adjust(index, next) && focused && _activeIndex != index) FocusUtil.requestFocus(_focusFor(_activeIndex));
  }

  bool _handleKey(int index, LogicalKeyboardKey? key) {
    if (disabled || !_focusFor(index).hasPrimaryFocus) return false;
    final next = switch (key) {
      .home => widget.min,
      .end => widget.max,
      .arrowUp => _adjacent(index, true),
      .arrowDown => _adjacent(index, false),
      .arrowLeft => _adjacent(index, _rtl && !_vertical),
      .arrowRight => _adjacent(index, !_rtl || _vertical),
      .pageUp => _adjacent(index, true, page: true),
      .pageDown => _adjacent(index, false, page: true),
      _ => null,
    };
    if (next == null) return false;
    _adjust(index, next);
    return true;
  }

  /// 读屏每次激活时重新读取模型，连续操作不会沿用上一帧的旧值。
  SemanticsProperties _semantics(int index) {
    final source = widget;
    void move(bool up) {
      if (mounted && identical(widget, source)) _adjust(index, _adjacent(index, up));
    }

    final amount = _current[index];
    final up = _limit(index, _adjacent(index, true));
    final down = _limit(index, _adjacent(index, false));
    return .new(
      slider: true,
      textDirection: _rtl ? .rtl : .ltr,
      enabled: !disabled,
      value: _valueText(index, amount),
      increasedValue: _valueText(index, up),
      decreasedValue: _valueText(index, down),
      onIncrease: disabled || up == amount ? null : () => move(true),
      onDecrease: disabled || down == amount ? null : () => move(false),
    );
  }

  // 自动刻度留白和平台外层绘制可能随构造切换，焦点和事件始终跟随同一个交互节点。
  final _control = GlobalKey();
  VoidCallback? _stopObserving;
  int? _pointer;
  PointerDeviceKind? _drag;
  double? _raw, _hoverAxis;
  bool _hitThumb = false, _tapping = false;
  bool get _active => _pointer != null && changing;

  /// 按压和拖动只高亮当前端点。
  bool isThumbPressed(int index) => !disabled && _pointer != null && (changing || _tapping) && index == _activeIndex;

  /// 轨道上的悬停不点亮端点。
  bool isThumbHovered(int index) => !disabled && _hoverAxis != null && _hitTest(_hoverAxis!) == index;

  /// 是否为该端点显示数值提示。
  bool showValueLabel(int index) {
    RangeError.checkValidIndex(index, _current);
    return !disabled &&
        switch (widget.valueLabelDisplay) {
          .off => false,
          .on => true,
          .auto => isThumbPressed(index) || isThumbFocused(index) || isThumbHovered(index),
        };
  }

  /// 提示显示吸附后的预览值，读屏使用同一套格式。
  String valueText(int index) => _valueText(index, (_preview ?? _current)[index]);

  String _valueText(int index, double value) =>
      widget.valueLabelFormat?.call(value, index) ??
      (value == value.truncateToDouble() ? value.toStringAsFixed(0) : value.toString());

  void _reset() {
    _pointer = null;
    _drag = null;
    _raw = null;
    _preview = null;
    _stopObserving?.call();
    _stopObserving = null;
  }

  void _cancel(PointerEvent event) {
    if (event.pointer == _pointer) setState(_reset);
  }

  double _coordinate(GestureDetails event) {
    final box = _control.currentContext!.findRenderObject() as RenderDiv;
    return _axisPoint(box.globalToContent(event.globalPosition));
  }

  int _nearest(double x) {
    if (!widget.isRange) return 0;
    final a = _center(0), b = _center(1);
    final da = (x - a).abs(), db = (x - b).abs();
    if (da != db) return da < db ? 0 : 1;
    return (_reversed ? x > a : x < a) ? 0 : 1;
  }

  int? _hitTest(double x) {
    final i = _nearest(x);
    return (x - _center(i)).abs() <= _thumbSize / 2 ? i : null;
  }

  void _hover(GestureDetails event) {
    final old = _hoverAxis;
    final x = _hoverAxis = _coordinate(event);
    if ((old == null ? null : _hitTest(old)) != _hitTest(x)) _refresh();
  }

  void _down(PointerEventDetails event) {
    if (disabled || changing || event.buttons != kPrimaryButton) return;
    final down = event.pointerEvent;
    _pointer = down.pointer;
    final x = _coordinate(event);
    _activeIndex = _nearest(x);
    _hitThumb = (x - _center(_activeIndex)).abs() <= _thumbSize / 2;
    if (_hitThumb || !widget.relativeDrag) event.lockMouseDrag();
    if (down.kind == .touch) {
      // 第二指可以落在滑块外，但不能跨窗口取消正在进行的预览。
      _stopObserving ??= EventEngin.observe((e) {
        if (e is PointerDownEvent && e.kind == .touch && e.pointer != _pointer) setState(_reset);
      }, viewId: down.viewId);
    }
    if (down.kind == .mouse && !_hitThumb && !widget.relativeDrag) _start(event);
  }

  /// 点击轨道直接定位。相对拖动只计算识别成功后的位移，绝对拖动从首帧开始跟手。
  void _start(GestureDetails event) {
    if (disabled || _pointer == null || event.pointer != _pointer) return;
    if (!changing) {
      FocusUtil.requestFocus(_focusFor(_activeIndex), reason: .pointer);
      beginChange(_activeIndex);
    }
    if (event is DragEventDetails) _drag = event.pointerEvent.kind;
    if (_drag == null ? !_hitThumb : !widget.relativeDrag) _move(event);
  }

  void _move(GestureDetails event) {
    if (!_active || event.pointer != _pointer || _extent == 0) return;
    final double next;
    if (event is DragEventDetails && widget.relativeDrag) {
      final delta = _axisPoint(event.localDelta);
      if (delta == 0) return;
      next = (_raw ?? _preview![_activeIndex]) + (_reversed ? -delta : delta) * widget._span / _extent;
    } else {
      final fraction = (_physical(_coordinate(event)) - _inset) / _extent;
      next = widget.min + fraction * widget._span;
    }
    if (_drag == .touch && _raw == null && !widget.relativeDrag) _startMotion();
    final previous = _activeIndex;
    final raw = updateChange(next);
    if (_drag != null) setState(() => _raw = raw);
    if (previous != _activeIndex) {
      if (_drag == .touch) _from = .new(_from.dy, _from.dx);
      FocusUtil.requestFocus(_focusFor(_activeIndex), reason: .pointer);
    }
  }

  void _finish(GestureDetails event) {
    if (_pointer == null || event.pointer != _pointer) return;
    endChange();
    _reset();
  }

  Event _events(bool single) => .new(
    onPointerDown: _down,
    onPointerCancel: _cancel,
    onPointerEnter: _hover,
    onPointerHover: _hover,
    onPointerExit: (_) => setState(() => _hoverAxis = null),
    onPointerUp: (event) {
      if (event.pointer != _pointer || _drag != null) return;
      // 抬手后才裁决点击，尚未开始的操作留给 onTap。
      _stopObserving?.call();
      _stopObserving = null;
      if (changing) _finish(event);
    },
    onTap: (event) {
      _start(event);
      _finish(event);
    },
    onHorizontalDragStart: _vertical ? null : _start,
    onHorizontalDragUpdate: _vertical ? null : _move,
    onHorizontalDragEnd: _vertical ? null : _finish,
    onHorizontalDragCancel: _vertical ? null : _cancel,
    onVerticalDragStart: _vertical ? _start : null,
    onVerticalDragUpdate: _vertical ? _move : null,
    onVerticalDragEnd: _vertical ? _finish : null,
    onVerticalDragCancel: _vertical ? _cancel : null,
    onKeyDown: single ? _key : null,
    onKeyRepeat: single ? _key : null,
    onBlur: single
        ? (_) {
            if (_active) setState(_reset);
          }
        : null,
  );

  void _key(KeyEventDetails event) {
    if (_handleKey(0, event.logicalKey)) event.preventDefault();
  }

  // 始终在一条正向数轴上计算，只有读写屏幕坐标时才翻转。
  bool _rtl = false;
  double _width = 0;
  bool get _vertical => widget.orientation == .vertical;
  bool get _reversed => _vertical || _rtl;
  double _axisPoint(Offset point) => _vertical ? point.dy : point.dx;
  double _physical(double x) => _reversed ? _width - x : x;
  double get _inset => math.min(_width, math.max(_thumbSize, theme.trackHeight!)) / 2;
  double get _extent => _width - _inset * 2;
  double _center(int index) => _physical(_position(index == 0 ? _display.dx : _display.dy));

  double _position(double amount) {
    if (widget._span <= 0 || !widget._span.isFinite) return _inset;
    return _inset + (amount.clamp(widget.min, widget.max) - widget.min) / widget._span * _extent;
  }

  // 两个分量分别保存起点和终点。绘制插值不回写模型。
  late final _motion = AnimationController(vsync: this, value: 1);
  Offset _from = .zero, _display = .zero;
  Offset? _target;

  void _startMotion() {
    if (_motion.duration == .zero) return;
    _from = _display;
    _motion.forward(from: 0);
  }

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final view = Div.of(context);
    _tapping = view.hasTap;
    _focusVisible = view.hasFocusVisible;
    if (!view.hasHover) _hoverAxis = null;

    final main = _vertical ? constraints.maxHeight : constraints.maxWidth;
    final length = main.isFinite ? main : 144.0;
    final thickness = math.max(theme.height!, math.max(theme.trackHeight!, _thumbSize));
    final size = constraints.constrain(_vertical ? .new(thickness, length) : .new(length, thickness));
    _width = _vertical ? size.height : size.width;
    final cross = _vertical ? size.width : size.height;
    final points = _preview ?? _current;
    double position(int index) => index == _activeIndex ? _raw ?? points[index] : points[index];
    final target = Offset(position(0), position(points.length - 1));
    // 绝对触摸拖动只在起拖时过渡一次。鼠标与相对拖动始终跟手，松开再吸附。
    if (_target == null || _motion.duration == .zero || _raw != null && (_drag != .touch || widget.relativeDrag)) {
      if (!_motion.isCompleted) _motion.value = 1;
    } else if (_raw == null && target != _target) {
      _startMotion();
    }
    _target = target;
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final frame = Offset.lerp(_from, target, (theme.settleCurve ?? Curves.easeOut).transform(_motion.value))!;
        _display = frame.dx <= frame.dy ? frame : .new(frame.dy, frame.dx);
        final low = widget.isRange ? _display.dx : widget.min;
        final high = _display.dy;
        return SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            alignment: .topLeft,
            clipBehavior: .none,
            children: [
              if (_skin.rail != null || _skin.fill != null || _skin.buffer != null && widget.buffer != null)
                _buildRail(low, high),
              if (_skin.markBuilder != null || _showMarkLabels)
                for (final mark in marks) ...[
                  if (_skin.markBuilder case final build?)
                    _anchor(
                      _position(mark.value),
                      cross / 2,
                      build(context, mark, mark.value >= low && mark.value <= high),
                    ),
                  if (_showMarkLabels && mark.label != null)
                    _anchor(_position(mark.value), cross + 10, Div(child: mark.label)),
                ],
              if (widget.isRange) _positionThumb(context, 1 - _activeIndex, cross),
              _positionThumb(context, _activeIndex, cross),
              if (_skin.valueLabelBuilder case final build?)
                for (var i = 0; i < points.length; i++)
                  if (showValueLabel(i))
                    _anchor(_position(i == 0 ? _display.dx : high), cross / 2, build(context, i, valueText(i))),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRail(double start, double stop) {
    Widget segment(double a, double b, Widget child) =>
        Positioned(left: _position(a) - _inset, width: _position(b) - _position(a), top: 0, bottom: 0, child: child);
    final buffer = widget.buffer;
    final rail = SizedBox(
      height: theme.trackHeight!,
      width: _extent,
      child: Stack(
        alignment: .topLeft,
        children: [
          if (_skin.rail case final rail?) Positioned.fill(child: rail),
          if (_skin.buffer != null && buffer != null && buffer.isFinite)
            segment(widget.min, math.max(buffer, stop), _skin.buffer!),
          if (_skin.fill case final fill?) segment(start, stop, fill),
        ],
      ),
    );
    return Positioned.fill(
      child: IgnorePointer(
        child: Div(
          style: .new(alignment: .center, transform: !_vertical && _rtl ? const .scaleX(-1) : null),
          child: _vertical ? RotatedBox(quarterTurns: -1, child: rail) : rail,
        ),
      ),
    );
  }

  // 在稳定的数值中心锚定视觉；视觉宽高变化不参与数值映射。
  Widget _anchor(double position, double crossPosition, Widget child) {
    return Positioned(
      left: _vertical ? crossPosition : _physical(position),
      top: _vertical ? _physical(position) : crossPosition,
      child: FractionalTranslation(
        translation: const .new(-.5, -.5),
        child: IgnorePointer(child: child),
      ),
    );
  }

  Widget _positionThumb(BuildContext context, int index, double cross) {
    final center = _center(index);
    final size = _thumbSize;
    Widget child = _skin.thumbBuilder?.call(context, index) ?? const SizedBox.expand();
    if (widget.isRange) {
      child = Div(
        semantics: .new(container: true, properties: _semantics(index)),
        child: Focus(
          focusNode: _focusFor(index),
          canRequestFocus: !disabled,
          onFocusChange: (focused) {
            if (!focused && _active && index == _activeIndex) setState(_reset);
          },
          onKeyEvent: (_, event) =>
              (event is KeyDownEvent || event is KeyRepeatEvent) && _handleKey(index, event.logicalKey)
              ? .handled
              : .ignored,
          child: child,
        ),
      );
    }
    return Positioned(
      key: ValueKey('slider-thumb-$index'),
      left: (_vertical ? cross / 2 : center) - size / 2,
      top: (_vertical ? center : cross / 2) - size / 2,
      width: size,
      height: size,
      child: child,
    );
  }

  @override
  void initState() {
    super.initState();
    _current = _valuesOf(super.value);
    _bindFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rtl = Directionality.maybeOf(context) == .rtl;
    if (_rtl != rtl && _pointer != null) _reset();
    _rtl = rtl;
  }

  @override
  void didUpdateWidget(covariant Slider<D> oldWidget) {
    final modeChanged = widget.isRange != oldWidget.isRange;
    if (modeChanged || widget.focusNode != oldWidget.focusNode) _bindFocus();
    if (modeChanged) {
      _target = null;
      _activeIndex = 0;
    }
    final scaleChanged =
        widget.min != oldWidget.min ||
        widget.max != oldWidget.max ||
        widget.step != oldWidget.step ||
        widget.marks != oldWidget.marks;
    if (scaleChanged) {
      _digits = widget._precision;
      _marks = .unmodifiable(widget._createMarks(_digits));
      _hasMarkLabels = marks.any((mark) => mark.label != null);
    }
    if (modeChanged || scaleChanged) _current = _valuesOf(super.value);
    if (disabled ||
        scaleChanged ||
        modeChanged ||
        widget._isRaw != oldWidget._isRaw ||
        widget.orientation != oldWidget.orientation ||
        widget.relativeDrag != oldWidget.relativeDrag ||
        widget.commitOnEnd != oldWidget.commitOnEnd ||
        widget.disableSwap != oldWidget.disableSwap ||
        widget.modelValue != oldWidget.modelValue) {
      _reset();
    }
    super.didUpdateWidget(oldWidget);
  }

  @override
  void deactivate() {
    _reset();
    super.deactivate();
  }

  @override
  void dispose() {
    _motion.dispose();
    for (final indicator in _visibility) {
      indicator?.dispose();
    }
    _startFocus?.dispose();
    _endFocus?.dispose();
    super.dispose();
  }

  /// 焦点换绑可能在构建中触发，延后刷新避免重入。
  void _refresh() {
    if (!mounted) return;
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == .persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  late SliderStyle _skin;
  double get _thumbSize => _skin.thumbSize ?? theme.thumbSize?.shortestSide ?? 20;

  /// 普通构造合并祖先预设和实例配置；自绘时仅包含本次声明的构建器和布局参数。
  SliderThemeData get theme => _theme;
  late SliderThemeData _theme;

  /// 单值和区间共用平台轨道。自定义 builder 可调用此方法复用平台的端点，尺寸与动效由主题统一决定。
  @mustCallSuper
  SliderStyle buildDefaultStyle() {
    final accent = theme.color ?? StyleContext(context).textStyle.color ?? const Color(0xff808080);
    return .new(
      buffer: widget.buffer == null ? null : Div(style: .new(bgColor: accent.withValues(alpha: .32))),
      markBuilder: (_, _, selected) => Div(
        style: .new(
          width: 2,
          height: 2,
          borderRadius: .circular(1),
          bgColor: selected ? const .new(0xffffffff) : accent,
        ),
      ),
      valueLabelBuilder: (_, _, text) => ExcludeSemantics(
        child: Div(
          style: .new(
            transform: _vertical ? const .translate(34, 0) : const .translate(0, -30),
            padding: const .symmetric(horizontal: 7, vertical: 3),
            borderRadius: .circular(5),
            fontSize: 12,
            bgColor: const .new(0xe6242424),
            color: const .new(0xffffffff),
          ),
          child: text,
        ),
      ),
      style: theme.style,
    );
  }

  /// 先确定绘制层和尺寸，再由同一个交互节点负责两种外观的定位、事件和读屏。
  Style? _resolveStyle(BuildContext context) {
    final raw = widget._rawStyle;
    if (raw != null) {
      _theme = .new(builder: raw.builder, height: 0, trackHeight: raw.trackHeight, settleDuration: .zero);
      _motion.duration = .zero;
      _skin = raw.builder(context, this);
      return _skin.style?.merge(widget.style) ?? widget.style;
    }
    final shared = StyleContext(context).getVar<SliderThemeData>(Tokens.slider);
    final local = widget.style?.vars?[Tokens.slider] as SliderThemeData?;
    _theme = shared?.merge(local) ?? local ?? const .new();
    assert(theme.trackHeight != null && theme.height != null, '请在 Tokens.slider 中配置 height 和 trackHeight。');
    assert(theme.settleDuration?.isNegative != true);
    _motion.duration = MediaQuery.maybeDisableAnimationsOf(context) == true
        ? .zero
        : theme.settleDuration ?? const .new(milliseconds: 120);
    _skin = theme.builder?.call(context, this) ?? buildDefaultStyle();
    final style = _skin.style?.merge(widget.style) ?? widget.style ?? const Style();
    return style.copyWith(
      width: style.width ?? (_vertical ? null : '100%'),
      userSelect: style.userSelect ?? UserSelect.none,
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = _resolveStyle(context);
    final single = !widget.isRange;
    final slider = Div(
      key: _control,
      disabled: disabled,
      focusNode: single ? _focusFor(0) : null,
      style: style,
      event: _events(single),
      semantics: single ? .new(container: true, properties: _semantics(0)) : null,
      child: LayoutBuilder(builder: _layout),
    );
    if (!_showMarkLabels) return slider;
    return Padding(padding: _vertical ? const .only(right: 24) : const .only(bottom: 24), child: slider);
  }
}
