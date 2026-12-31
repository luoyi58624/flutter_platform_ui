import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test/support/text.dart';

/// 桌面和控件内的文字走同一条路径，查询不再遍历第二套 Flutter 文字节点。
abstract final class DeskLabels {
  static Finder text(String label) => find.winText(label);
  static Finder containing(Pattern part) => find.winText(part, contains: true);

  static void expectFits(WidgetTester tester, Finder finder) {
    final box = tester.renderObject<RenderBox>(finder);
    expect(box.getMaxIntrinsicWidth(box.size.height), lessThanOrEqualTo(box.size.width + .5));
  }
}
