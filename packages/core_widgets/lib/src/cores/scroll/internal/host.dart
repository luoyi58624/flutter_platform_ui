part of '../scroll.dart';

/// 只供包内渲染、分页和输入管线绑定轴。公共入口不导出此扩展。
@internal
extension ScrollInternals on ScrollState {
  /// 布局过程中得到的显式目标先按新坐标投影，视口按本轮实测结果夹断。
  /// 只有最终位移才是命令事件；校正本身不通知，后发命令使旧提交失效。
  Future<void> _layoutJump(ScrollHostPosition p, double target) {
    final before = p.pixels;
    final delta = target - before;
    if (!p.alive || !delta.isFinite || delta == 0) return .value();
    final generation = p.generation;
    final axis = p.axis;
    p.correctBy(delta);
    final done = Completer<void>();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active && p == _positionOf(axis) && p.hasDimensions && generation == p.generation) {
        p.commitRowJump(before);
      }
      done.complete();
    });
    return done.future;
  }

  /// 由输入路径在所有边缘协作之后报告未消费的拖动。
  void reportOverscroll(ScrollHostPosition p, double excess) {
    if (p == _main) {
      _mainEvents.overscroll(excess);
    } else if (p == _cross) {
      _crossEvents?.overscroll(excess);
    }
  }

  ScrollHostPosition get position => _main;
  ScrollHostPosition? get secondaryPosition => _cross;
  ScrollHostPosition? positionOf(Axis axis) => _positionOf(axis);
}
