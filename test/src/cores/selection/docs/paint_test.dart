import 'package:base_ui/base_ui.dart' show ElSelectionController, ElDocsSelection, ElStyle, ElView;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:base_ui/src/cores/div/render/view.dart' show ElRenderView;
import 'package:base_ui/src/cores/selection/core/core.dart' show selectionParticipantOf;

import '../support/selection.dart';
import '../support/el_test_app.dart';

/// 文档选区绘制语义：
///
/// - 端点移动只通知范围真正变化的成员，其余段落不重绘
/// - 同一段相邻行的高亮上下相接，没有行距缝隙
/// - 选区颜色沿样式父链继承祖先 ElView 的 selection

Widget _app(Widget child) {
  return ElTestApp(
    home: Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topLeft, child: child),
    ),
  );
}

Finder _paragraph(int index) => find.byKey(ValueKey('p$index'));

/// 段落 [index] 内水平比例 [fraction] 处、垂直居中的全局坐标。
Offset _at(WidgetTester tester, int index, double fraction) {
  final rect = tester.getRect(_paragraph(index));
  return Offset(rect.left + rect.width * fraction, rect.center.dy);
}

void main() {
  testWidgets('拖选从第 3 段延伸到第 4 段只通知这两段', (tester) async {
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < 5; index++) ElView(key: ValueKey('p$index'), child: 'paragraph $index'),
            ],
          ),
        ),
      ),
    );
    final root = selectionRoots(tester).single;

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.down(_at(tester, 2, 0.2));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(_at(tester, 2, 0.6));
    await tester.pump(const Duration(milliseconds: 16));
    final within = participantRange(tester, _paragraph(2));
    expect(within, isNotNull, reason: '先在第 3 段内选中一部分');
    expect(participantRange(tester, _paragraph(3)), isNull);

    final before = root.debugRangeNotifyCount;
    await gesture.moveTo(_at(tester, 3, 0.5));
    await tester.pump(const Duration(milliseconds: 16));

    expect(root.debugRangeNotifyCount - before, 2, reason: '只有第 3、4 段的范围变化');
    final third = participantRange(tester, _paragraph(2))!;
    expect(third.start, within!.start);
    expect(third.end, 'paragraph 2'.length);
    final fourth = participantRange(tester, _paragraph(3))!;
    expect(fourth.start, 0);
    expect(fourth.end, inExclusiveRange(0, 'paragraph 3'.length));
    for (final index in [0, 1, 4]) {
      expect(participantRange(tester, _paragraph(index)), isNull, reason: '第 ${index + 1} 段不在选区内');
    }

    await gesture.up();
    await tester.pump();
  });

  testWidgets('多行文本相邻行的高亮上下无缝相接', (tester) async {
    const key = Key('multi-line');
    final controller = ElSelectionController();
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: const ElView(key: key, child: 'first\nsecond\nthird', style: ElStyle(lineHeight: 2)),
        ),
      ),
    );

    controller.selectAll();
    await tester.pumpAndSettle();

    final participant = selectionParticipantOf(tester.renderObject<ElRenderView>(find.byKey(key)))!;
    final range = participant.currentSelectionRange;
    expect(range, const TextRange(start: 0, end: 'first\nsecond\nthird'.length));
    final bands = <double, double>{};
    for (final rect in participant.adjustedSelectionPaintRectsForRange(range!)) {
      final bottom = bands[rect.top];
      bands[rect.top] = bottom == null || rect.bottom > bottom ? rect.bottom : bottom;
    }
    final tops = bands.keys.toList()..sort();
    expect(tops, hasLength(3), reason: '三行各一条色带');
    for (var index = 0; index + 1 < tops.length; index++) {
      expect(tops[index + 1], moreOrLessEquals(bands[tops[index]]!, epsilon: 0.01), reason: '第 ${index + 1} 行与下一行之间无缝');
    }
  });

  testWidgets('选区颜色继承祖先 ElView 的 selection', (tester) async {
    const key = Key('inherited');
    const background = Color(0xFF2468AC);
    const foreground = Color(0xFFFDB975);
    final controller = ElSelectionController();
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: const ElView(
            style: ElStyle(
              onSelection: ElStyle(bgColor: background, color: foreground),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [ElView(key: key, child: 'inherited color')],
            ),
          ),
        ),
      ),
    );

    controller.selectAll();
    await tester.pumpAndSettle();

    final render = tester.renderObject<ElRenderView>(find.byKey(key));
    final participant = selectionParticipantOf(render)!;
    expect(participant.currentSelectionRange, isNotNull);
    expect(participant.effectiveSelectionBgColor, background);
    expect(participant.effectiveSelectionTextColor, foreground);
    expect(render, paints..rect(color: background), reason: '高亮按继承的背景色绘制');
  });
}
