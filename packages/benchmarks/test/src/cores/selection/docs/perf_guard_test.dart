import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/core.dart' show RenderSelectionView, selectionParticipantOf;

/// 文档选区性能护栏：
///
/// - 长文拖选跳转时只在树下降的分支内查找，相邻移动只读取附近几个子盒
/// - 纯滚动不改变选区，不重新拼接选中文本
/// - 布局变化但选区不变时，不向任何成员重新下发范围

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Div(
    style: Style(alignment: Alignment.topLeft),
    child: child,
  ),
);

Finder _paragraph(int index) => find.byKey(ValueKey('p$index'));

/// 段落 [index] 内水平比例 [fraction] 处、垂直居中的全局坐标。
Offset _at(WidgetTester tester, int index, double fraction) {
  final rect = tester.getRect(_paragraph(index));
  return Offset(rect.left + rect.width * fraction, rect.center.dy);
}

List<Widget> _paragraphs(int count, {String prefix = 'paragraph'}) => [
  for (var index = 0; index < count; index++) Div(key: ValueKey('p$index'), child: '$prefix $index'),
];

void main() {
  // 每个段落都是带 key 的文本 Div，直接读取对应渲染对象，避免额外遍历参与者。
  TextRange? paragraphRange(WidgetTester tester, int index) =>
      selectionParticipantOf(tester.renderObject<RenderDiv>(_paragraph(index)))?.currentSelectionRange;

  // 分帧经过中点，确保选区先开始拖动再到达终点。
  Future<void> mouseDrag(WidgetTester tester, Offset from, Offset to) async {
    const frame = Duration(milliseconds: 16);
    final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await tester.pump(frame);
    await mouse.moveTo(Offset.lerp(from, to, 0.5)!);
    await tester.pump(frame);
    await mouse.moveTo(to);
    await tester.pump(frame);
    await mouse.up();
    await tester.pump(frame);
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('一千段长文拖选时跳转和相邻移动的取点访问量都有界', (tester) async {
    await tester.pumpWidget(
      _app(
        Div(
          style: Style(width: 400, height: 600),
          child: DocsSelection(
            child: Scroll(
              children: [Column(crossAxisAlignment: CrossAxisAlignment.start, children: _paragraphs(1000))],
            ),
          ),
        ),
      ),
    );
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().single;

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.down(_at(tester, 3, 0.2));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(_at(tester, 5, 0.5));
    await tester.pump(const Duration(milliseconds: 16));

    final before = root.debugResolveVisitCount;
    await gesture.moveTo(_at(tester, 10, 0.5));
    await tester.pump(const Duration(milliseconds: 16));
    final visits = root.debugResolveVisitCount - before;

    expect(paragraphRange(tester, 10), isNotNull, reason: '焦点已移到第 11 段');
    expect(visits, greaterThan(0));
    expect(visits, lessThan(32), reason: '跳转访问了 $visits 个子盒，应保持二分查找');

    for (final (index, fraction) in [(10, 0.6), (10, 0.7), (11, 0.4), (12, 0.3), (11, 0.5), (10, 0.35)]) {
      final before = root.debugResolveVisitCount;
      await gesture.moveTo(_at(tester, index, fraction));
      await tester.pump(const Duration(milliseconds: 16));

      expect(paragraphRange(tester, index), isNotNull, reason: '焦点已经移到第 ${index + 1} 段');
      expect(paragraphRange(tester, index + 1), isNull, reason: '向前移动后撤回后续段落的选区');
      expect(root.debugResolveVisitCount - before, inInclusiveRange(1, 3), reason: '相邻移动只需读取落点附近的子盒');
    }

    await gesture.up();
    await tester.pump();
  });

  testWidgets('纯滚动不重新拼接选中文本', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final changes = <String?>[];
    await tester.pumpWidget(
      _app(
        Div(
          style: Style(width: 400, height: 300),
          child: DocsSelection(
            onSelectionChanged: changes.add,
            child: Scroll(
              controller: scroll,
              children: [Column(crossAxisAlignment: CrossAxisAlignment.start, children: _paragraphs(100))],
            ),
          ),
        ),
      ),
    );
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().single;

    await mouseDrag(tester, _at(tester, 1, 0.1), _at(tester, 2, 0.8));
    await tester.pumpAndSettle();
    expect(changes, isNotEmpty);
    final selected = changes.last;
    expect(selected, isNotNull);
    final aggregations = root.debugTextAggregationCount;
    final calls = changes.length;

    for (var step = 1; step <= 5; step++) {
      scroll.jumpTo(step * 40.0);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(root.debugTextAggregationCount, aggregations, reason: '滚动不改变选区，不应重新拼接文本');
    expect(changes, hasLength(calls));
    expect(paragraphRange(tester, 1), isNotNull, reason: '选区仍保留');
  });

  testWidgets('布局变化但选区不变时不下发范围', (tester) async {
    Widget build(double width, {bool appended = false}) => _app(
      Div(
        style: Style(width: width),
        child: DocsSelection(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ..._paragraphs(5, prefix: 'paragraph number'),
              if (appended) const Div(child: 'appended paragraph'),
            ],
          ),
        ),
      ),
    );

    await tester.pumpWidget(build(400));
    final root = tester.allRenderObjects.whereType<RenderSelectionView>().single;
    await mouseDrag(tester, _at(tester, 1, 0.2), _at(tester, 3, 0.5));
    await tester.pumpAndSettle();
    final ranges = [for (var index = 0; index < 5; index++) paragraphRange(tester, index)];
    expect(ranges[1], isNotNull);
    expect(ranges[3], isNotNull);
    final before = root.debugRangeNotifyCount;

    await tester.pumpWidget(build(300));
    await tester.pumpAndSettle();
    await tester.pumpWidget(build(300, appended: true));
    await tester.pumpAndSettle();

    expect(root.debugRangeNotifyCount, before, reason: '布局与成员增减都没有改变任何成员的范围');
    expect([for (var index = 0; index < 5; index++) paragraphRange(tester, index)], ranges);
  });
}
