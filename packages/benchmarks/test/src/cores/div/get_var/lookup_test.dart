import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter_test/flutter_test.dart';

import 'lookup.dart' show DivLookup;

void main() {
  testWidgets('最近的 DivElement：继承表与逐层查找，1～100 层', (tester) async {
    final bench = DivLookup();
    await tester.pumpWidget(bench.tree);
    final rows = bench.measure();
    expect(rows, hasLength(102)); // 直接父级到中间隔 100 层，另加未命中。
    for (final row in rows) {
      debugPrintSynchronously('DIV_LOOKUP $row');
    }
  }, semanticsEnabled: false);
}
