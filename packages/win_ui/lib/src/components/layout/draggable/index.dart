import 'package:core_widgets/cores.dart' show EventEngin;
import 'package:flutter/gestures.dart';
import 'package:core_widgets/flutter_widgets.dart';

/// Windows 鼠标拖放源，与 [DragTarget] 配对使用。默认不抢触摸滚动、右键菜单或中键命令。
///
/// 只有主键按下后实际移动至少 4 个逻辑像素才开始拖放。即使下面的命令按钮不参与
/// Flutter 手势竞争，单击也不会创建反馈浮层或触发 onDragStarted。
class WinDraggable<T extends Object> extends Draggable<T> {
  const WinDraggable({
    super.key,
    required T data,
    required super.child,
    required super.feedback,
    super.childWhenDragging,
    super.axis,
    this.supportedDevices = const {.mouse, .stylus},
    super.dragAnchorStrategy,
    super.feedbackOffset,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    super.onDraggableCanceled,
    super.onDragCompleted,
    super.hitTestBehavior,
  }) : super(data: data, maxSimultaneousDrags: 1);

  /// 可启动拖放的设备。文档页签等原生支持触摸拖放的区域可传 null 允许所有设备。
  final Set<PointerDeviceKind>? supportedDevices;

  @override
  MultiDragGestureRecognizer createRecognizer(GestureMultiDragStartCallback onStart) => _DragRecognizer(this, onStart);
}

class _DragRecognizer extends MultiDragGestureRecognizer {
  _DragRecognizer(WinDraggable<Object> owner, GestureMultiDragStartCallback start)
    : super(debugOwner: owner, supportedDevices: owner.supportedDevices) {
    onStart = (position) {
      final down = _starting!;
      final drag = start(position);
      return drag == null ? null : EventEngin.bindMouseDrag(down, drag);
    };
  }

  // Flutter 的 onStart 只有坐标，按当前获胜候选取设备，不猜测最后按下的指针。
  PointerDownEvent? _starting;
  void _start(PointerDownEvent down, GestureMultiDragStartCallback start) {
    _starting = down;
    try {
      start(down.position);
    } finally {
      _starting = null;
    }
  }

  @override
  String get debugDescription => 'Windows 拖放';

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) => _Candidate(this, event);
}

/// “已获得指针”与“已越过拖动阈值”是独立条件，先后顺序随外层可滚动容器是否溢出而变化。
class _Candidate extends MultiDragPointerState {
  _Candidate(this._recognizer, this._down) : super(_down.position, _down.kind, _recognizer.gestureSettings);

  final _DragRecognizer _recognizer;
  final PointerDownEvent _down;

  GestureMultiDragStartCallback? _ready;
  bool _moved = false;

  @override
  void checkForResolutionAfterMove() {
    if (_moved || pendingDelta!.distanceSquared < 16) return;
    _moved = true;
    if (_ready case final start?) {
      _ready = null;
      _recognizer._start(_down, start);
    } else {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) {
    if (_moved) {
      _recognizer._start(_down, starter);
    } else {
      _ready = starter;
    }
  }
}
