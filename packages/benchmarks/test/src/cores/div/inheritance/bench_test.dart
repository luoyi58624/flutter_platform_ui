import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter_test/flutter_test.dart';

import 'bench.dart';

void main() {
  testWidgets('Div 继承：挂载、更新、变量传播和两类读者的实际查找', (tester) async {
    final result = DivTreeBench().measure();
    final direct = result['direct'] as Map<String, num>;
    final padded = result['padding3'] as Map<String, num>;
    expect(padded['renderObjects']! - direct['renderObjects']!, 300);
    expect(result, hasLength(12));
    debugPrintSynchronously('DIV_INHERITANCE ${jsonEncode(result)}');
  }, semanticsEnabled: false);
}
