import 'package:flutter/foundation.dart' show precisionErrorTolerance;

import '../../../../flutter_widgets.dart' show Axis;
import '../scroll.dart' show ScrollState;

import 'delta_source.dart';

/// 嵌套滚动协议 —— 安卓 `NestedScrollingParent3` 语义的 El 化。
///
/// 起拖时先选定接收拖动的滚动视图，再由该视图逐笔分配位移：
/// - **pre 段**（外→内）：正文滚动前，协作方可先消费位移，例如收起折叠头。
/// - **post 段**（内→外）：正文到达边界后，协作方可消费余量，例如展开折叠头。
///
/// 两段均返回消费量，反号视为未消费，超出可用位移时按全量消费处理。
/// [onNestedPreFling] 则返回剩余速度。
abstract class NestedScrollParent {
  /// 创建底层嵌套滚动协商参与者。
  const NestedScrollParent();

  /// 参与协商的轴；null 表示两轴都参与。
  Axis? get nestedScrollAxis => null;

  /// 接收本次拖动的滚动视图开始滚动会话。
  void onNestedScrollStart(Axis axis, ScrollDeltaSource source) {}

  /// 会话开始时给出驱动本次拖动的滚动位置，默认转给 [onNestedScrollStart]。
  ///
  /// 协作链的位移按滚动方向计，反向列表与屏幕方向相反。沿固定屏幕方向移动的参与者
  /// （滑动关闭的面板）覆写本方法，用 [state] 的 axisDirectionOf 换算，并读取起手时的贴边状态。
  /// [state] 是当前滚动宿主，会话期间可继续读取。
  void onNestedScrollStartFrom(ScrollState state, Axis axis, ScrollDeltaSource source) =>
      onNestedScrollStart(axis, source);

  /// 正文滚动前先分配位移，返回本层消费量，0 表示不消费。
  ///
  /// touchDrag / pointerDrag / fling 以手势方向计（正值为下拉或展开），pointerScroll 以
  /// 滚动偏移计（正值为内容前进）。
  double onNestedPreScroll(double delta, ScrollDeltaSource source) => 0.0;

  /// 不修改状态，判断当前方向是否能够在 pre 阶段消费滚轮。
  ///
  /// 用于正文已到边界时的接收者选择；默认不拦截滚轮，刷新器等不受影响。
  bool canConsumeNestedPreScroll(double delta, ScrollDeltaSource source) => false;

  /// 正文到达边界后由内向外分配余量，返回本层消费量。
  /// 全链均未消费的部分才交给正文的越界效果。
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) => 0.0;

  /// 松手时返回剩余速度。**零速也回调**，慢拖松手同样可触发吸附动画。
  double onNestedPreFling(double velocity) => velocity;

  /// 手势被取消时提前结清已拉出的状态，不能将取消误判为正常松手。
  void onNestedScrollCancel() {}

  /// 拖动会话结束（dragEnd / dragCancel）。
  void onNestedScrollEnd() {}
}

/// 宿主重建时替换 [parent] 而不换节点，进行中的手势也能读到新参与者。
final class NestedScrollNode({required var NestedScrollParent parent}) {
  /// 更外层区域的节点。
  NestedScrollNode? outer;

  /// 卸载后，旧手势持有的链快照不再触达该参与者。
  bool detached = false;

  NestedScrollParent? get _active => detached ? null : parent;
  bool _accepts(Axis axis) => !detached && (parent.nestedScrollAxis ?? axis) == axis;
}

/// 按驱动轴筛选的协作快照，节点由内向外排列；只有 pre 阶段反向遍历。
final class NestedScrollChain._(final List<NestedScrollNode> _nodes) {
  /// [outermost] 是最外层刷新参与者：最先回收距离，最后接收越界余量。
  static NestedScrollChain? fromNode(NestedScrollNode? node, {required Axis axis, NestedScrollNode? outermost}) {
    if (node == null && outermost == null) return null;
    final nodes = [
      for (var n = node; n != null; n = n.outer)
        if (n._accepts(axis)) n,
      if (outermost != null && outermost._accepts(axis)) outermost,
    ];
    return nodes.isEmpty ? null : ._(nodes);
  }

  void _notify(void Function(NestedScrollParent) send) {
    for (final node in _nodes) {
      if (node._active case final parent?) send(parent);
    }
  }

  /// 通知链中仍存活的参与者开始会话。
  void start(ScrollState state, Axis axis, ScrollDeltaSource source) =>
      _notify((parent) => parent.onNestedScrollStartFrom(state, axis, source));

  /// 先通知真实取消，再由活动切换统一触发 end。
  void cancel() => _notify((parent) => parent.onNestedScrollCancel());

  /// 通知链中仍存活的参与者结束会话。
  void end() => _notify((parent) => parent.onNestedScrollEnd());

  /// 仅探测是否有协作方可以消费这笔输入，不改变折叠进度。
  bool canPreScroll(double delta, ScrollDeltaSource source) {
    if (delta == 0) return false;
    for (var i = _nodes.length - 1; i >= 0; i--) {
      if (_nodes[i]._active?.canConsumeNestedPreScroll(delta, source) == true) return true;
    }
    return false;
  }

  /// 滚动前由外到内，返回全链消费量。
  double preScroll(double delta, ScrollDeltaSource source) => _consume(delta, source, pre: true);

  /// 到边后由内到外，返回全链消费量。
  double postScroll(double unconsumed, ScrollDeltaSource source) => _consume(unconsumed, source, pre: false);

  /// 每笔输入只走一次快照，不分配反向列表。反号不消费，超量按剩余量封顶。
  double _consume(double delta, ScrollDeltaSource source, {required bool pre}) {
    var remaining = delta;
    for (var i = 0; i < _nodes.length; i++) {
      if (remaining.abs() <= precisionErrorTolerance) break;
      final parent = _nodes[pre ? _nodes.length - 1 - i : i]._active;
      if (parent == null) continue;
      final used = pre ? parent.onNestedPreScroll(remaining, source) : parent.onNestedPostScroll(remaining, source);
      if (used.sign != remaining.sign) continue;
      if (used.abs() > remaining.abs()) return delta;
      remaining -= used;
    }
    return delta - remaining;
  }

  /// 速度交接只接受零速或同向减速；零速也是收尾信号，仍逐层向外传递。
  double preFling(double velocity) {
    for (final node in _nodes) {
      final next = node._active?.onNestedPreFling(velocity);
      if (next == null) continue;
      if (next == 0 || next.sign == velocity.sign && next.abs() <= velocity.abs()) velocity = next;
    }
    return velocity;
  }
}
