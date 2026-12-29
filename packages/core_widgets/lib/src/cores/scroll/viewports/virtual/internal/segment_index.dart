import 'dart:math' as math;
import 'dart:typed_data';

/// 直接成员的主轴目录。树节点存含前置间距的长度；不为段内业务行分配空间。
/// 外层决定哪些成员参与间距，目录只接受非负、有限的几何值。
final class SegmentIndex {
  SegmentIndex(int count) : _tree = Float64List(count + 1), _lengths = Float64List(count), _gaps = Float64List(count);

  final Float64List _tree, _lengths, _gaps;
  int _breaks = 0;

  int get length => _lengths.length;
  double extent(int i) => _lengths[i];
  double gap(int i) => _gaps[i];
  double span(int i) => _lengths[i] + _gaps[i];
  double get total => prefix(length);

  /// 仅测试时记录树节点访问数，防止反查退化为前缀嵌套二分。
  int debugReads = 0;

  /// 相邻尺寸及间距相同的连续链。第一项没有前置间距，不参与间距比较。
  int _break(int i) =>
      i <= 0 || i >= length || (_lengths[i] == _lengths[i - 1] && (i == 1 || _gaps[i] == _gaps[i - 1])) ? 0 : 1;

  double get _stride => length > 1 && _breaks == 0 ? span(1) : 0;

  /// 线性建树，每个节点只向直属父节点汇总一次。
  void reset(double Function(int) extentAt, double Function(int) gapAt) {
    _breaks = 0;
    _tree.fillRange(0, _tree.length, 0);
    for (var i = 0; i < length; i++) {
      final value = _lengths[i] = extentAt(i);
      final gap = _gaps[i] = gapAt(i);
      assert(value.isFinite && value >= 0 && gap.isFinite && gap >= 0);
      _breaks += _break(i);
      final node = i + 1;
      _tree[node] += value + gap;
      final parent = node + (node & -node);
      if (parent <= length) _tree[parent] += _tree[node];
    }
  }

  /// 改动只影响相邻两条等距关系，以及树上包含当前段的前缀。
  void update(int i, double value, double gap) {
    assert(value.isFinite && value >= 0 && gap.isFinite && gap >= 0);
    if (value == extent(i) && gap == this.gap(i)) return;
    final delta = value + gap - span(i);
    _breaks -= _break(i) + _break(i + 1);
    _lengths[i] = value;
    _gaps[i] = gap;
    _breaks += _break(i) + _break(i + 1);
    for (var node = i + 1; node <= length; node += node & -node) {
      _tree[node] += delta;
    }
  }

  /// 前 count 段的总长度，不含整个视口的 padding。
  double prefix(int count) {
    assert(count >= 0 && count <= length);
    if (count == 0) return 0;
    if (_stride > 0) return span(0) + (count - 1) * _stride;
    var sum = 0.0;
    for (var i = count; i > 0; i -= i & -i) {
      assert(++debugReads > 0);
      sum += _tree[i];
    }
    return sum;
  }

  double start(int i) => prefix(i) + gap(i);

  /// 第一个 end > x 的段及其不含当前 gap 的前缀。若在间隙中，
  /// 调用方仍需检查 start < 窗口右界；后续候选只累加 span。
  (int, double) locate(double x) {
    if (length == 0 || x < 0) return (0, 0);
    final stride = _stride;
    if (stride > 0) {
      var i = x < span(0)
          ? 0
          : x >= total
          ? length
          : ((x - span(0)) / stride).floor() + 1;
      while (i > 0 && prefix(i) > x) {
        i--;
      }
      while (i < length && prefix(i + 1) <= x) {
        i++;
      }
      return (i, prefix(i));
    }
    var i = 0;
    var sum = 0.0;
    for (var bit = 1 << (length.bitLength - 1); bit != 0; bit >>= 1) {
      final next = i + bit;
      if (next > length) continue;
      assert(++debugReads > 0);
      final end = sum + _tree[next];
      if (end <= x) {
        sum = end;
        i = next;
      }
    }
    return (i, sum);
  }
}

/// 混排段的预取范围目录。每 16 个直接成员共享一个叶块，不为段内的行建立索引。
/// 所有端点都相对块首，前一段长度改变时无需平移后面的块。
final class SegmentWindows(final SegmentIndex _index, final double Function(int) _cacheAt) {
  this {
    for (var node = _nodes.length - 1; node > 0; node--) {
      _refresh(node);
    }
  }

  static const _block = 16;
  // 最后一个叶块的编号决定树高，叶区从不小于块数的最小二次幂开始。
  late final _base = 1 << ((_index.length - 1) ~/ _block).bitLength;
  late final List<_WindowBounds> _nodes = .generate(_base * 2, (_) => .new(), growable: false);

  /// 非空时沿用原等预算的快速反查。
  double? get uniform => _nodes[1].uniform;

  void _refresh(int node) {
    final block = _nodes[node];
    if (node < _base) {
      final left = _nodes[node * 2], right = _nodes[node * 2 + 1];
      block
        ..span = left.span + right.span
        ..first = math.min(left.first, left.span + right.first)
        ..last = math.max(left.last, left.span + right.last)
        ..uniform = right.span == 0 || left.uniform == right.uniform ? left.uniform : null;
      return;
    }
    final start = (node - _base) * _block;
    final end = math.min(start + _block, _index.length);
    block
      ..span = 0
      ..first = double.infinity
      ..last = double.negativeInfinity
      ..uniform = start < end ? _cacheAt(start) : null;
    for (var i = start; i < end; i++) {
      final cache = _cacheAt(i);
      if (cache != block.uniform) block.uniform = null;
      block.span += _index.gap(i);
      final extent = _index.extent(i);
      if (extent <= 0) continue;
      block.first = math.min(block.first, block.span - cache);
      block.span += extent;
      block.last = math.max(block.last, block.span + cache);
    }
  }

  /// 单点变化只重算一个叶块以及它通向根的路径。
  void update(int index) {
    for (var node = _base + index ~/ _block; node > 0; node ~/= 2) {
      _refresh(node);
    }
  }

  /// 按业务顺序访问预算与窗口相交的项。返回 true 时立即终止（用于平移快路）。
  bool visit(double start, double end, bool Function(int, double) visitor) {
    bool walk(int node, double origin) {
      final bounds = _nodes[node];
      if (origin + bounds.first >= end || origin + bounds.last <= start) return false;
      if (node < _base) {
        return walk(node * 2, origin) || walk(node * 2 + 1, origin + _nodes[node * 2].span);
      }
      final first = (node - _base) * _block;
      final limit = math.min(first + _block, _index.length);
      for (var i = first; i < limit; i++) {
        assert(++debugReads > 0);
        final left = origin + _index.gap(i);
        origin += _index.span(i);
        final cache = _cacheAt(i);
        if (left < origin && left - cache < end && origin + cache > start && visitor(i, left)) return true;
      }
      return false;
    }

    return start < end && walk(1, 0);
  }

  /// 测试记录实际检查的叶内成员数，包括被精确判窗排除的项。
  int debugReads = 0;
}

final class _WindowBounds {
  double span = 0, first = double.infinity, last = double.negativeInfinity;
  double? uniform;
}
