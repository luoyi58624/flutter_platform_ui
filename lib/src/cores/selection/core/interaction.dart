part of 'core.dart';

/// 公共 Session 内部的句柄协作接口，内容后端不再实现路由与滚动流程。
abstract interface class SelectionMagnifierHost {
  ({bool changed, SelectionHandleSide side}) setSelectionHandleEndpoint(
    SelectionHandleSide side,
    Offset globalPosition,
  );
  void onDragInfoChanged();
  void syncDragScrollViewportsForHandleDrag();
  void updateAutoScrollForHandleDrag(Offset globalPosition);
  void stopAutoScrollAndClearViewports();
  void flushDeferredSelectionInfo();
  void startGlobalPointerRoute();
  void stopGlobalPointerRoute();
  ({Offset globalBottom, double lineHeight})? handleAnchorFor(SelectionHandleSide side);
  bool get handleHapticsEnabled;

  /// 触觉反馈以内容端点实际变化为准，快照包含成员身份。
  Object? captureHandleEndpointPosition(SelectionHandleSide side);
}

/// 两种内容共用的句柄抓取、合帧与触觉反馈。
class SelectionMagnifierHandleController {
  SelectionMagnifierHandleController(this._host, {this.onEnded, int Function()? nowMicros})
    : _clock = nowMicros ?? _systemMicros;

  final SelectionMagnifierHost _host;
  final int Function() _clock;
  final VoidCallback? onEnded;
  int? activeHandlePointer;
  SelectionDragInfo? dragInfo;
  bool get isHandleDragInProgress => dragInfo?.kind == SelectionDragKind.handle && dragInfo?.side != null;
  int? _lastUpdateSyncMicros;
  Offset? _pendingUpdatePosition;
  bool _flushScheduled = false;
  int _generation = 0;
  selection_handle.SelectionHandleDrag? _handleDrag;
  int? _lastHapticMicros;
  static const _coalesceWindowMicros = 4000;
  static const _hapticCoalesceMicros = 8000;

  void setDragInfo(SelectionDragInfo? info) {
    if (dragInfo == info) return;
    dragInfo = info;
    _host.onDragInfoChanged();
  }

  void begin(SelectionHandleSide side, Offset globalPosition, {int? pointer}) {
    detach();
    activeHandlePointer = pointer;
    if (pointer != null) GestureBinding.instance.pointerRouter.addRoute(pointer, _handleRoutedPointerEvent);
    final anchor = _host.handleAnchorFor(side);
    _handleDrag = anchor == null
        ? null
        : selection_handle.SelectionHandleDrag(
            pointer: globalPosition,
            anchor: anchor.globalBottom - Offset(0, anchor.lineHeight / 2),
          );
    setDragInfo(SelectionDragInfo(kind: SelectionDragKind.handle, side: side, globalPosition: globalPosition));
    _host.startGlobalPointerRoute();
    _host.syncDragScrollViewportsForHandleDrag();
    _host.updateAutoScrollForHandleDrag(globalPosition);
  }

  void update(Offset globalPosition) {
    final current = dragInfo;
    if (current == null || current.kind != SelectionDragKind.handle || current.side == null) return;
    final now = _nowMicros();
    final last = _lastUpdateSyncMicros;
    if (last != null && now - last <= _coalesceWindowMicros) {
      _pendingUpdatePosition = globalPosition;
      if (!_flushScheduled) {
        _flushScheduled = true;
        final generation = _generation;
        SchedulerBinding.instance.scheduleFrameCallback((_) {
          if (generation == _generation) _flushPendingUpdate();
        });
      }
      return;
    }
    _lastUpdateSyncMicros = now;
    _pendingUpdatePosition = null;
    _applyUpdate(current, globalPosition);
  }

  void _flushPendingUpdate() {
    _flushScheduled = false;
    final pending = _pendingUpdatePosition;
    if (pending == null) return;
    _pendingUpdatePosition = null;
    final current = dragInfo;
    if (current == null || current.kind != SelectionDragKind.handle || current.side == null) return;
    _lastUpdateSyncMicros = _nowMicros();
    _applyUpdate(current, pending);
  }

  void _applyUpdate(SelectionDragInfo current, Offset globalPosition, {bool viaScroll = false}) {
    final oldSide = current.side!;
    final before = viaScroll ? null : _host.captureHandleEndpointPosition(oldSide);
    final query = _handleDrag?.positionFor(globalPosition) ?? globalPosition;
    final generation = _generation;
    final (:changed, :side) = _host.setSelectionHandleEndpoint(oldSide, query);
    if (generation != _generation || dragInfo == null) return;
    final reversed = side != oldSide;
    if (!viaScroll && (changed || reversed)) {
      final after = _host.captureHandleEndpointPosition(side);
      if (after != null && (reversed || after != before)) _maybeFireHaptic();
    }
    if (!viaScroll || reversed) {
      setDragInfo(SelectionDragInfo(kind: current.kind, side: side, globalPosition: globalPosition));
    }
    if (!viaScroll) _host.updateAutoScrollForHandleDrag(globalPosition);
  }

  void _maybeFireHaptic() {
    if (!_host.handleHapticsEnabled) return;
    final now = _nowMicros();
    if (_lastHapticMicros case final last? when now - last <= _hapticCoalesceMicros) return;
    _lastHapticMicros = now;
    unawaited(HapticFeedback.selectionClick());
  }

  int _nowMicros() => _clock();
  static int _systemMicros() => DateTime.now().microsecondsSinceEpoch;

  /// 结束拖动时提交最后一次移动，光标与选区端点都沿用这次命中。
  void end() {
    if (dragInfo?.kind != SelectionDragKind.handle) return;
    _flushPendingUpdate();
    _clearActivePointerRoute();
    _host.flushDeferredSelectionInfo();
    setDragInfo(null);
    _host.stopGlobalPointerRoute();
    _host.stopAutoScrollAndClearViewports();
    _resetSampling();
    onEnded?.call();
  }

  bool onRoutedPointerRemoved(int pointer) {
    if (activeHandlePointer != pointer) return false;
    end();
    return true;
  }

  void syncEndpointToLastDragPosition(Offset? lastDragGlobalPosition) {
    _flushPendingUpdate();
    final current = dragInfo;
    if (lastDragGlobalPosition == null || current?.side == null) return;
    _applyUpdate(current!, lastDragGlobalPosition, viaScroll: true);
  }

  void _handleRoutedPointerEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      update(event.position);
    } else if (event is PointerUpEvent || event is PointerCancelEvent || event is PointerRemovedEvent) {
      // 抬手可能带来坐标漂移，手势结束以已收到的移动事件为准。
      end();
    }
  }

  void _clearActivePointerRoute() {
    final pointer = activeHandlePointer;
    activeHandlePointer = null;
    if (pointer != null) GestureBinding.instance.pointerRouter.removeRoute(pointer, _handleRoutedPointerEvent);
  }

  void _resetSampling() {
    _generation++;
    _pendingUpdatePosition = null;
    _lastUpdateSyncMicros = null;
    _flushScheduled = false;
    _handleDrag = null;
    _lastHapticMicros = null;
  }

  /// 真正结束绑定时摘除路由；临时离树由 Session.suspend 保留有效路由。
  void detach() {
    _clearActivePointerRoute();
    _resetSampling();
    dragInfo = null;
  }
}
