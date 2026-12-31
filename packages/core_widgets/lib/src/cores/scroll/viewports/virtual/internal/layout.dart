import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../scroll.dart' show ScrollState;

/// 列表和网格的窗口永远连续。只保存起止两个整数，不生成每行的索引数组。
final class IndexSpan(final int start, final int end) extends ListBase<int> {
  @override
  int get length => end - start;

  @override
  int operator [](int index) {
    RangeError.checkValidIndex(index, this);
    return start + index;
  }

  @override
  set length(int value) => throw UnsupportedError('不可变的索引区间');

  @override
  void operator []=(int index, int value) => throw UnsupportedError('不可变的索引区间');
}

/// 区段给出整段尺寸；只有与缓存窗口相交的条目才需要挂载。
mixin VirtualSegment on RenderBox {
  @override
  VirtualConstraints get constraints {
    final value = super.constraints;
    if (value is! VirtualConstraints) {
      throw FlutterError('虚拟段需要虚拟滚动约束，请放入 Scroll 的 children: […]，留白请用段自身的 padding。');
    }
    return value;
  }

  /// 真实业务数量不包含分隔符，也不把包装层计为新的一行。
  int get businessCount;
  bool get lazy;

  /// 仅按需段提供预取策略，常驻项不因邻段的预算扩大窗口。
  ScrollCacheExtent? get cacheExtent => null;

  /// 已按阅读方向解析的段内边距。业务序号只计条目，空段若有留白仍占布局空间。
  EdgeInsets get insets => .zero;

  /// 逻辑起边随主轴方向变化，绘制仍使用物理左、上边距。
  static double leading(EdgeInsets insets, AxisDirection direction) => switch (direction) {
    .down => insets.top,
    .up => insets.bottom,
    .right => insets.left,
    .left => insets.right,
  };

  int _base = 0;
  int get semanticBase => _base;
  set semanticBase(int value) {
    if (_base == value) return;
    _base = value;
    markNeedsSemanticsUpdate();
  }

  bool get participates => businessCount != 0 || insets != EdgeInsets.zero;

  /// 实测尺寸改变时，视口在本次布局内抵消锚点位移。
  double correction = 0;

  /// 缓存完整覆盖新的可见区和预取区时，只改变绘制坐标。
  bool canPan(double delta) => false;
}

@immutable
class const VirtualConstraints({
  required final ScrollState state,
  required final AxisDirection axisDirection,
  required final AxisDirection crossAxisDirection,
  required final double crossAxisExtent,

  /// 只放开列表条目的上限；网格和瀑布流仍用有限轨道。
  final bool allowCrossOverflow = false,
  required final double localPixels,
  required final double viewportMainAxisExtent,
  required final double cache,
  required final double precedingScrollExtent,
}) extends BoxConstraints {
  Axis get axis => axisDirectionToAxis(axisDirection);
  double get scrollOffset => math.max(0, localPixels);
  double get remainingPaintExtent => math.max(0, viewportMainAxisExtent + math.min(0, localPixels));
  double get cacheOrigin => -math.min(cache, scrollOffset);
  double get remainingCacheExtent =>
      math.max(0, localPixels + viewportMainAxisExtent + cache - scrollOffset - cacheOrigin);

  BoxConstraints asBoxConstraints({double? crossAxisExtent}) {
    final cross = crossAxisExtent ?? this.crossAxisExtent;
    return axis == .vertical ? .tightFor(width: cross) : .tightFor(height: cross);
  }

  // 把最常变化的滚动位置放在首位；相等与哈希共享相同的约束字段。
  (AxisDirection, AxisDirection, double, bool) get _axes =>
      (axisDirection, crossAxisDirection, crossAxisExtent, allowCrossOverflow);

  @override
  bool operator ==(Object other) =>
      other is VirtualConstraints &&
      other.localPixels == localPixels &&
      other.state == state &&
      other.viewportMainAxisExtent == viewportMainAxisExtent &&
      other.cache == cache &&
      other.precedingScrollExtent == precedingScrollExtent &&
      other._axes == _axes;

  @override
  int get hashCode => Object.hash(state, localPixels, viewportMainAxisExtent, cache, precedingScrollExtent, _axes);
}

/// 布局规格值对象：相等时沿用已有布局与实测，不等时由渲染器重建布局。
@immutable
abstract class VirtualLayoutSpec {
  const VirtualLayoutSpec();

  VirtualLayout createLayout();
}

/// 自然尺寸布局算法：只管几何，不认识 Widget 与 Element。
///
/// 渲染器按序号升序逐个 [measure]，网格依赖这一顺序在行尾提交行高。
abstract class VirtualLayout {
  (int, Axis, double, bool)? _geometry;
  int get count => _geometry?.$1 ?? -1;

  /// 增删只改变序号时可迁移已测宽度；轴向、溢出策略或可用宽度改变时必须重测。
  bool matchesCrossConstraints(VirtualConstraints c) =>
      _geometry == (count, c.axis, c.crossAxisExtent, c.allowCrossOverflow);

  /// 仅已知增删且测量条件未变时调用。多列和瀑布流不能按单条业务行迁移。
  bool shiftRows(int count, int? Function(int)? move) => false;

  @protected
  set count(int value) {
    final (_, axis, width, overflow) = _geometry!;
    _geometry = (value, axis, width, overflow);
  }

  /// 几何与预取窗口、复用类型无关；只在布局输入改变或显式重排时重新实测。
  bool sync(int count, VirtualConstraints constraints, {bool force = false}) {
    final next = (count, constraints.axis, constraints.crossAxisExtent, constraints.allowCrossOverflow);
    if (!force && next == _geometry) return false;
    _geometry = next;
    rebuild(count, constraints);
    return true;
  }

  @protected
  void rebuild(int count, VirtualConstraints constraints);

  /// 位置是否依赖实测；固定格尺寸的布局无需先测量再定窗口。
  bool get usesEstimates => true;

  /// 单元按索引连续排列，实测只改变后续位置而不会重排单元，可用游标推进窗口。
  bool get orderedPositions => false;

  BoxConstraints childConstraints(VirtualConstraints constraints);

  double get total;

  double startOf(int index);

  /// 条目在交叉轴上的物理偏移。
  double crossOf(int index, Size childSize, VirtualConstraints constraints);

  /// 与主轴区间 [start, end) 相交的条目，升序；网格按整行返回。
  List<int> indicesIn(double start, double end);

  /// 必须一起测量的最小条目区间 [first, end)，网格为整行。
  (int, int) unitOf(int index) => (index, index + 1);

  /// 写入实测主轴尺寸，返回已有位置是否改变，供渲染器修正锚点。
  bool measure(int index, double extent);

  /// 没有真实可见条目时按估值推算锚点；返回 null 表示保持输入像素。
  int? anchorAt(double pixels) => null;

  /// 开始记录本轮可见条目，布局可据此保存下一轮补测的逐列参考位置。
  void beginRetain() {}

  /// 本轮实际绘制的条目，布局据此记录下轮补测的参考位置。
  void retain(int index) {}
}

/// 交叉轴轨道声明：固定数量，或由目标尺寸按可用空间推算。
@immutable
class VirtualTracks {
  const VirtualTracks({this.count, this.itemExtent, this.minExtent, this.maxExtent, this.spacing = 0})
    : assert(count == null || count > 0),
      assert(itemExtent == null || itemExtent > 0 && itemExtent < double.infinity),
      assert(minExtent == null || minExtent > 0 && minExtent < double.infinity),
      assert(maxExtent == null || maxExtent > 0 && maxExtent < double.infinity),
      assert(spacing >= 0 && spacing < double.infinity),
      assert(
        (count == null ? 0 : 1) +
                (itemExtent == null ? 0 : 1) +
                (minExtent == null ? 0 : 1) +
                (maxExtent == null ? 0 : 1) ==
            1,
        'crossAxisCount、itemWidth、minCrossAxisExtent、maxCrossAxisExtent 必须且只能指定一个。',
      );

  final int? count;
  final double? itemExtent;
  final double? minExtent;
  final double? maxExtent;
  final double spacing;

  /// 轨道数；[itemExtent] 覆盖声明值，供横向网格按宽高比换算后的目标使用。
  int resolve(double crossExtent, {double? itemExtent}) {
    if (count case final count?) return count;
    final cross = math.max(0.0, crossExtent);
    // 预估尺寸只决定轨道数，间距在数量确定后扣除。
    if (itemExtent ?? this.itemExtent case final target?) return math.max(1, (cross / target).floor());
    if (minExtent case final min?) return math.max(1, ((cross + spacing) / (min + spacing)).floor());
    return math.max(1, ((cross + spacing) / (maxExtent! + spacing)).ceil());
  }

  /// 扣除间距后均分的单轨尺寸。
  double extentOf(double crossExtent, int tracks) => math.max(0.0, (crossExtent - (tracks - 1) * spacing) / tracks);

  /// 第 [track] 条轨道的物理交叉轴偏移。
  double offsetOf(int track, double extent, VirtualConstraints constraints) {
    final cross = track * (extent + spacing);
    return axisDirectionIsReversed(constraints.crossAxisDirection)
        ? constraints.crossAxisExtent - cross - extent
        : cross;
  }

  (int?, double?, double?, double?, double) get _key => (count, itemExtent, minExtent, maxExtent, spacing);

  @override
  bool operator ==(Object other) => other is VirtualTracks && _key == other._key;

  @override
  int get hashCode => _key.hashCode;
}
