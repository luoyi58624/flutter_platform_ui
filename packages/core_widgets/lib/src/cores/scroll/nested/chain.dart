// ignore_for_file: prefer_initializing_formals — 命名参数映射私有字段。

import 'package:flutter/foundation.dart' show precisionErrorTolerance;

import '../../../../flutter_widgets.dart' show Axis;
import '../position.dart' show ScrollHostPosition;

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

  /// 兴趣轴；null 表示两轴都参与，节点声明可覆盖此值。
  Axis? get nestedScrollAxis => null;

  /// 接收本次拖动的滚动视图开始触摸滚动会话。
  void onNestedScrollStart(Axis axis, ScrollDeltaSource source) {}

  /// 会话开始时给出驱动本次拖动的滚动位置，默认转给 [onNestedScrollStart]。
  ///
  /// 协作链的位移按滚动方向计，反向列表与屏幕方向相反。沿固定屏幕方向移动的参与者
  /// （滑动关闭的面板）覆写本方法，用 [driver] 的 axisDirection 换算，并读取起手时的贴边状态。
  /// [driver] 是活的滚动位置，会话期间可继续读取。
  void onNestedScrollStartFrom(ScrollHostPosition driver, ScrollDeltaSource source) =>
      onNestedScrollStart(driver.axis, source);

  /// pre 段:内层消费**之前**先抽税。返回消费量(0 = 不吃)。
  ///
  /// delta 空间:
  /// touchDrag / fling 在用户空间(正 = 下拉/展开方向),pointerScroll 在
  /// pixels 空间(正 = 内容前进)。
  double onNestedPreScroll(double delta, ScrollDeltaSource source) => 0.0;

  /// 不修改状态，判断当前方向是否能够在 pre 阶段消费滚轮。
  ///
  /// 用于正文已到边界时的接收者选择；默认不拦截滚轮，刷新器等不受影响。
  bool canConsumeNestedPreScroll(double delta, ScrollDeltaSource source) => false;

  /// post 段:内层滚到边界后,没消费掉的剩余量上交。返回消费量;
  /// 本级没吃完的部分继续交给更外层,全链吃不完才回落为内层 overscroll。
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) => 0.0;

  /// fling 起飞速度交接(dragEnd)。返回剩余速度;**零速也回调**——
  /// 慢拖松手同样是手势收尾信号(snap 动画启动等依赖它)。
  double onNestedPreFling(double velocity) => velocity;

  /// 手势被取消时提前结清已拉出的状态，不能将取消误判为正常松手。
  void onNestedScrollCancel() {}

  /// 触摸滚动会话结束(dragEnd / dragCancel)。
  void onNestedScrollEnd() {}
}

/// 真实滚动宿主持有的链节点，由私有 region scope 下发。
final class NestedScrollNode {
  /// 创建参与者及其真实祖先链关系。
  NestedScrollNode({required this.parent, this.axis, this.outer});

  /// 当前节点调用的协商参与者。
  NestedScrollParent parent;

  /// 参与协商的轴;null = 两轴。
  Axis? axis;

  /// 更外层区域的节点。
  NestedScrollNode? outer;

  /// 宿主已卸载:链快照跨 build 持有时跳过,防调用已死实例。
  bool detached = false;
}

/// 解析后的协商链(某个滚动视图视角,按驱动轴过滤)。
///
/// 迭代顺序对齐安卓有效语义(每层父级先上报再消费的展开形):
/// - [preScroll]:**外→内**——最外层折叠头先吃;
/// - [postScroll] / [preFling]:**内→外**——剩余量逐层上交。
final class NestedScrollChain {
  NestedScrollChain._(this._nodes);

  /// 最近优先(内→外)。
  final List<NestedScrollNode> _nodes;

  /// 从最近的 outer 节点向外组链;无参与者返回 null(热路径零开销短路)。
  ///
  /// [outermost] 追加在链的最外侧:pre 段最先、post 段最后轮到,供刷新这类
  /// 「别人都走不动了才接手、回收时最先让出」的越界消费者使用。
  static NestedScrollChain? fromNode(
    NestedScrollNode? node, {
    required Axis axis,
    Iterable<NestedScrollNode> outermost = const [],
  }) {
    final nodes = <NestedScrollNode>[];
    void add(NestedScrollNode n) {
      final interestedAxis = n.axis ?? n.parent.nestedScrollAxis;
      if (!n.detached && (interestedAxis == null || interestedAxis == axis)) nodes.add(n);
    }

    for (var n = node; n != null; n = n.outer) {
      add(n);
    }
    outermost.forEach(add);
    return nodes.isEmpty ? null : ._(nodes);
  }

  /// 消费契约钳制:反号 = 不消费,越量 = 全消费(与拦截器语义一致)。
  static double _clampConsumed(double consumed, double delta) {
    if (consumed == 0.0) return 0.0;
    if (consumed.sign != delta.sign) return 0.0;
    if (consumed.abs() > delta.abs()) return delta;
    return consumed;
  }

  /// 通知链中仍存活的参与者开始会话。
  void start(ScrollHostPosition driver, ScrollDeltaSource source) {
    for (final n in _nodes) {
      if (!n.detached) n.parent.onNestedScrollStartFrom(driver, source);
    }
  }

  /// 先通知真实取消，再由活动切换统一触发 end。
  void cancel() {
    for (final n in _nodes) {
      if (!n.detached) n.parent.onNestedScrollCancel();
    }
  }

  /// 通知链中仍存活的参与者结束会话。
  void end() {
    for (final n in _nodes) {
      if (!n.detached) n.parent.onNestedScrollEnd();
    }
  }

  /// 仅探测是否有协作方可以消费这笔输入，不改变折叠进度。
  bool canPreScroll(double delta, ScrollDeltaSource source) {
    if (delta == 0) return false;
    for (var i = _nodes.length - 1; i >= 0; i--) {
      final n = _nodes[i];
      if (!n.detached && n.parent.canConsumeNestedPreScroll(delta, source)) return true;
    }
    return false;
  }

  /// pre 段(外→内),返回全链消费总量。
  double preScroll(double delta, ScrollDeltaSource source) {
    var remaining = delta;
    for (var i = _nodes.length - 1; i >= 0; i--) {
      if (remaining.abs() <= precisionErrorTolerance) break;
      final n = _nodes[i];
      if (n.detached) continue;
      remaining -= _clampConsumed(n.parent.onNestedPreScroll(remaining, source), remaining);
    }
    return delta - remaining;
  }

  /// post 段(内→外),返回全链消费总量。
  double postScroll(double unconsumed, ScrollDeltaSource source) {
    var remaining = unconsumed;
    for (final n in _nodes) {
      if (remaining.abs() <= precisionErrorTolerance) break;
      if (n.detached) continue;
      remaining -= _clampConsumed(n.parent.onNestedPostScroll(remaining, source), remaining);
    }
    return unconsumed - remaining;
  }

  /// fling 速度交接(内→外),返回剩余速度。零速也**逐个**回调不短路——
  /// 这是手势收尾信号(snap 启动等),每个参与者都必须收到。
  double preFling(double velocity) {
    var remaining = velocity;
    for (final n in _nodes) {
      if (n.detached) continue;
      final residual = n.parent.onNestedPreFling(remaining);
      // 同拦截器契约:0 或同号且不放大才接受,否则视为不消费。
      if (residual == 0.0 ||
          (remaining != 0.0 && residual.sign == remaining.sign && residual.abs() <= remaining.abs())) {
        remaining = residual;
      }
    }
    return remaining;
  }
}
