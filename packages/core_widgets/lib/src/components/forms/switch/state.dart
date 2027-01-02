part of 'switch.dart';

/// 开关的唯一值和交互状态。拖动只更新预览，松手后仍要等待切换确认。
abstract class SwitchState extends State<Switch> with ModelValueMixin<Switch, bool>, FormModelValueMixin<Switch, bool> {
  @override
  bool get defaultValue => false;

  /// 平台轨道和滑块读取的交互区样式。
  Style get style => _style;
  late Style _style;

  Object? _boundSource;
  String? _boundProp;
  int _bindingRevision = 0;
  int _valueRevision = 0;
  int _pendingChanges = 0;

  /// 异步回调尚未完成时保留焦点，暂不接受新的切换。
  bool get loading => _pendingChanges != 0;

  Object? get _source => widget.modelValue ?? formState?.resetIdentity;
  bool get _stillBound => identical(_source, _boundSource) && _boundProp == formProp;

  /// 重置可能原地恢复同一个 Map 且字段值不变。即使没有值变更，也要丢弃旧手势和旧确认。
  void _checkBinding() {
    if (_stillBound) return;
    _boundSource = _source;
    _boundProp = formProp;
    _bindingRevision++;
    _pendingChanges = 0;
    _resetDrag();
  }

  int? _pointer;
  double _downX = 0, _extent = 0;

  /// 平台滑块监听这一个预览值。null 表示显示已确认的模型值。
  @protected
  final dragPosition = ValueNotifier<double?>(null);

  /// 自绘手势优先；内置开关按轨道内宽和滑块宽度计算行程。
  @protected
  double Function(Size)? get dragExtent => widget.drag?.extent ?? (widget.builder == null ? _travel : null);

  double _travel(Size size) {
    final track = themeData?.trackStyle?.resolveEnvironment(context, selected: value);
    final width = Style.resolveLength(track?.width, size.width) ?? size.width;
    final inner = width.clamp(0.0, size.width) - (track?.padding?.horizontal ?? 0);
    if (inner <= 0) return 0;
    final thumb = themeData?.thumbStyle?.resolveEnvironment(context, selected: value);
    return inner - (Style.resolveLength(thumb?.width, inner) ?? inner);
  }

  bool get _hasLabel => widget.label != null || widget.labelBuilder != null;

  @override
  void dispose() {
    _pointer = null;
    dragPosition.dispose();
    super.dispose();
  }

  late final _tapEvent = Event(
    config: const .new(keyboardActivation: .space),
    onTap: (event) {
      if (!event.defaultPrevented) toggle();
    },
  );

  Event get _toggleEvent {
    if (_hasLabel) return _labelEvent;
    return dragExtent == null || loading ? _tapEvent : _slideEvent;
  }

  // 大范围滑动后指针仍可能留在行内，不能把翻页或未被消费的横滑当作点击。
  late final _labelEvent = _tapEvent.copyWith(
    config: const EventConfig(keyboardActivation: .space, tapCancelDistance: kTouchSlop),
  );

  // 独立开关仍在原节点同时处理点击和拖动，不添加额外的命中层。
  late final _slideEvent = _withDrag(_tapEvent, context);

  Event _withDrag(Event event, BuildContext handle) => event.copyWith(
    onDragDown: (DragEventDetails event) {
      if (!mounted) return;
      // 引擎允许拖动换指且不会重发 Start。开关没有接力语义，必须主动结束第一指预览。
      if (event.pointerCount > 1 || dragPosition.value != null) {
        _resetDrag();
        return;
      }
      _pointer = event.pointer;
      _downX = event.localX;
      // 触摸默认的 18 像素可能超过整个滑块行程，导致拖到一半仍被当成点击。
      // 只给短距离的横向手势留出轻微抖动，鼠标仍沿用设备自身的精准容差。
      if (event.pointerEvent.kind == .touch) event.setDragStartDistance(4);
    },
    onHorizontalDragStart: (DragEventDetails event) {
      // 回拖到点击热区再抬起也只算拖动；按下时不能提前抢走父级的纵向滚动。
      if (event.pointer != _pointer) return;
      _extent = dragExtent?.call(handle.size ?? .zero) ?? 0;
      if (!_extent.isFinite || _extent <= 0 || !event.eagerGesture(cancelSelfTap: true)) {
        _resetDrag();
        return;
      }
      _move(event);
    },
    onHorizontalDragUpdate: _move,
    onHorizontalDragEnd: (event) => _move(event, end: true),
    onHorizontalDragCancel: (event) {
      if (event.pointer == _pointer) _resetDrag();
    },
  );

  /// 以按下点为基准，避免点击滑块边缘或超过起拖阈值时突然跳位。
  /// 只给外观预览，不写模型、不校验表单，也不接管父级纵向滚动。
  void _move(DragEventDetails event, {bool end = false}) {
    if (event.pointer != _pointer || widget.disabled || loading || dragExtent == null) return;
    final delta = (event.localX - _downX) / _extent;
    final offset = Directionality.of(context) == .rtl ? -delta : delta;
    final position = ((value ? 1.0 : 0.0) + offset).clamp(0.0, 1.0);
    if (end) {
      _resetDrag();
      if (value ? position < .5 : position > .5) toggle();
    } else if (dragPosition.value != position) {
      dragPosition.value = position;
      widget.drag?.preview(position);
    }
  }

  void _resetDrag([Switch? previous]) {
    _pointer = null;
    if (dragPosition.value == null) return;
    dragPosition.value = null;
    (previous ?? widget).drag?.preview(null);
  }

  /// 由点击、键盘、读屏或拖动发起切换，异步确认后才提交。
  void toggle() {
    if (!mounted || widget.disabled || loading || dragPosition.value != null || !_stillBound) return;
    final next = !value;
    final revision = _valueRevision;
    final result = widget.onChanged?.call(next);
    if (result is Future<void>) {
      unawaited(_trackChange(result, next: next, revision: revision));
    } else if (mounted && revision == _valueRevision && _stillBound) {
      commitValue(next);
    }
  }

  @override
  void notifyChanged(bool next) {
    final result = widget.onChanged?.call(next);
    if (result is Future<void>) unawaited(_trackChange(result));
  }

  Future<void> _trackChange(Future<void> result, {bool? next, int? revision}) async {
    final binding = _bindingRevision;
    if (_pendingChanges++ == 0 && mounted) setState(() {});
    try {
      await result;
      if (mounted &&
          next != null &&
          binding == _bindingRevision &&
          revision == _valueRevision &&
          !widget.disabled &&
          _stillBound) {
        commitValue(next);
      }
    } catch (error, stack) {
      FlutterError.reportError(
        .new(
          exception: error,
          stack: stack,
          library: 'core_widgets',
          context: ErrorDescription('while handling Switch.onChanged'),
        ),
      );
    } finally {
      // 同一模型的多个外部通知共享忙碌状态；旧绑定的完成不能扣减新计数。
      if (binding == _bindingRevision && --_pendingChanges == 0 && mounted) setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkBinding();
  }

  @override
  void didChangeValue(bool previous) {
    _resetDrag();
    _valueRevision++;
    super.didChangeValue(previous);
  }

  @override
  void didUpdateWidget(covariant Switch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkBinding();
    final hadLabel = oldWidget.label != null || oldWidget.labelBuilder != null;
    if ((oldWidget.drag != null && widget.drag == null) || hadLabel != _hasLabel) {
      _resetDrag(oldWidget);
    }
    if (widget.value != oldWidget.value || widget.disabled != oldWidget.disabled) {
      _resetDrag();
      _valueRevision++;
    }
  }

  /// 构建时合并一次，外观、反馈和拖动读取同一份配置。
  @protected
  SwitchThemeData? get themeData => _themeData;
  SwitchThemeData? _themeData;

  /// 交互区域样式。平台只补充自己的布局和反馈。
  @protected
  @mustCallSuper
  Style buildDefaultStyle() => themeData?.style ?? const .new();

  /// 构建轨道和滑块；context 位于交互节点内，可读取按下和选中状态。
  @protected
  Widget buildIndicator(BuildContext context);

  /// 在开关的交互节点上绘制平台反馈。
  @protected
  Widget buildFeedback(Div item) => item;

  /// 标签和滑块共用同一个焦点；只有滑块区域接收横向拖动。
  @protected
  Widget buildLabel(Widget indicator) => Row(
    mainAxisSize: .min,
    spacing: 8,
    children: [
      indicator,
      Flexible(child: Div(child: widget.label)),
    ],
  );

  Widget _buildIndicator(BuildContext context) {
    Widget indicator = widget.builder?.call(context, loading) ?? buildIndicator(context);
    if (!_hasLabel) return indicator;
    if (dragExtent != null) {
      final child = indicator;
      indicator = Builder(
        builder: (handle) =>
            Div(event: widget.disabled || loading ? null : _withDrag(const .new(), handle), child: child),
      );
    }
    return widget.labelBuilder?.call(indicator) ?? buildLabel(indicator);
  }

  @override
  Widget build(BuildContext context) {
    final active = !widget.disabled && !loading;
    final inherited = StyleContext(context).getVar<SwitchThemeData>(Tokens.switchControl);
    final local = widget.style?.vars?[Tokens.switchControl] as SwitchThemeData?;
    _themeData = inherited?.merge(local) ?? local;
    _style = buildDefaultStyle().merge(widget.style);
    final item = Div(
      focusNode: widget.focusNode,
      style: style,
      selected: value,
      event: widget.disabled ? null : _toggleEvent,
      disabled: widget.disabled,
      semantics: .new(
        container: true,
        mergeDescendants: true,
        label: widget.semanticLabel,
        toggled: value,
        enabled: active,
        onTap: active ? toggle : null,
      ),
      child: Builder(builder: _buildIndicator),
    );
    return buildFeedback(item);
  }
}
