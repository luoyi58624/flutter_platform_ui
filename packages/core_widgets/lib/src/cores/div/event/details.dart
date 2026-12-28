part of 'engin.dart';

/// 所有普通事件共享的传播、默认动作及当前宿主的焦点操作。
sealed class EventDetails {
  /// 触发本次回调的 Flutter 输入，焦点变化等没有对应输入时为空。
  Object? get originalEvent => null;

  // 同一份回调快照只用一个字段保存传播、焦点和位移消费权限。
  static const _stop = 1, _prevent = 2;
  int _flags = 0;
  // 只在同步回调内有效，结束后保存的详情不能再改变焦点或指针归属。
  EventEngin? _source;
  EventFocusTarget? get _focus => _source?._currentFocus;

  /// 当前阶段是否已停止传播。
  bool get propagationStopped => _flags & _stop != 0;

  /// 当前阶段是否已拒绝默认动作。
  bool get defaultPrevented => _flags & _prevent != 0;

  /// 停止当前事件向外传播。指针按下时截断整个指针序列，点击和拖拽按下时只截断对应的手势。
  ///
  /// 移动只截断本次及其派生更新。外层已经开始但收不到正常结束的手势通过取消收尾。
  void stopPropagation() => _flags |= _stop;

  /// 拒绝当前阶段的组件默认动作。
  void preventDefault() => _flags |= _prevent;

  /// 当前回调所属视图或其后代是否持有焦点。
  bool get hasFocus => _focus?.node.hasFocus ?? false;

  /// 当前回调所属视图自身是否持有主焦点。
  bool get hasPrimaryFocus => _focus?.node.hasPrimaryFocus ?? false;

  /// 请求当前回调所属视图的焦点。视图须已有焦点节点，例如已声明 onFocus 样式。
  /// 焦点操作仅在同步回调期间有效，实际焦点变化由 Flutter 异步提交。
  void requestFocus() => _focus?.requestFromEvent(this);

  /// 释放当前回调所属视图的焦点。
  void unfocus() => _focus?.unfocusFromEvent(this);

  /// 按 Flutter 遍历策略移到下一个焦点，无法移动时返回 false。
  bool nextFocus() => _focus?.node.nextFocus() ?? false;

  /// 按 Flutter 遍历策略移到上一个焦点，无法移动时返回 false。
  bool previousFocus() => _focus?.node.previousFocus() ?? false;
}

/// 带位置的事件。局部位置以当前接收节点的内容盒为原点。
sealed class PositionedEventDetails({required final Offset globalPosition, required var Offset localPosition})
    extends EventDetails {
  /// 当前局部横坐标。
  double get localX => localPosition.dx;

  /// 当前局部纵坐标。
  double get localY => localPosition.dy;

  /// 当前全局横坐标。
  double get globalX => globalPosition.dx;

  /// 当前全局纵坐标。
  double get globalY => globalPosition.dy;
}

/// 指针与手势的公共输入。键盘激活的点击没有对应的指针。
sealed class GestureDetails({
  required super.globalPosition,
  required super.localPosition,

  /// 按键位，点击抬起与完成阶段沿用按下时的值。
  final int buttons = 0,

  /// 当前触点数量。
  var int pointerCount = 0,
}) extends PositionedEventDetails {
  static const _preserve = 4;

  /// 沿当前阶段向外传递默认行为与焦点决策，不把停止传播标志带入下一次回调。
  void _inherit(GestureDetails previous) => _flags = previous._flags & (_preserve | EventDetails._prevent);

  /// 对应的原始指针输入，键盘点击和语义点击为空。
  PointerEvent? get pointerEvent;

  /// 指针编号，非指针输入为零。
  int get pointer => pointerEvent?.pointer ?? 0;

  /// 原始指针或激活键的时间。
  Duration get timeStamp => switch (originalEvent) {
    PointerEvent event => event.timeStamp,
    KeyEvent event => event.timeStamp,
    _ => Duration.zero,
  };

  /// 在当前回调内同步独占指针，成功后才能执行业务副作用。已失权、过期或被重入移除返回 false。
  ///
  /// [cancelSelfTap] 取消自身最终点击但保留释放和拖拽，[allowScaleUpgrade] 允许同链缩放后来接管。
  bool eagerGesture({bool cancelSelfTap = false, bool allowScaleUpgrade = false}) {
    final host = _source;
    if (host == null) return false;
    final input = this is PointerEventDetails ? (this as PointerEventDetails)._input : pointerEvent;
    if (input == null || input is PointerHoverEvent || input is PointerSignalEvent) return false;
    final route = _Route.byPointer(input.pointer);
    if (route == null) return false;
    // 回调尚未返回也可能已经重入另一轮同号输入。长按和点击以按下为凭，其余只认本笔。
    final valid = switch (this) {
      TapEventDetails(:final downEvent) => identical(route.down, downEvent),
      LongPressEventDetails() => identical(route.down, input),
      _ => identical(route.last, input),
    };
    if (!valid) return false;
    final group = this is ScaleEventDetails ? (this as ScaleEventDetails)._group : null;
    return route._claim(host, group, cancelSelfTap, allowScaleUpgrade);
  }

  /// 当前回调或内层是否已要求保留焦点。
  bool get focusPreserved => _flags & _preserve != 0;

  /// 指针按下时保留现有焦点。
  void preserveFocus() => _flags |= _preserve;
}

/// 可以在嵌套节点之间消费位移的指针和拖拽事件。
sealed class MotionEventDetails({
  @override required final PointerEvent originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,

  /// 本次全局位移。
  final Offset delta = Offset.zero,

  /// 本次局部位移。
  var Offset localDelta = Offset.zero,

  /// 尚未消费的全局位移。
  Offset? remainingDelta,

  /// 尚未消费的局部位移。
  Offset? remainingLocalDelta,
}) extends GestureDetails {
  @override
  PointerEvent get pointerEvent => originalEvent;

  /// 滚动条、正文滚动等在手势胜出后显式锁住鼠标，返回交给该活动收尾的释放函数。
  /// 普通 eager 只决定当前指针的归属，不影响其他命中；触摸与触控板不申请鼠标锁。
  @internal
  VoidCallback? lockMouseDrag() {
    final owner = _source?._render;
    final input = originalEvent;
    if (owner == null || input.kind != .mouse) return null;
    final view = input.viewId, device = input.device;
    DragPointerLock.claim(owner, viewId: view);
    // 普通绑定的设备移除只经过 PointerRouter，不经过按下路径。独立根已统一处理。
    final stop = EventEngin.ownsView(view)
        ? null
        : EventEngin.observe((event) {
            if (event is PointerRemovedEvent && event.device == device) EventInput.cancelDevices(view, event);
          }, viewId: view);
    return () {
      stop?.call();
      DragPointerLock.release(owner);
    };
  }

  /// 尚未消费的全局位移。
  Offset get remainingDelta => _remaining;
  Offset _remaining = remainingDelta ?? delta;
  // 同步回调中也可能换指。局部余额只使用创建这份详情时的命中矩阵，null 也属于快照。
  Matrix4? _matrix;

  /// 尚未消费的局部位移，随全局余额同步变化。
  Offset get remainingLocalDelta => _localRemaining;
  Offset _localRemaining = remainingLocalDelta ?? localDelta;
  static const _expired = 8;
  void _expire() => _flags |= _expired;

  /// 读取指定轴向的剩余位移。
  double remainingPrimaryDelta(Axis axis) => axis == .horizontal ? _remaining.dx : _remaining.dy;

  /// 只扣除有限、同向且不超过余额的位移，返回本层实际消费量。
  Offset consumeDelta(Offset requested) {
    if (_flags & _expired != 0) return Offset.zero;
    // 滚轮或拖动整笔消费时，两个空间的余额都直接归零，不再裁剪和投影。
    if (identical(requested, _remaining) && requested.isFinite && requested != Offset.zero) {
      _remaining = _localRemaining = Offset.zero;
      return requested;
    }
    final used = Offset(_take(_remaining.dx, requested.dx), _take(_remaining.dy, requested.dy));
    if (used != Offset.zero) {
      _remaining -= used;
      _localRemaining = _source?._localDelta(globalPosition, _remaining, _matrix) ?? _remaining;
    }
    return used;
  }

  static double _take(double available, double request) =>
      request.isFinite && request.sign == available.sign ? request.clamp(-available.abs(), available.abs()) : 0;

  /// 消费指定轴向的位移，返回实际消费的有符号标量。
  double consumePrimaryDelta(Axis axis, double delta) =>
      axis == .horizontal ? consumeDelta(Offset(delta, 0)).dx : consumeDelta(Offset(0, delta)).dy;

  /// 消费并返回全部余额，过期详情不会再改变。
  Offset consumeAllDelta() => consumeDelta(_remaining);
}

/// 原始指针事件。滚轮位移取自 [PointerScrollEvent.scrollDelta]。
class PointerEventDetails({
  required super.originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
  super.delta,
  super.localDelta,
  super.remainingDelta,
  super.remainingLocalDelta,
}) extends MotionEventDetails {
  PointerEvent get _input => super.originalEvent;

  @override
  int get pointer => _input.pointer;

  @override
  Duration get timeStamp => _input.timeStamp;

  // 只读全局坐标、位移时不展开局部坐标。只保留命中矩阵和当时的内容原点，不引用宿主。
  Offset? _origin;
  void _resolveLocal() {
    final origin = _origin;
    if (origin == null) return;
    _origin = null;
    final point = MatrixUtils.transformPoint(_matrix!, globalPosition);
    super.localPosition = origin == Offset.zero ? point : point - origin;
    super.localDelta = EventEngin._transformDelta(_matrix!, globalPosition, delta);
    if (_remaining == delta) _localRemaining = super.localDelta;
  }

  @override
  Offset get localPosition {
    _resolveLocal();
    return super.localPosition;
  }

  @override
  set localPosition(Offset value) {
    _resolveLocal();
    super.localPosition = value;
  }

  @override
  Offset get localDelta {
    _resolveLocal();
    return super.localDelta;
  }

  @override
  set localDelta(Offset value) {
    _resolveLocal();
    super.localDelta = value;
  }

  @override
  Offset get remainingLocalDelta {
    _resolveLocal();
    return _localRemaining;
  }

  // 仅访问原始输入时才生成带命中矩阵的视图，直接读位移无需额外包装。
  late final PointerEvent _transformed = _input.transform == null ? _input.transformed(_matrix) : _input;
  @override
  PointerEvent get originalEvent => _matrix == null ? super.originalEvent : _transformed;
}

/// 触控板的平移、缩放与旋转更新。
class PanZoomEventDetails({
  required PointerPanZoomUpdateEvent super.originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
  super.delta,
  super.localDelta,
}) extends PointerEventDetails {
  @override
  PointerPanZoomUpdateEvent get pointerEvent => originalEvent as PointerPanZoomUpdateEvent;

  double get scale => (_input as PointerPanZoomUpdateEvent).scale;
  double get rotation => (_input as PointerPanZoomUpdateEvent).rotation;
}

/// 点击、连击及各鼠标按键的按下与抬起。键盘激活也会产生点击。
class TapEventDetails({
  @override final Object? originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,

  /// 对应的按下输入。延迟单击保留来源，但不再有权独占指针。
  final PointerEvent? downEvent,

  /// 普通按下与抬起为 0，确认点击和连击回调提供对应次数。
  final int tapCount = 0,
}) extends GestureDetails {
  @override
  PointerEvent? get pointerEvent => switch (originalEvent) {
    PointerEvent event => event,
    _ => null,
  };

  /// 触发点击的激活键，指针点击时为空。
  KeyEvent? get keyEvent => switch (originalEvent) {
    KeyEvent event => event,
    _ => null,
  };
}

/// 长按识别时保留最初的按下位置和指针。
class LongPressEventDetails({
  @override required final PointerEvent originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
}) extends GestureDetails {
  @override
  PointerEvent get pointerEvent => originalEvent;
}

/// 自由拖拽及轴向拖拽。按下阶段尚未确定轴向，结束阶段提供释放速度。
class DragEventDetails({
  required super.originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
  super.delta,
  super.localDelta,
  super.remainingDelta,
  super.remainingLocalDelta,

  /// 起拖后的累计位移。
  final Offset dragOffset = Offset.zero,

  /// 获胜的轴向，Pan 为 null。
  final Axis? dragAxis,

  /// 拖拽起手方向。
  final AxisDirection? dragDirection,

  /// 释放速度。
  final Velocity velocity = Velocity.zero,

  /// 轴向拖拽的主轴释放速度。
  final double? primaryVelocity,
}) extends MotionEventDetails {
  double? _dragStartDistance;

  /// 读取组件为本次拖拽指定的设备容差。
  @internal
  double? get dragStartDistance => _dragStartDistance;

  /// 当前真实路径是否还有其他手势需要保留起手容差。
  @internal
  bool get hasGesturePeers {
    final owner = _source;
    if (owner == null) return false;
    final route = _Route.byPointer(pointer);
    if (route == null) return false;
    final input = route.down;
    return route.hosts.any(
      (host) =>
          host != owner &&
          host._live &&
          route._allowsRaw(host) &&
          (input is PointerDownEvent && host._wantsTap(input) || host._shape.transform && host._canTransform(input)),
    );
  }

  /// 本次指针是否仍有兼容当前拖拽轴向、可以接手位移的外层拖拽消费者。
  bool get hasAncestorDragConsumer {
    final owner = _source;
    return owner != null && (_Route.byPointer(pointer)?._hasAncestor(owner, dragAxis) ?? false);
  }

  /// 组件在拖拽按下阶段按输入设备确定本次起拖容差，不覆盖显式事件配置。
  void setDragStartDistance(double distance) {
    assert(distance.isFinite && distance >= 0);
    _dragStartDistance = distance;
  }
}

/// 缩放、旋转手势的位置和位移均以触点焦点为准。
class ScaleEventDetails({
  @override required final PointerEvent originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
  final Offset delta = Offset.zero,
  final Offset localDelta = Offset.zero,
  final Velocity velocity = Velocity.zero,

  /// 本段缩放比例。
  final double scale = 1,

  /// 本段旋转角度，单位为弧度。
  final double rotation = 0,

  /// 缩放比例的对数速度。
  final double logScaleVelocity = 0,
}) extends GestureDetails {
  _ScaleState? _group;

  @override
  PointerEvent get pointerEvent => originalEvent;
}

/// 键盘按下、重复与抬起。
class KeyEventDetails(@override final KeyEvent originalEvent) extends EventDetails {
  LogicalKeyboardKey get logicalKey => originalEvent.logicalKey;
  PhysicalKeyboardKey get physicalKey => originalEvent.physicalKey;
  String? get character => originalEvent.character;
  Duration get timeStamp => originalEvent.timeStamp;

  bool _deferred = false;

  /// 让平台输入法继续处理，跳过渲染链和 Flutter 焦点链的其余处理器。
  @internal
  void deferToPlatform() {
    _deferred = true;
    stopPropagation();
  }

  /// 单纯停止渲染链冒泡不阻止 Flutter 默认导航；拒绝默认动作才真正消费按键。
  @internal
  KeyEventResult get keyResult => defaultPrevented
      ? .handled
      : _deferred
      ? .skipRemainingHandlers
      : .ignored;
}

/// 焦点变化及触发该变化的来源。
class FocusEventDetails({
  required super.globalPosition,
  required super.localPosition,
  required final FocusReason focusReason,
}) extends PositionedEventDetails;

/// 仅支持焦点的事件宿主实现，按需读取当前挂接的焦点对象。
@internal
abstract interface class EventFocusHost {
  EventFocusTarget? get eventFocus;
}

@internal
abstract interface class EventFocusTarget {
  FocusNode get node;
  void requestFromEvent(EventDetails event);
  void unfocusFromEvent(EventDetails event);
}
