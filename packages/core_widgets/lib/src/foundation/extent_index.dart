import 'dart:math' as math;

/// 基准高度 + 例外项的稀疏树状数组。索引只取决于测过的尺寸，不读取业务类型。
///
/// 首个非零条目给出估值；全部等高时不分配逐项数据，位置与序号可以直接换算。
/// 非等高时更新、前缀和及逆查询都是 O(log n)，不对前缀反复做二分。
final class ExtentIndex {
  /// 为 length 项建立尺寸索引。可通过 estimate 提供未测项的默认尺寸。
  /// 未指定时先按 100 估计，测出首个正值后以它作为基准。
  ExtentIndex(int length, {double? estimate})
    : assert(length >= 0),
      assert(estimate == null || estimate > 0 && estimate.isFinite),
      _estimate = estimate,
      _length = length;

  /// 数据总量，只决定寻址边界，不按长度分配数组。
  int get length => _length;
  int _length;
  double? _estimate;
  double get _base => _estimate ?? 100;
  final _sizes = <int, double>{};
  final _tree = <int, double>{};
  double _delta = 0;
  // 只为出现过偏差的前缀建树。_tail 之后仍全是估值，_span 是覆盖此前缀的 2 的幂。
  int _tail = 0, _span = 1;

  /// 只包含条目，不含额外间距的总长度。
  double get total => length * _base + _delta;

  /// 纯尾增只放宽寻址边界；其余已知增删只迁移偏离估值的项，删除项不转交给后继。
  ExtentIndex resize(int count, {int? Function(int)? move}) {
    if (move == null) {
      if (count < length) throw ArgumentError.value(count, 'count');
      _length = count;
      return this;
    }
    final next = ExtentIndex(count, estimate: _estimate);
    for (final entry in _sizes.entries) {
      final index = move(entry.key);
      if (index != null && index < count) next.measure(index, entry.value);
    }
    return next;
  }

  /// 已测条目返回实际尺寸，未测时取当前估值。
  double extentAt(int i) {
    if (i < 0 || i >= length) throw RangeError.index(i, this, 'i', null, length);
    return _sizes[i] ?? _base;
  }

  /// 前 end 项的累计尺寸，不含下标为 end 的条目。
  double prefix(int end) {
    if (end < 0 || end > length) throw RangeError.range(end, 0, length, 'end');
    var value = end * _base;
    if (end >= _tail || _tree.isEmpty) return value + _delta;
    for (var i = end; i > 0; i &= i - 1) {
      value += _tree[i] ?? 0;
    }
    return value;
  }

  /// 从像素 offset 反查序号。spacing 是相邻项间距，间距计入前一项。
  /// 连续零高项位于同一起点时，preferFirst 取首个，否则取最后一个。
  /// 超出范围时取最近的端点；空集合和起点返回 0。
  int indexAt(double offset, {double spacing = 0, bool preferFirst = false}) {
    assert(spacing >= 0 && spacing.isFinite);
    if (length == 0 || offset <= 0) return 0;
    if (offset == double.infinity) return length - 1;
    final stride = _base + spacing;
    if (_tree.isEmpty) return math.min(length - 1, (offset / stride).floor());
    final edge = _tail * stride + _delta;
    if (offset > edge) return math.min(length - 1, _tail + ((offset - edge) / stride).floor());
    var index = 0;
    var exact = -1;
    var extra = 0.0;
    for (var bit = _span; bit != 0; bit >>= 1) {
      final next = index + bit;
      if (next > _tail) continue;
      final sum = extra + (_tree[next] ?? 0);
      final value = next * stride + sum;
      if (preferFirst ? value < offset : value <= offset) {
        index = next;
        extra = sum;
      } else if (preferFirst && value == offset) {
        exact = next;
      }
    }
    if (exact > 0) return math.min(exact, length - 1);
    return math.min(index, length - 1);
  }

  // 按需扩展根结点。向后滑动时无需为尚未访问的上亿行反复更新高层祖先。
  void _add(int i, double delta) {
    if (i >= _tail) {
      _tail = i + 1;
      while (_span < _tail) {
        _span *= 2;
        if (_delta != 0) _tree[_span] = _delta;
      }
    }
    _delta += delta;
    for (i++; i <= _span; i += i & -i) {
      final next = (_tree[i] ?? 0) + delta;
      if (next == 0) {
        _tree.remove(i);
      } else {
        _tree[i] = next;
      }
    }
  }

  /// 用实测的非负尺寸 extent 更新第 index 项。返回尺寸或估值是否改变。
  bool measure(int index, double extent) {
    if (!extent.isFinite || extent < 0) throw StateError('条目布局尺寸必须是有限的非负数。');
    final old = extentAt(index);
    if (_estimate == null && extent > 0) {
      _estimate = extent;
      // 一开始可能只有占位用的零高项，改变估值不能把这些项撑开。
      if (_sizes.isNotEmpty) {
        _sizes.remove(index);
        _tree.clear();
        _delta = 0;
        for (final i in _sizes.keys) {
          _add(i, -extent);
        }
      }
      return old != extent;
    }
    if (old == extent) return false;
    if (extent == _base) {
      _sizes.remove(index);
    } else {
      _sizes[index] = extent;
    }
    _add(index, extent - old);
    return true;
  }
}
