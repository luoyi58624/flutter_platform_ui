import 'dart:convert';

import 'package:core_widgets/cores.dart' show Scroll, ScrollState, VirtualGrid, VirtualList;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/docs.dart';

void main() {
  testWidgets('docs Div：100 行首次挂载', (tester) async {
    await tester.openDocsPreview(const PerformanceExample(), height: 256);
    final table = await tester.runDocsPreview('mount-results');
    expect(table.keys, ['SizedBox', 'ColoredBox', 'Text', 'Button']);
    for (final row in table.values) {
      expect(row.keys, ['Flutter', 'Div', 'Diff']);
      expect(row['Flutter'], endsWith(' ms'));
      expect(row['Div'], endsWith(' ms'));
      expect(row['Diff'], row['Flutter'] == '0.000 ms' ? equals('—') : endsWith('%'));
    }
    debugPrintSynchronously('DOCS_DIV ${jsonEncode(table)}');
  }, semanticsEnabled: false);

  for (final grid in [false, true]) {
    final name = grid ? 'Grid' : 'List';
    testWidgets('docs Scroll：$name 逐帧耗时与峰值工作量', (tester) async {
      late final _Trace flutter, scroll;
      void observe({required bool isFlutter, required int? elapsedUs}) {
        (isFlutter ? flutter : scroll).record(elapsedUs);
      }

      await tester.openDocsPreview(
        grid ? ScrollPerformance.grid(onFrame: observe) : ScrollPerformance.list(onFrame: observe),
        height: 480,
      );
      flutter = .new(tester.renderObject(find.byType(grid ? SliverGrid : SliverFixedExtentList)));
      scroll = .new(tester.renderObject(find.byType(grid ? VirtualGrid : VirtualList)));
      final table = await tester.runDocsPreview('scroll-results');
      final native = tester.widget<ScrollView>(find.byType(grid ? GridView : ListView));
      final custom = tester.state<ScrollState>(find.byType(Scroll));
      expect(native.controller!.offset, 1296);
      expect(custom.offset, native.controller!.offset);
      final report = {
        'table': table,
        'Flutter': flutter.summary('Flutter', table),
        'Scroll': scroll.summary('Scroll', table),
      };
      debugPrintSynchronously('DOCS_SCROLL_$name ${jsonEncode(report)}');
    }, semanticsEnabled: false);
  }
}

/// 只在示例停表后比较两帧的直接子节点，不给条目包探针，不改变渲染树。
class _Trace(final RenderObject segment) {
  Set<RenderObject> _previous = .identity();
  final _frames = <({int us, int added, int removed})>[];
  int _warmup = 0;

  void record(int? us) {
    final current = Set<RenderObject>.identity();
    segment.visitChildren(current.add);
    // 最后一帧预热作为首个采样帧的参照，预热本身不进入统计。
    if (us == null) {
      _warmup++;
    } else {
      final kept = current.where(_previous.contains).length;
      _frames.add((us: us, added: current.length - kept, removed: _previous.length - kept));
    }
    _previous = current;
  }

  /// 校验原始样本和页面三项读数一致。P95 用最近秩，峰值相同时报告首次出现的帧。
  Map<String, Object> summary(String side, Map<String, Map<String, String>> table) {
    expect(_warmup, 12);
    expect(_frames, hasLength(96));
    final times = _frames.map((frame) => frame.us).toList()..sort();
    final peak = _frames.indexWhere((frame) => frame.us == times.last);
    String ms(num us) => '${(us / 1000).toStringAsFixed(3)} ms';
    expect(table['Frames']?[side], times.length.toString());
    expect(table['Min']?[side], ms(times.first));
    expect(table['Avg']?[side], ms(times.reduce((a, b) => a + b) / times.length));
    expect(table['Max']?[side], ms(times.last));
    expect(_frames.any((frame) => frame.added > 0), isTrue);
    expect(_frames.any((frame) => frame.removed > 0), isTrue);
    return {
      'p95': ms(times[(times.length * .95).ceil() - 1]),
      'peakFrame': peak + 1,
      'peakAdded': _frames[peak].added,
      'peakRemoved': _frames[peak].removed,
      'bothFrames': _frames.where((frame) => frame.added > 0 && frame.removed > 0).length,
    };
  }
}
