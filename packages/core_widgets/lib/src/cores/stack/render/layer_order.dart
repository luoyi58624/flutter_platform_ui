part of '../stack.dart';

/// 显式层序的惰性缓存。相同 zIndex 按当前 children 顺序排列，与排序算法的稳定性无关。
final class _LayerOrderCache {
  int debugRebuildCount = 0;
  int debugComparisons = 0;

  int _compare(RenderBox a, RenderBox b) {
    assert(++debugComparisons > 0);
    final left = a.parentData! as _StackParentData;
    final right = b.parentData! as _StackParentData;
    final z = left.zIndex.compareTo(right.zIndex);
    return z != 0 ? z : left.mountOrder.compareTo(right.mountOrder);
  }

  List<RenderBox>? _orderedChildren;
  Map<RenderBox, int>? _orderedIndices;
  bool _resolved = false;
  RenderBox? _dirtyChild;
  bool _multipleDirtyChildren = false;
  RenderBox? _recentChild;
  int? _recentIndex;

  /// 标记结构或层级元数据已经变化。
  void invalidate() {
    _resolved = false;
    _orderedChildren = null;
    _orderedIndices = null;
    _dirtyChild = null;
    _multipleDirtyChildren = false;
    _recentChild = null;
    _recentIndex = null;
  }

  /// 仅一个成员的元数据变化时保留列表，首次读取再重插或合批排序。
  void invalidateChild(RenderBox child) {
    if (_orderedChildren == null) {
      invalidate();
      return;
    }
    if (_resolved) {
      _dirtyChild = child;
      _multipleDirtyChildren = false;
    } else if (!identical(_dirtyChild, child)) {
      _multipleDirtyChildren = true;
    }
    _resolved = false;
  }

  void _repairChild(List<RenderBox> ordered, RenderBox child) {
    final index = _indexOf(ordered, child);
    assert(index != null, '单成员修复不能与结构增删混用');
    ordered.removeAt(index!);
    var low = 0;
    var high = ordered.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_compare(ordered[middle], child) <= 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    ordered.insert(low, child);
    _orderedIndices = null;
    _recentChild = child;
    _recentIndex = low;
  }

  int? _indexOf(List<RenderBox> ordered, RenderBox child) {
    if (identical(_recentChild, child)) return _recentIndex;
    // 连续调整同一成员不必每次分配整张索引表；切换目标后再按需建立。
    if (_recentChild == null && _orderedIndices == null) {
      final index = ordered.indexWhere((candidate) => identical(candidate, child));
      if (index < 0) return null;
      _recentChild = child;
      return _recentIndex = index;
    }
    final indices = _orderedIndices ??= Map<RenderBox, int>.identity();
    if (indices.isEmpty) {
      for (var index = 0; index < ordered.length; index++) {
        indices[ordered[index]] = index;
      }
    }
    _recentChild = child;
    return _recentIndex = indices[child];
  }

  /// 单项元数据更新后，其相邻排序关系是否仍满足当前显式快照。
  ///
  /// 连续更新同一成员复用最近位置，切换目标才惰性建立 identity → index 表；
  /// 普通有序宿主不调用此方法，不分配索引表。
  bool canRetainOrderFor(RenderBox child) {
    final ordered = _orderedChildren;
    if (!_resolved || ordered == null) return false;
    final index = _indexOf(ordered, child);
    if (index == null) return false;
    return (index == 0 || _compare(ordered[index - 1], child) <= 0) &&
        (index + 1 == ordered.length || _compare(child, ordered[index + 1]) <= 0);
  }

  /// 同一帧只有一个脏成员时做二分重插；多个变更合并为一次排序。
  List<RenderBox> resolve(RenderBox? firstChild) {
    if (_resolved) return _orderedChildren!;
    _resolved = true;
    assert(++debugRebuildCount > 0);

    final retained = _orderedChildren;
    if (retained != null) {
      final dirtyChild = _dirtyChild;
      if (!_multipleDirtyChildren && dirtyChild != null) {
        _repairChild(retained, dirtyChild);
      } else {
        retained.sort(_compare);
        _orderedIndices = null;
        _recentChild = null;
        _recentIndex = null;
      }
      _dirtyChild = null;
      _multipleDirtyChildren = false;
      return retained;
    }

    final ordered = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      ordered.add(child);
      child = (child.parentData! as _StackParentData).nextSibling;
    }
    ordered.sort(_compare);
    return _orderedChildren = ordered;
  }
}
