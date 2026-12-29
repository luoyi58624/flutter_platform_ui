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
