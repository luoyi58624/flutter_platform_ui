import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';

import '../widgets/demo_imports.dart';

import 'resampling/algorithm.dart';

/// 只包装当前控件的拖拽更新，不拦截 Flutter 输入或改变事件传播。
extension DragResamplingExtension on Event {
  /// 对 [Event.onDragUpdate] 的二维位移一起采样。开关在起拖时读取，结束和取消仍然同步。
  ///
  /// 每个宿主单独包装。若在 build 中反复创建事件，传入 State 持有的 [controller]。
  /// 帧回调拿到的是独立的位置快照，不能用它截断或消费已经派发的移动。
  Event resampleDrag({bool enabled = true, DragResampler? controller}) =>
      _resample(enabled, controller, horizontal: false);

  /// 只包装 [Event.onHorizontalDragUpdate]，适用于水平滑块。
  Event resampleHorizontalDrag({bool enabled = true, DragResampler? controller}) =>
      _resample(enabled, controller, horizontal: true);

  Event _resample(bool enabled, DragResampler? controller, {required bool horizontal}) {
    final update = horizontal ? onHorizontalDragUpdate : onDragUpdate;
    if (update == null) {
      controller?.dispose();
      return this;
    }
    if (!enabled && controller?._sampler == null) return this;
    final local = controller ?? DragResampler();
    local._update = update;
    void down(DragEventDetails e) {
      // 同一宿主第二指按下会直接交接驱动指针，不会重新起拖。
      if (e.pointerCount > 1) local._finish();
      onDragDown?.call(e);
    }

    void start(DragEventDetails e) {
      local._start(e, enabled);
      (horizontal ? onHorizontalDragStart : onDragStart)?.call(e);
    }

    void end(DragEventDetails e) {
      try {
        local._finish(e);
      } finally {
        (horizontal ? onHorizontalDragEnd : onDragEnd)?.call(e);
      }
    }

    void cancel(PointerEvent e) {
      local._cancel();
      (horizontal ? onHorizontalDragCancel : onDragCancel)?.call(e);
    }

    if (horizontal) {
      return copyWith(
        onDragDown: down,
        onHorizontalDragStart: start,
        onHorizontalDragUpdate: local._add,
        onHorizontalDragEnd: end,
        onHorizontalDragCancel: cancel,
      );
    }
    return copyWith(
      onDragDown: down,
      onDragStart: start,
      onDragUpdate: local._add,
      onDragEnd: end,
      onDragCancel: cancel,
    );
  }
}

/// 兼容原有横拖示例的控制器名称。
typedef HorizontalDragResampler = DragResampler;

/// 一个控件一份状态，重建时仅替换回调，不丢弃进行中的拖拽。
final class DragResampler {
  EventHandler<DragEventDetails>? _update;
  AndroidTouchPositionResampler? _sampler;
  DragEventDetails? _last;
  int? _frame;
  Offset _origin = Offset.zero;
  Offset _localAxis = const Offset(1, 0);
  Offset _localPath = Offset.zero;
  Offset _emittedLocal = Offset.zero;

  Offset _project(Offset delta) => _last!.dragAxis == null ? delta : Offset(delta.dx, 0);

  void _start(DragEventDetails e, bool enabled) {
    _cancel();
    // 轻扫可能在 Up 中一次补完三阶段，不能把这笔非零位移当成采样起点。
    if (!enabled ||
        e.pointerEvent is! PointerMoveEvent ||
        e.pointerCount != 1 ||
        GestureBinding.instance.resamplingEnabled) {
      return;
    }
    _origin = e.globalPosition;
    _localAxis = const Offset(1, 0);
    _emittedLocal = _localPath = e.localPosition;
    _last = e;
    _sampler = AndroidTouchPositionResampler(
      seedTime: e.timeStamp,
      seedPosition: e.globalPosition,
      seedLocalPosition: e.localPosition,
    );
  }

  void _add(DragEventDetails e) {
    final sampler = _sampler;
    if (sampler == null) return _update?.call(e);
    final last = _last!;
    // 发生指针交接、传播截断或内层消费时，不把缺失的位移插回去。
    if (e.pointer != last.pointer ||
        e.pointerCount != 1 ||
        e.remainingDelta != e.delta ||
        (_project(e.globalPosition - last.globalPosition) - e.delta).distanceSquared > 1e-12 ||
        GestureBinding.instance.resamplingEnabled) {
      _finish();
      return _update?.call(e);
    }
    if (e.timeStamp < last.timeStamp) return;
    // 方块本身也在移动，直接相减两帧 localPosition 会把方块的平移误算为手指位移。
    if (e.dragAxis == null) {
      _localPath += e.localDelta;
    } else {
      if (e.delta.dx != 0) _localAxis = e.localDelta / e.delta.dx;
      _localPath = e.localPosition;
    }
    _last = e;
    sampler.push(e.timeStamp, e.globalPosition, localPosition: _localPath);
    _schedule();
  }

  void _schedule() {
    _frame ??= SchedulerBinding.instance.scheduleFrameCallback(_onFrame);
  }

  void _onFrame(Duration _) {
    _frame = null;
    final sampler = _sampler;
    if (sampler == null) return;
    if (GestureBinding.instance.resamplingEnabled) return _finish();
    final time = SchedulerBinding.instance.currentSystemFrameTimeStamp + sampler.effectiveOffset;
    final point = sampler.sample(time);
    if (point != null) _emit(point.position, point.localPosition, point.delta);
    if (identical(_sampler, sampler) && sampler.hasPendingMotion) _schedule();
  }

  void _emit(Offset global, Offset local, Offset delta) {
    final source = _last!;
    final pan = source.dragAxis == null;
    final localDelta = pan ? local - _emittedLocal : _localAxis * delta.dx;
    _emittedLocal = local;
    _update?.call(
      DragEventDetails(
        originalEvent: source.originalEvent,
        globalPosition: global,
        localPosition: pan ? source.localPosition + (local - _localPath) : local,
        delta: _project(delta),
        localDelta: localDelta,
        dragOffset: _project(global - _origin),
        dragAxis: source.dragAxis,
        dragDirection: source.dragDirection,
        buttons: source.buttons,
        pointerCount: source.pointerCount,
      ),
    );
  }

  void _finish([DragEventDetails? end]) {
    final sampler = _sampler;
    if (sampler == null) return;
    final last = _last!;
    var global = last.globalPosition;
    var local = _localPath;
    if (end != null && end.pointer == last.pointer) {
      // 中间被截断的移动不计入 dragOffset。只补本节点实际收到的松手尾差。
      final delta = end.dragOffset - last.dragOffset;
      if ((_project(end.globalPosition - last.globalPosition) - delta).distanceSquared < 1e-12) {
        global = end.globalPosition;
        if (last.dragAxis != null) {
          local = end.localPosition;
        } else if (delta != Offset.zero) {
          local += end.localPosition - last.localPosition;
        }
      } else {
        global += delta;
        local += last.dragAxis == null ? delta : _localAxis * delta.dx;
      }
    }
    final tail = global - sampler.lastSampledPosition;
    try {
      if (tail != Offset.zero && !sampler.isOvershootPayback(tail)) {
        _emit(global, local, tail);
      }
    } finally {
      if (identical(sampler, _sampler)) _cancel();
    }
  }

  void _cancel() {
    if (_frame case final id?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    }
    _frame = null;
    _sampler = null;
    _last = null;
  }

  /// 宿主销毁时丢弃未输出的帧，并释放闭包。
  void dispose() {
    _cancel();
    _update = null;
  }
}
