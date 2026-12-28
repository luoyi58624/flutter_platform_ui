import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// 框架独占鼠标拖动期间，新命中止于屏障，已按下的指针继续沿原路线投递。
///
/// 供视图内核与上层组件实现共用，不从应用入口导出。
abstract final class DragPointerLock {
  static RenderObject? _owner;
  static int? _viewId;

  /// 当前是否处于拖拽指针锁定期。
  static bool get isActive => _owner?.attached ?? false;

  /// 独立事件根从视图入口截住新命中，也覆盖没有 Div 祖先的相邻区域。
  static bool blocksView(int viewId) => _viewId == viewId && isActive;

  /// 普通绑定由 Div 截住同一渲染树的新命中，不能挡住其他窗口。
  static bool blocks(RenderObject target) => isActive && identical(_owner!.owner, target.owner);

  /// [owner] 声明拖拽激活；后声明者接管且永不改变光标。
  static void claim(RenderObject owner, {int? viewId}) {
    _owner = owner;
    _viewId = viewId;
  }

  /// 拖拽结束/取消/宿主销毁时释放；仅当前 owner 的释放生效。
  static void release(RenderObject owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _viewId = null;
    // RendererBinding 会在帧尾按最新布局重新命中；静止松手时只需保证有这一帧。
    if (owner.attached) RendererBinding.instance.ensureVisualUpdate();
  }

  @visibleForTesting
  static void debugReset() {
    _owner = null;
    _viewId = null;
  }
}

/// 锁激活期放在命中结果最前的屏障：吞事件但不下发任何光标换形命令。
final HitTestTarget dragPointerLockBarrier = const _DragPointerLockBarrier();

final class _DragPointerLockBarrier extends MouseTrackerAnnotation implements HitTestTarget {
  const _DragPointerLockBarrier() : super(cursor: MouseCursor.uncontrolled);

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {}
}
