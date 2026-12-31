import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart' show mouseClick;

void main() {
  const inline = Div(style: .new(fontSize: 12), child: 'CD');
  const first = Div(
    child: [
      'ab',
      WidgetSpan(child: inline),
      'ef',
    ],
  );
  const next = Div(child: 'gh');
  Widget host(SelectionController controller, List<Widget> children) => ElTestApp(
    home: Center(
      child: Div(
        style: const .new(
          width: 420,
          fontFamily: 'Ahem',
          fontSize: 24,
          onSelection: .new(bgColor: .new(0x773367d1), color: .new(0xffffffff)),
        ),
        child: SelectionArea(
          controller: controller,
          child: Column(mainAxisSize: .min, crossAxisAlignment: .start, spacing: 20, children: children),
        ),
      ),
    ),
  );

  SelectionParticipant member(WidgetTester tester, Widget widget) =>
      selectionParticipantOf(tester.renderObject<RenderDiv>(find.byWidget(widget)))!;

  testWidgets('WidgetSpan 行内选满、跨段、退回时子文字始终只绘制一次且不拆段', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(controller, [first, next]));
    final outer = member(tester, first);
    final inner = member(tester, inline);
    final row = tester.getRect(find.byWidget(first));
    final below = tester.getRect(find.byWidget(next));
    final child = tester.getRect(find.byWidget(inline));
    expect(child.height, lessThan(row.height));
    final mouse = await tester.startGesture(row.centerLeft + const Offset(1, 0), kind: .mouse);
    addTearDown(mouse.removePointer);
    await tester.pump();
    for (final cross in [false, true, false]) {
      await mouse.moveTo((cross ? below : row).centerRight + const Offset(4, 0));
      await tester.pump();
      expect(inner.currentSelectionRange, const TextRange(start: 0, end: 2));
      expect(controller.text, cross ? 'abCDef\ngh' : 'abCDef');
      expect(outer.selectionIncludesTrailingBreak, cross);
      expect(inner.selectionIncludesTrailingBreak, isFalse);
      final rects = outer.adjustedSelectionPaintRectsForRange(outer.currentSelectionRange!);
      expect(rects.any((rect) => rect.shift(row.topLeft).overlaps(child)), isFalse);
      final band = inner.adjustedSelectionPaintRectsForRange(inner.currentSelectionRange!).single.shift(child.topLeft);
      expect(band.top, row.top);
      expect(band.bottom, row.bottom);
    }
    await mouse.up();
  });

  testWidgets('端点能落在 WidgetSpan 文字内部，向左右拖选都按占位位置拼接', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(controller, [first]));
    final row = tester.getRect(find.byWidget(first));
    final mouse = await tester.startGesture(tester.getCenter(find.byWidget(inline)), kind: .mouse);
    addTearDown(mouse.removePointer);
    await tester.pump();
    await mouse.moveTo(row.centerRight - const Offset(1, 0));
    await tester.pump();
    expect(controller.text, 'Def');
    await mouse.moveTo(row.centerLeft + const Offset(1, 0));
    await tester.pump();
    expect(controller.text, 'abC');
    await mouse.up();
  });

  testWidgets('双击在整段分词，三击从行内子项扩展到硬换行，不含下段首字', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const sub = Div(
      style: .new(fontSize: 12, transform: .translateY(3)),
      child: '2',
    );
    const formula = Div(
      child: [
        'first\nH',
        WidgetSpan(child: sub),
        'O end',
      ],
    );
    await tester.pumpWidget(host(controller, [formula, next]));
    final digit = tester.getCenter(find.byWidget(sub));
    final row = tester.getRect(find.byWidget(formula));
    for (final x in [row.left + 10, digit.dx, digit.dx + 16]) {
      await mouseClick(tester, Offset(x, digit.dy), count: 2);
      expect(controller.text, 'H2O');
    }
    await mouseClick(tester, digit, count: 3);
    expect(controller.text, 'H2O end\n');
    expect(member(tester, next).currentSelectionRange, isNull);
  });

  testWidgets('Windows 双击行内单词带上父段的空格，不跨过硬换行', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const word = Div(child: 'Ctrl');
    const line = Div(
      child: [
        '按 ',
        WidgetSpan(child: word),
        '  \nC',
      ],
    );
    await tester.pumpWidget(host(controller, [line]));
    await mouseClick(tester, tester.getCenter(find.byWidget(word)), count: 2);
    expect(controller.text, 'Ctrl  ');
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('禁选的占位不复制，也不由父段补色；正文中的零宽字符原样保留', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const disabled = Div(
      style: .new(userSelect: .none),
      child: 'CD',
    );
    const paragraph = Div(
      child: [
        'a\u200bb',
        WidgetSpan(child: disabled),
        'e\u2060f',
      ],
    );
    await tester.pumpWidget(host(controller, [paragraph]));
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'a\u200bbe\u2060f');
    final outer = member(tester, paragraph);
    final child = tester.getRect(find.byWidget(disabled)).shift(-tester.getTopLeft(find.byWidget(paragraph)));
    expect(outer.adjustedSelectionPaintRectsForRange(outer.currentSelectionRange!).any(child.overlaps), isFalse);
  });

  testWidgets('全选多个和嵌套的 WidgetSpan 时保留父段尾文，真实占位不与图标混淆', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const nested = Div(
      child: [
        'x',
        WidgetSpan(child: inline),
        'y',
      ],
    );
    const paragraph = Div(
      child: [
        'a',
        IconData(0x10001),
        WidgetSpan(child: SizedBox.square(dimension: 8)),
        WidgetSpan(
          child: Padding(padding: .all(1), child: nested),
        ),
        'b',
        WidgetSpan(child: next),
        'c',
      ],
    );
    await tester.pumpWidget(host(controller, [paragraph]));
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'axCDybghc');
    expect(member(tester, paragraph).selectionIncludesTrailingBreak, isFalse);
    expect(member(tester, nested).selectionIncludesTrailingBreak, isFalse);
  });

  testWidgets('内层 SelectionArea 全选只含该子树，外层全选保留占位前后的正文', (tester) async {
    final outer = SelectionController();
    final inner = SelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    final paragraph = Div(
      child: [
        'A',
        WidgetSpan(
          child: SelectionArea(controller: inner, child: first),
        ),
        'Z',
      ],
    );
    await tester.pumpWidget(host(outer, [paragraph]));
    inner.selectAll();
    await tester.pump();
    expect(inner.text, 'abCDef');
    expect(outer.text, inner.text);
    outer.selectAll();
    await tester.pump();
    expect(inner.text, 'abCDef');
    expect(outer.text, 'AabCDefZ');
  });

  testWidgets('双击 userSelect.all 内的行内子项也选到父段落末尾', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(controller, [
        const Div(
          style: .new(userSelect: .all),
          child: first,
        ),
        next,
      ]),
    );
    await mouseClick(tester, tester.getCenter(find.byWidget(inline)), count: 2);
    expect(controller.text, 'abCDef');
  });

  testWidgets('更新前导文字后沿用子节点，选区按新的 UTF-16 占位偏移计算', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const slot = WidgetSpan(child: inline);
    Widget scene(String prefix) => host(controller, [
      Div(child: [prefix, slot, 'z']),
    ]);
    await tester.pumpWidget(scene('a'));
    final child = member(tester, inline);
    await tester.pumpWidget(scene('abcd'));
    expect(member(tester, inline), same(child));
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'abcdCDz');
  });

  testWidgets('被省略的 WidgetSpan 不在父段落原点抢占选区命中', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const paragraph = Div(
      style: .new(width: 96, maxLines: 1, textOverflow: .ellipsis),
      child: [
        'abcdefgh',
        WidgetSpan(child: inline),
      ],
    );
    await tester.pumpWidget(host(controller, [paragraph]));
    final document = tester.allRenderObjects.whereType<RenderSelectionView>().single;
    final hit = document.resolver.resolve(tester.getTopLeft(find.byWidget(paragraph)) + const Offset(4, 4));
    expect(hit?.participant, same(member(tester, paragraph)));
  });
}
