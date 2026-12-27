import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Windows 鼠标拖放源，与 [DragTarget] 配对使用。不抢触摸滚动、右键菜单或中键命令。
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
    super.dragAnchorStrategy,
    super.feedbackOffset,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    super.onDraggableCanceled,
    super.onDragCompleted,
    super.hitTestBehavior,
  }) : super(data: data, maxSimultaneousDrags: 1);

  @override
  MultiDragGestureRecognizer createRecognizer(GestureMultiDragStartCallback onStart) =>
      _DragRecognizer(this)..onStart = onStart;
}

class _DragRecognizer extends MultiDragGestureRecognizer {
  _DragRecognizer(Object owner)
    : super(debugOwner: owner, supportedDevices: const {PointerDeviceKind.mouse, PointerDeviceKind.stylus});

  @override
  String get debugDescription => 'Windows 拖放';

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _Candidate(event.position, event.kind, gestureSettings);
}

/// “已获得指针”与“已越过拖动阈值”是独立条件，先后顺序随外层可滚动容器是否溢出而变化。
class _Candidate extends MultiDragPointerState {
  _Candidate(super.initialPosition, super.kind, super.gestureSettings);

  GestureMultiDragStartCallback? _ready;
  bool _moved = false;

  @override
  void checkForResolutionAfterMove() {
    if (_moved || pendingDelta!.distanceSquared < 16) return;
    _moved = true;
    if (_ready case final start?) {
      _ready = null;
      start(initialPosition);
    } else {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) {
    if (_moved) {
      starter(initialPosition);
    } else {
      _ready = starter;
    }
  }
}
