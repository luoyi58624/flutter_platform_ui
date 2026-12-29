import 'dart:math';

import 'package:core_widgets/src/cores/scroll/viewports/virtual/internal/segment_index.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('独立预算区间与线性判窗一致，间距、空段、长度和预算单点更新后仍按序访问', () {
    final random = Random(827);
    final index = SegmentIndex(137)..reset((_) => random.nextInt(100).toDouble(), (_) => random.nextInt(6).toDouble());
    final budgets = List.filled(index.length, 250.0);
    final windows = SegmentWindows(index, (i) => budgets[i]);
    expect(windows.uniform, 250);
    for (var pass = 0; pass < 200; pass++) {
      final changed = random.nextInt(index.length);
      index.update(changed, random.nextInt(8) * 20.0, random.nextInt(5).toDouble());
      budgets[changed] = random.nextInt(12) * 30.0;
      windows.update(changed);
      final start = random.nextDouble() * index.total - 50;
      final end = start + 300;
      final actual = <(int, double)>[];
      windows.visit(start, end, (i, left) {
        actual.add((i, left));
        return false;
      });
      expect(actual, [
        for (var i = 0; i < index.length; i++)
          if (index.extent(i) > 0 && index.start(i) < end + budgets[i] && index.prefix(i + 1) > start - budgets[i])
            (i, index.start(i)),
      ]);
    }
  });

  test('大预算越过一万项只读相交叶块，缩回后不再访问远块', () {
    final index = SegmentIndex(10001)..reset((_) => 10, (_) => 0);
    final budgets = List.filled(index.length, 0.0)..last = 99900;
    final windows = SegmentWindows(index, (i) => budgets[i]);
    final hits = <int>[];
    bool visit(int index, double start) {
      hits.add(index);
      return false;
    }

    windows.visit(100, 120, visit);
    expect(hits, [10, 11, 10000]);
    expect(windows.debugReads, lessThanOrEqualTo(32));
    budgets.last = 0;
    windows.update(10000);
    hits.clear();
    windows.debugReads = 0;
    windows.visit(100, 120, visit);
    expect(hits, [10, 11]);
    expect(windows.debugReads, 16);
    expect(windows.uniform, 0);
  });

  test('异高、单点更新、空段与插删重建对照线性参考', () {
    final random = Random(199906);
    double value() => random.nextInt(5) == 0 ? 0 : random.nextInt(500) / 8;
    final heights = <double>[], gaps = <double>[];
    var index = SegmentIndex(0);
    for (var pass = 0; pass < 400; pass++) {
      if (pass % 3 == 0 || heights.isEmpty) {
        final i = random.nextInt(heights.length + 1);
        if (i < heights.length && random.nextInt(5) == 0) {
          heights.removeAt(i);
          gaps.removeAt(i);
        } else {
          heights.insert(i, value());
          gaps.insert(i, value());
        }
        index = SegmentIndex(heights.length)..reset((i) => heights[i], (i) => gaps[i]);
      } else {
        final i = random.nextInt(heights.length);
        index.update(i, heights[i] = value(), gaps[i] = value());
      }

      var total = 0.0;
      final ends = <double>[];
      for (var i = 0; i < heights.length; i++) {
        expect(index.start(i), total + gaps[i]);
        total += heights[i] + gaps[i];
        ends.add(total);
      }
      expect(index.total, total);
      for (final x in [-1.0, 0.0, ...ends.take(3), total * random.nextDouble(), total]) {
        index.debugReads = 0;
        final (i, prefix) = index.locate(x);
        expect(index.debugReads, lessThanOrEqualTo(heights.length.bitLength));
        expect(i, ends.takeWhile((v) => v <= x).length);
        expect(prefix, i == 0 ? 0 : ends[i - 1]);
      }
    }
  });

  test('空目录、重复端点、间隙与超长段', () {
    expect(SegmentIndex(0).locate(20), (0, 0));
    final index = SegmentIndex(6)..reset((i) => [0.0, 0, 10, 0, 0, 1e12][i].toDouble(), (i) => i == 5 ? 5 : 0);
    expect(index.locate(0), (2, 0));
    expect(index.locate(10), (5, 10));
    expect(index.start(5), 15);
    expect(index.locate(14), (5, 10));
    expect(index.locate(1e12 + 15), (6, 1e12 + 15));
    index.update(5, 0, 0);
    expect(index.locate(10), (6, 10));
  });

  test('小数等距按实测端点修正，局部更新后可恢复算术定位', () {
    final index = SegmentIndex(10000)..reset((_) => .3, (i) => i == 0 ? 0 : .1);
    for (final i in [1, 5, 17, 1234, 9999]) {
      final x = index.prefix(i);
      expect(index.locate(x), (i, x));
      expect(index.locate(x - 1e-8).$1, i - 1);
    }
    expect(index.debugReads, 0);
    index.update(503, 55, .1);
    index.locate(2550);
    expect(index.debugReads, inInclusiveRange(1, 14));
    index.update(503, .3, .1);
    index.debugReads = 0;
    expect(index.locate(index.total).$1, 10000);
    expect(index.debugReads, 0);
  });
}
