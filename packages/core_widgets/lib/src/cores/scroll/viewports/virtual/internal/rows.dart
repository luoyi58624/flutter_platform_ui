import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../../../foundation/extent_index.dart' show ExtentIndex;
import 'layout.dart';

/// 列表是单列的行布局。两种布局只在列宽、交叉轴对齐和行高的取值上有区别。
class const RowSpec({
  required final double spacing,
  final VirtualTracks? tracks,
  final double? extent,
  final double? aspectRatio,
  final bool stretch = true,
  final bool center = false,

  /// 每行自身已按相同的交叉轴尺寸布局，窗口外的行不再重复记录此共享尺寸。
  final bool sharedCrossExtent = false,
}) extends VirtualLayoutSpec {
  this
    : assert(spacing >= 0 && spacing < double.infinity),
      assert(extent == null || extent < double.infinity && (tracks == null ? extent > 0 : extent >= 0)),
      assert(aspectRatio == null || aspectRatio > 0 && aspectRatio < double.infinity);

  @override
  VirtualLayout createLayout() => _Rows(this);

  // 复用判断和哈希使用同一份布局条件，避免增减配置时漏掉其中一侧。
  (double, VirtualTracks?, double?, double?, bool, bool, bool) get _key =>
      (spacing, tracks, extent, aspectRatio, stretch, center, sharedCrossExtent);

  @override
  bool operator ==(Object other) => other is RowSpec && _key == other._key;

  @override
  int get hashCode => _key.hashCode;
}

/// 窗口按整行进出。定长时仅做乘除；自然尺寸在行尾提交该行最高项，修正后续行的位置。
final class _Rows(final RowSpec spec) extends VirtualLayout {
  int _columns = 1, _rows = 0;
  double _cross = 0, _stride = 0, _peak = 0;
  late BoxConstraints _box;
  ExtentIndex? _sizes;

  @override
  bool get orderedPositions => true;

  @override
  bool get usesEstimates => _sizes != null;

  @override
  bool shiftRows(int count, int? Function(int)? move) {
    if (spec.tracks != null || _sizes == null) return false;
    _sizes = _sizes!.resize(count, move: move);
    this.count = _rows = count;
    return true;
  }

  @override
  void rebuild(int count, VirtualConstraints constraints) {
    final vertical = constraints.axis == .vertical;
    final ratio = spec.aspectRatio;
    _cross = constraints.crossAxisExtent;
    if (spec.tracks case final tracks?) {
      // itemWidth 是物理宽度；横向排版先把期望宽度换算为高度。
      final width = tracks.itemExtent;
      _columns = tracks.resolve(_cross, itemExtent: vertical || width == null ? width : width / (ratio ?? 1));
      _cross = tracks.extentOf(_cross, _columns);
    }
    _rows = (count + _columns - 1) ~/ _columns;
    final main =
        spec.extent ??
        (ratio == null
            ? null
            : vertical
            ? _cross / ratio
            : _cross * ratio);
    _sizes = main == null ? ExtentIndex(_rows) : null;
    _stride = (main ?? 0) + spec.spacing;
    final min = spec.stretch ? _cross : 0.0;
    final max = constraints.allowCrossOverflow && spec.tracks == null ? double.infinity : _cross;
    _box = vertical
        ? .new(minWidth: min, maxWidth: max, minHeight: main ?? 0, maxHeight: main ?? double.infinity)
        : .new(minHeight: min, maxHeight: max, minWidth: main ?? 0, maxWidth: main ?? double.infinity);
  }

  @override
  BoxConstraints childConstraints(VirtualConstraints constraints) => _box;

  @override
  double get total => _rows == 0 ? 0 : (_sizes?.total ?? 0) + _rows * _stride - spec.spacing;

  @override
  double startOf(int index) {
    if (index >= count) return total;
    final row = _columns == 1 ? index : index ~/ _columns;
    return (_sizes?.prefix(row) ?? 0) + row * _stride;
  }

  @override
  double crossOf(int index, Size childSize, VirtualConstraints constraints) {
    if (spec.tracks case final tracks?) return tracks.offsetOf(index % _columns, _cross, constraints);
    if (spec.stretch) return 0;
    final extent = constraints.axis == .vertical ? childSize.width : childSize.height;
    final remaining = math.max(0.0, _cross - extent);
    if (spec.center) return remaining / 2;
    return axisDirectionIsReversed(constraints.crossAxisDirection) ? remaining : 0;
  }

  @override
  (int, int) unitOf(int index) {
    if (_columns == 1) return (index, index + 1);
    final first = index - index % _columns;
    return (first, math.min(count, first + _columns));
  }

  int _rowAt(double pixels, {bool first = false}) =>
      _sizes?.indexAt(pixels, spacing: spec.spacing, preferFirst: first) ??
      (pixels / _stride).floor().clamp(0, _rows - 1);

  @override
  int? anchorAt(double pixels) => spec.tracks == null ? _rowAt(pixels) : null;

  @override
  List<int> indicesIn(double start, double end) {
    // 固定行压到零时，步长只剩行距。间隙仍贡献总行程，但没有可见项；自然尺寸仍需首测。
    if (_rows == 0 || _sizes == null && _stride == spec.spacing) return const [];
    final first = _rowAt(start, first: true);
    final last = math.max(first, _rowAt(end - precisionErrorTolerance));
    return IndexSpan(first * _columns, math.min(count, (last + 1) * _columns));
  }

  @override
  bool measure(int index, double extent) {
    final sizes = _sizes;
    if (sizes == null) return false;
    if (_columns == 1) return sizes.measure(index, extent);
    final (first, end) = unitOf(index);
    _peak = index == first ? extent : math.max(_peak, extent);
    return index == end - 1 && sizes.measure(first ~/ _columns, _peak);
  }
}
