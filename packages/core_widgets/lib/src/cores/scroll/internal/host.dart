part of '../scroll.dart';

/// 只供包内渲染、分页和输入管线绑定轴。公共入口不导出此扩展。
@internal
extension ScrollInternals on ScrollState {
  /// 未测量的树行等布局目标可先按新坐标校正，不能用旧边界截断。
  /// 显式命令在该轴完成布局后提交真实终点；被替换或窗口失效时取消。
  void correctLayoutBy(double delta, {required Axis axis, bool command = false}) {
    if (!mounted || !delta.isFinite || delta == 0) return;
    final p = _positionOf(axis);
    if (p == null || !p.alive || !(p.pixels + delta).isFinite) return;
    final before = p.pixels;
    final generation = p.generation;
    p.correctBy(delta);
    if (!command) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active && p == _positionOf(axis) && p.hasDimensions && generation == p.generation) {
        p.commitRowJump(before);
      }
    });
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
