part of 'event.dart';

/// 所有普通事件共享的传播、默认动作及当前宿主的焦点操作。
sealed class ElEventDetails {
  /// 触发本次回调的 Flutter 输入，焦点变化等没有对应输入时为空。
  Object? get originalEvent => null;

  bool _stopped = false, _prevented = false;
  EventFocusTarget? _focus;

  /// 当前阶段是否已停止传播。
  bool get propagationStopped => _stopped;

  /// 当前阶段是否已拒绝默认动作。
  bool get defaultPrevented => _prevented;

  /// 停止当前事件向外传播。指针按下时截断整个指针序列，点击和拖拽按下时只截断对应的手势。
  ///
  /// 移动只截断本次及其派生更新。外层已经开始但收不到正常结束的手势通过取消收尾。
  void stopPropagation() => _stopped = true;

  /// 拒绝当前阶段的组件默认动作。
  void preventDefault() => _prevented = true;

  /// 当前回调所属视图或其后代是否持有焦点。
  bool get hasFocus => _focus?.node.hasFocus ?? false;

  /// 当前回调所属视图自身是否持有主焦点。
  bool get hasPrimaryFocus => _focus?.node.hasPrimaryFocus ?? false;

  /// 请求当前回调所属视图的焦点。视图须已有焦点节点，例如已声明 onFocus 样式。
  /// 焦点操作仅在同步回调期间有效，实际焦点变化由 Flutter 异步提交。
  void requestFocus() => _focus?.requestFromEvent(this);

  /// 释放当前回调所属视图的焦点。
  void unfocus() => _focus?.node.unfocus();

  /// 按 Flutter 遍历策略移到下一个焦点，无法移动时返回 false。
  bool nextFocus() => _focus?.node.nextFocus() ?? false;

  /// 按 Flutter 遍历策略移到上一个焦点，无法移动时返回 false。
  bool previousFocus() => _focus?.node.previousFocus() ?? false;
}

/// 带位置的事件。局部位置以当前接收节点的内容盒为原点。
sealed class ElPositionedEventDetails({required final Offset globalPosition, required var Offset localPosition})
    extends ElEventDetails {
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
sealed class ElGestureDetails({
  required super.globalPosition,
  required super.localPosition,

  /// 按键位，点击抬起与完成阶段沿用按下时的值。
  final int buttons = 0,

  /// 当前触点数量。
  var int pointerCount = 0,
}) extends ElPositionedEventDetails {
  bool _focusPreserved = false;
  Object? _eagerOwner;
  PointerEvent? _eagerDown;
  static void Function(ElGestureDetails, bool, bool)? _eagerResolver;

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

  /// 认领本次指针，已胜出时同步取消其他成员；按下阶段的未决请求等待竞技场裁决。
  ///
  /// [cancelSelfTap] 取消自身最终点击但保留释放和拖拽，[allowScaleUpgrade] 允许同链缩放后来接管。
  void eagerGesture({bool cancelSelfTap = false, bool allowScaleUpgrade = false}) =>
      _eagerResolver?.call(this, cancelSelfTap, allowScaleUpgrade);

  /// 指针按下时保留现有焦点。
  void preserveFocus() => _focusPreserved = true;
}

/// 可以在嵌套节点之间消费位移的指针和拖拽事件。
sealed class ElMotionEventDetails({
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
}) extends ElGestureDetails {
  @override
  PointerEvent get pointerEvent => originalEvent;

  Offset Function(Offset)? _toLocalDelta;

  /// 尚未消费的全局位移。
  Offset remainingDelta = remainingDelta ?? delta;

  /// 尚未消费的局部位移。
  Offset remainingLocalDelta = remainingLocalDelta ?? localDelta;

  /// 读取指定轴向的剩余位移。
  double remainingPrimaryDelta(Axis axis) => axis == .horizontal ? remainingDelta.dx : remainingDelta.dy;

  /// 消费同方向的位移，最多消耗当前余量，外层收到剩余部分。
  void consumeDelta(Offset requested) {
    final consumed = Offset(_consumed(remainingDelta.dx, requested.dx), _consumed(remainingDelta.dy, requested.dy));
    if (consumed == Offset.zero) return;
    remainingDelta -= consumed;
    remainingLocalDelta = _toLocalDelta?.call(remainingDelta) ?? remainingDelta;
  }

  static double _consumed(double remaining, double requested) =>
      requested.sign == remaining.sign ? requested.clamp(-remaining.abs(), remaining.abs()) : 0;

  /// 消费指定轴向的位移。
  void consumePrimaryDelta(Axis axis, double delta) =>
      consumeDelta(axis == .horizontal ? Offset(delta, 0) : Offset(0, delta));

  /// 消费全部剩余位移。
  void consumeAllDelta() => remainingDelta = remainingLocalDelta = Offset.zero;
}

/// 原始指针事件。滚轮位移取自 [PointerScrollEvent.scrollDelta]。
class ElPointerEventDetails({
  required super.originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
  super.delta,
  super.localDelta,
  super.remainingDelta,
  super.remainingLocalDelta,
}) extends ElMotionEventDetails;

/// 触控板的平移、缩放与旋转更新。
class ElPanZoomEventDetails({
  required PointerPanZoomUpdateEvent super.originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
  super.delta,
  super.localDelta,
}) extends ElPointerEventDetails {
  @override
  PointerPanZoomUpdateEvent get pointerEvent => originalEvent as PointerPanZoomUpdateEvent;

  double get scale => pointerEvent.scale;
  double get rotation => pointerEvent.rotation;
}

/// 点击、连击及各鼠标按键的按下与抬起。键盘激活也会产生点击。
class ElTapEventDetails({
  @override final Object? originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,

  /// 普通按下与抬起为 0，确认点击和连击回调提供对应次数。
  final int tapCount = 0,
}) extends ElGestureDetails {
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
class ElLongPressEventDetails({
  @override required final PointerEvent originalEvent,
  required super.globalPosition,
  required super.localPosition,
  super.buttons,
  super.pointerCount,
}) extends ElGestureDetails {
  @override
  PointerEvent get pointerEvent => originalEvent;
}

/// 自由拖拽及轴向拖拽。按下阶段尚未确定轴向，结束阶段提供释放速度。
class ElDragEventDetails({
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
}) extends ElMotionEventDetails {
  double? _dragStartDistance;
  static bool Function(ElDragEventDetails)? _ancestorDragResolver;

  /// 本次指针是否仍有兼容当前拖拽轴向、可以接手位移的外层拖拽消费者。
  bool get hasAncestorDragConsumer => _ancestorDragResolver?.call(this) ?? false;
}

/// 缩放、旋转手势的位置和位移均以触点焦点为准。
class ElScaleEventDetails({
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
}) extends ElGestureDetails {
  @override
  PointerEvent get pointerEvent => originalEvent;
}

/// 键盘按下、重复与抬起。
class ElKeyEventDetails(@override final KeyEvent originalEvent) extends ElEventDetails {
  LogicalKeyboardKey get logicalKey => originalEvent.logicalKey;
  PhysicalKeyboardKey get physicalKey => originalEvent.physicalKey;
  String? get character => originalEvent.character;
  Duration get timeStamp => originalEvent.timeStamp;

  bool _keyboardTapMatched = false;

  /// 当前节点是否记录了匹配的按下事件。Escape 按下时表示有待取消的空格按压。
  /// 按键冒泡到祖先时不携带这份记录。
  bool get keyboardTapMatched => _keyboardTapMatched;
}

/// 焦点变化及触发该变化的来源。
class ElFocusEventDetails({
  required super.globalPosition,
  required super.localPosition,
  required final ElFocusReason focusReason,
}) extends ElPositionedEventDetails;

/// 仅支持焦点的事件宿主实现，按需读取当前挂接的焦点对象。
@internal
abstract interface class EventFocusHost {
  EventFocusTarget? get eventFocus;
}

@internal
abstract interface class EventFocusTarget {
  FocusNode get node;
  void requestFromEvent(ElEventDetails event);
}

/// 派发期间绑定宿主，回调结束后解除绑定。
extension EventDetailsAccess on ElEventDetails {
  void bindFocus(EventFocusTarget? target) => _focus = target;
}

extension GestureDetailsAccess on ElGestureDetails {
  /// 共用静态认领入口，事件详情只保存宿主与按下身份，不逐次创建回调闭包。
  static void installEagerResolver(void Function(ElGestureDetails, bool, bool) resolver) =>
      ElGestureDetails._eagerResolver ??= resolver;

  Object? get eagerOwner => _eagerOwner;
  PointerEvent? get eagerDown => _eagerDown;

  void bindEagerSource(Object owner, PointerEvent down) {
    _eagerOwner = owner;
    _eagerDown = down;
  }

  bool get focusPreserved => _focusPreserved;
}

extension KeyDetailsAccess on ElKeyEventDetails {
  void setKeyboardTapMatched(bool value) => _keyboardTapMatched = value;
}

extension MotionDetailsAccess on ElMotionEventDetails {
  void resolveLocalDelta(Offset Function(Offset) resolver) => _toLocalDelta = resolver;
}

extension DragDetailsAccess on ElDragEventDetails {
  /// 共用当前路线的祖先拖拽查询，不为事件详情额外绑定闭包。
  static void installAncestorDragResolver(bool Function(ElDragEventDetails) resolver) =>
      ElDragEventDetails._ancestorDragResolver ??= resolver;

  /// 读取组件为本次拖拽指定的设备容差，不覆盖显式事件配置。
  double? get dragStartDistance => _dragStartDistance;

  /// 组件在拖拽按下阶段按输入设备确定本次起拖容差。
  void setDragStartDistance(double distance) {
    assert(distance.isFinite && distance >= 0);
    _dragStartDistance = distance;
  }
}
