import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

/// 鼠标拖动期间，新命中止于屏障，已按下的指针继续沿原路线投递。
///
/// 供视图内核与上层组件实现共用，不从应用入口导出。
final class DragPointerLock {
  DragPointerLock._(this._owner, this._viewId, this._route);

  final RenderObject _owner;
  final int? _viewId;
  final Object? _route;

  /// 只在有锁期间观察设备移除；换主或释放时一并注销。
  VoidCallback? stopObserving;
  static DragPointerLock? _current;
  static bool _querying = false;

  /// 当前是否处于拖拽指针锁定期。
  static bool get isActive => _current?._owner.attached ?? false;

  /// 独立事件根从视图入口截住新命中，也覆盖没有 Div 祖先的相邻区域。
  static bool blocksView(int viewId) => _current?._viewId == viewId && !_querying && isActive;

  /// 普通绑定由 Div 截住同一渲染树的新命中，不能挡住其他窗口。
  static bool blocks(RenderObject target) => isActive && !_querying && identical(_current!._owner.owner, target.owner);

  /// 一次拖动只有一份锁。拖动回调与滚动活动可重复认领，旧活动不能解开新锁。
  static DragPointerLock claim(RenderObject owner, {int? viewId, Object? route}) {
    final old = _current;
    if (old != null && identical(old._owner, owner) && identical(old._route, route)) return old;
    old?.stopObserving?.call();
    return _current = ._(owner, viewId, route);
  }

  /// 拖放读取实际几何时短暂跳过屏障，不向 MouseTracker 派发边界事件。
  static T query<T>(T Function() action) {
    final previous = _querying;
    _querying = true;
    try {
      return action();
    } finally {
      _querying = previous;
    }
  }

  /// 宿主销毁时释放。手势结束时还要核对路线，兼容只按宿主申请的锁。
  static void release(RenderObject owner, {Object? route}) {
    final current = _current;
    if (current == null || !identical(current._owner, owner)) return;
    if (route == null || current._route == null || identical(current._route, route)) current.unlock();
  }

  /// 原始指针没有 DragEnd；按下路线终止时同样释放。
  static void endRoute(Object route) {
    final current = _current;
    if (identical(current?._route, route)) current!.unlock();
  }

  /// 提前结束当前拖动；已失效的释放函数不会影响下一次拖动。
  void unlock() {
    if (!identical(_current, this)) return;
    _current = null;
    stopObserving?.call();
    // RendererBinding 会在帧尾按最新布局重新命中；静止松手时只需保证有这一帧。
    if (_owner.attached) RendererBinding.instance.ensureVisualUpdate();
  }

  @visibleForTesting
  static void debugReset() {
    _current?.stopObserving?.call();
    _current = null;
  }
}

/// Flutter 的 DragAvatar 在 update 内查询 DragTarget。临时放行几何查询，
/// 而 MouseTracker 的真实移动和帧尾检查仍由屏障处理。
final class TargetDrag extends Drag {
  TargetDrag(this._drag, this._lock);
  final Drag _drag;
  final DragPointerLock _lock;

  @override
  void update(DragUpdateDetails details) => DragPointerLock.query(() => _drag.update(details));

  @override
  void end(DragEndDetails details) {
    _lock.unlock();
    _drag.end(details);
  }

  @override
  void cancel() {
    _lock.unlock();
    _drag.cancel();
  }
}
