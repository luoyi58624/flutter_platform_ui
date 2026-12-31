import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

export '../../../../docs/test/benchmarks.dart';

/// 复用 docs 示例和它们展示的结果，基准不另建计时路径。
extension DocsPreview on WidgetTester {
  /// 按 @Preview 的逻辑像素高度和网页四边内距挂载一个示例。
  Future<void> openDocsPreview(Widget example, {required double height}) async {
    await pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: SizedBox(
            width: 640,
            height: height,
            child: Padding(padding: const .all(24), child: example),
          ),
        ),
      ),
    );
    await pumpAndSettle();
  }

  /// 点击页面上的 Run，按原表头读取同一轮数据，不用 pump 的耗时代替示例的读数。
  Future<Map<String, Map<String, String>>> runDocsPreview(String key) async {
    await tap(find.byWidgetPredicate((w) => w is Button && w.child == 'Run'));
    await pumpAndSettle(const .new(milliseconds: 16));
    final table = find.byKey(ValueKey(key));
    final rows = find.descendant(of: table, matching: find.byType(Row));
    final data = <List<String>>[];
    for (final row in widgetList<Row>(rows)) {
      final cells = find.descendant(
        of: find.byWidget(row),
        matching: find.byWidgetPredicate((w) => w is Div && w.child is String),
      );
      data.add(widgetList<Div>(cells).map((cell) => cell.child as String).toList());
    }
    expect(data, isNotEmpty);
    final header = data.first;
    final results = <String, Map<String, String>>{};
    for (final row in data.skip(1)) {
      expect(row, hasLength(header.length));
      results[row.first] = {for (var i = 1; i < row.length; i++) header[i]: row[i]};
    }
    return results;
  }
}
