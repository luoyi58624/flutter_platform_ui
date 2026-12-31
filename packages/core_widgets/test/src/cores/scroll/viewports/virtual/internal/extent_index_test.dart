import 'dart:math' as math;

import 'package:core_widgets/foundation.dart' show ExtentIndex;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('异高前缀和、间距与逆查询同逐行累加一致，更新后可恢复等高', () {
    final random = math.Random(1257);
    const count = 257;
    final index = ExtentIndex(count, estimate: 32);
    final rows = List.filled(count, 32.0);
    for (var round = 0; round < 600; round++) {
      final row = random.nextInt(count);
      final height = random.nextInt(9) * 8.0;
      rows[row] = height;
      index.measure(row, height);
      final spacing = round.isEven ? 0.0 : 3.0;
      final starts = <double>[0];
      for (final size in rows) {
        starts.add(starts.last + size + spacing);
      }
      expect(index.total, starts.last - spacing * count);
      expect(index.prefix(row), starts[row] - row * spacing);
      for (final x in [starts[row], starts[row + 1], random.nextDouble() * starts.last]) {
        final expected = x == 0 ? 0 : math.min(count - 1, starts.lastIndexWhere((v) => v <= x));
        expect(index.indexAt(x, spacing: spacing), expected);
        final first = starts.indexOf(x);
        expect(
          index.indexAt(x, spacing: spacing, preferFirst: true),
          first < 0 ? expected : math.min(count - 1, first),
        );
      }
    }
    for (var row = 0; row < count; row++) {
      index.measure(row, 32);
    }
    expect(index.total, 32 * count);
    expect(index.indexAt(96), 3);
  });

  test('首批零高项不会被后续估计值撑开，超大长度只更新稀疏例外', () {
    const count = 1000000000;
    final index = ExtentIndex(count);
    index
      ..measure(0, 0)
      ..measure(2, 0)
      ..measure(3, 16)
      ..measure(count - 2, 128);
    expect(index.total, (count - 2) * 16 + 112);
    expect(index.prefix(3), 16);
    expect(index.indexAt(16, preferFirst: true), 2);
    expect(index.indexAt(16), 3);
    expect(index.indexAt(index.total - 17), count - 2);
    expect(index.indexAt(index.total - 16), count - 1);
  });

  test('从短前缀跨越多级索引再回写，未测尾部、零高项和抵消的差值均可逆查', () {
    const end = 1 << 25;
    final index = ExtentIndex(end * 2, estimate: 40);
    index
      ..measure(0, 80)
      ..measure(1, 0)
      ..measure(4, 56)
      ..measure(end, 64);
    expect(index.prefix(2), 80);
    expect(index.indexAt(80, preferFirst: true), 1);
    expect(index.indexAt(80), 2);
    expect(index.prefix(end), end * 40 + 16);
    expect(index.prefix(end + 8), (end + 8) * 40 + 40);
    index
      ..measure(0, 40)
      ..measure(end, 0);
    final edge = index.prefix(end);
    expect(index.indexAt(edge, preferFirst: true), end);
    expect(index.indexAt(edge), end + 1);
    expect(index.indexAt(edge + 80), end + 3);
    expect(index.indexAt(edge + 79), end + 2);
  });

  test('尾增原位放宽索引边界；重排只回查非等高项并释放已删记录', () {
    final heights = ExtentIndex(100)
      ..measure(0, 40)
      ..measure(5, 120)
      ..measure(45, 0);
    const count = 1000000000;
    expect(heights.resize(count), same(heights));
    expect(heights.total, count * 40 + 40);
    final moved = <int>[];
    final next = heights.resize(
      count - 1,
      move: (i) {
        moved.add(i);
        return i == 5 ? null : i - 1;
      },
    );
    expect(moved, [5, 45]);
    expect(next.total, (count - 2) * 40);
    expect(next.indexAt(44 * 40), 45);
    expect(next.indexAt(44 * 40, preferFirst: true), 44);
  });

  test('空索引可查总长，越界读写不能污染后续前缀', () {
    final empty = ExtentIndex(0);
    expect(empty.total, 0);
    expect(empty.indexAt(30), 0);
    expect(() => empty.extentAt(0), throwsRangeError);
    expect(() => empty.measure(-1, 1), throwsRangeError);
    final index = ExtentIndex(7);
    index.measure(0, 0);
    index.measure(2, 0);
    index.measure(1, 40);
    expect(index.total, 200);
    expect(index.indexAt(40, preferFirst: true), 2);
    expect(index.indexAt(40), 3);
    expect(index.indexAt(.infinity), 6);
    expect(() => index.measure(7, 20), throwsRangeError);
    expect(() => index.prefix(8), throwsRangeError);
    expect(index.prefix(7), 200);
  });
}
