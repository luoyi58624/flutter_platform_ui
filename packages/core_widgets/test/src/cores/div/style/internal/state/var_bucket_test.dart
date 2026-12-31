import 'dart:math';

import 'package:core_widgets/src/cores/div/style/internal/state/var_bucket.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// 小桶可多次报告同一段；只比较 OR 后的有效位，不依赖遍历顺序或内部表示。
  void check(VarBucket bucket, Set<int> slots) {
    final expected = <int, int>{};
    for (final id in slots) {
      final index = id ~/ 32;
      expected[index] = (expected[index] ?? 0) | (1 << (id % 32));
    }
    final actual = <int, int>{};
    bucket.visitWords((index, word) {
      if (word != 0) actual[index] = (actual[index] ?? 0) | word;
    });
    expect(actual, expected);
    expect(bucket.isEmpty, slots.isEmpty);
  }

  test('同段及跨段边界：逐步扩容、交错移除、清空后复用', () {
    final bucket = VarBucket(#color, 1);
    final slots = <int>{};
    const ids = [0, 1, 29, 30, 31, 32, 33, 62, 63, 64, 65, 127, 128, 255, 256, 1023, 4096, 65535, 65536];
    check(bucket, slots);
    for (final id in ids) {
      bucket.add(id, id + 1);
      check(bucket, slots..add(id));
    }
    for (final id in [...ids.where((i) => i.isOdd), ...ids.where((i) => i.isEven)]) {
      bucket.remove(id);
      check(bucket, slots..remove(id));
    }
    bucket.add(0, 65537);
    check(bucket, slots..add(0));
  });

  test('稀疏高位与稠密低位反复转换，保留的槽不丢失', () {
    final bucket = VarBucket(#size, 2);
    const capacity = 4096;
    final slots = {capacity - 1};
    bucket.add(capacity - 1, capacity);
    for (var round = 0; round < 3; round++) {
      for (var i = 0; i < 2048; i++) {
        bucket.add(i, capacity);
        slots.add(i);
      }
      check(bucket, slots);
      for (var i = 2047; i >= 0; i--) {
        bucket.remove(i);
        slots.remove(i);
      }
      check(bucket, slots);
    }
    bucket.remove(capacity - 1);
    check(bucket, slots..clear());
  });

  test('固定种子反复登记、释放与复用槽号，每步与 Set 比对', () {
    final random = Random(0x7121);
    final bucket = VarBucket(#icon, 4);
    final slots = <int>{};
    const capacity = 257;
    for (var step = 0; step < 1000; step++) {
      final id = random.nextInt(capacity);
      if (slots.remove(id)) {
        bucket.remove(id);
      } else {
        slots.add(id);
        bucket.add(id, capacity);
      }
      check(bucket, slots);
    }
  });
}
