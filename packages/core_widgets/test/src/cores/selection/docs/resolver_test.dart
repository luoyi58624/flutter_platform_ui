import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/selection.dart';

/// 文档拖选合同：鼠标在正文和空白中均按当前几何取点，横坐标继续更新。
///
/// - 空白按距离投影到相邻行，不吸到整段边界
/// - 行内轴最近：同一行带内的横向空隙取横向最近的块；行尾右侧空白归该行行尾
/// - Stack 取最近分支：指针在全部子盒之外时选几何上最近的分支
///
/// 字体为测试默认等宽字体，字号 20、行高 1：每个字 20×20。

const _style = Style(fontSize: 20, lineHeight: 1);

Widget _app(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Div(
    style: Style(alignment: Alignment.topLeft),
    child: child,
  ),
);

Widget _text(Key key, String text, {Style style = _style}) => Div(key: key, style: style, child: text);

Widget _column(List<Widget> children) =>
    Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children);

Finder _k(Key key) => find.byKey(key);

const _a = Key('a');
const _b = Key('b');

void main() {
  testWidgets('两段之间的垂直空隙：按距离选行并按横坐标更新范围', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: _column([_text(_a, 'alpha one'), const Div(style: Style(height: 40)), _text(_b, 'bravo two')]),
        ),
      ),
    );
    final a = tester.getRect(_k(_a));
    final b = tester.getRect(_k(_b));
    expect(b.top - a.bottom, 40);

    for (final y in [a.bottom + 5, a.bottom + 15, b.top - 15, b.top - 5]) {
      final x = caretPoint(tester, _k(_a), 3).dx;
      await mouseDrag(tester, textStart(tester, _k(_a)), Offset(x, y));
      final above = y < a.bottom + 20;
      expect(controller.text, above ? 'alp' : 'alpha one\nbra', reason: '空隙 y=$y');
      expect(participantRange(tester, _k(above ? _a : _b)), const TextRange(start: 0, end: 3));
    }
  });

  testWidgets('块的下外边距与 Flex 间距不同，靠近上段也投影到下一段', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    final first = _text(_a, 'ABC', style: _style.copyWith(margin: const EdgeInsets.only(bottom: 40)));
    await tester.pumpWidget(_app(SelectionArea(controller: controller, child: _column([first, _text(_b, 'DEF')]))));
    final top = tester.getTopLeft(_k(_a));
    final end = caretPoint(tester, _k(_b), 1);
    await mouseDrag(tester, top + const Offset(1, 10), Offset(end.dx, top.dy + 23));
    expect(controller.text, 'ABC\nD');
  });

  testWidgets('指针越出首末块时沿用原行带，横向移动仍改变范围', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Div(
          style: Style(width: 400, height: 200),
          child: SelectionArea(
            controller: controller,
            child: Div(
              style: Style(padding: const EdgeInsets.symmetric(vertical: 60)),
              child: Div(
                style: Style(alignment: Alignment.topLeft),
                child: _column([_text(_a, 'alpha one'), _text(_b, 'bravo two')]),
              ),
            ),
          ),
        ),
      ),
    );
    final a = tester.getRect(_k(_a));
    final b = tester.getRect(_k(_b));

    // 从首块第 4 个插入点向上拖到首块上方（横坐标在第 5 个字处）。
    await mouseDrag(tester, caretPoint(tester, _k(_a), 4), Offset(a.left + 100, a.top - 30));
    expect(controller.text, 'a');
    expect(participantRange(tester, _k(_a)), const TextRange(start: 4, end: 5));

    // 从末块第 4 个插入点向下拖到末块下方（横坐标在第 3 个字处）。
    await mouseDrag(tester, caretPoint(tester, _k(_b), 4), Offset(b.left + 60, b.bottom + 30));
    expect(controller.text, 'v');
    expect(participantRange(tester, _k(_b)), const TextRange(start: 3, end: 4));
    expect(participantRange(tester, _k(_a)), isNull);
  });

  group('两栏布局', () {
    const l1 = Key('l1');
    const l2 = Key('l2');
    const r1 = Key('r1');
    const r2 = Key('r2');
    const r3 = Key('r3');
    const r4 = Key('r4');

    Widget twoColumns(SelectionController controller) => _app(
      SelectionArea(
        controller: controller,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Div(style: Style(width: 200), child: _column([_text(l1, 'left one'), _text(l2, 'left two')])),
            Div(
              style: Style(width: 200),
              child: _column([
                _text(r1, 'right one'),
                _text(r2, 'right two'),
                _text(r3, 'right six'),
                _text(r4, 'right ten'),
              ]),
            ),
          ],
        ),
      ),
    );

    testWidgets('从左栏中部向下拖到左栏下方空白：按左栏活动行横坐标更新，右栏无选区', (tester) async {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(twoColumns(controller));
      final left = tester.getRect(_k(l2));
      final right = tester.getRect(_k(r4));
      // 左栏下方的空白：与右栏第 4 行同一高度，但横坐标在左栏范围内。
      final blank = Offset(left.left + 60, right.center.dy);
      expect(blank.dy, greaterThan(left.bottom));

      await mouseDrag(tester, caretPoint(tester, _k(l1), 3), blank);
      expect(controller.text, 't one\nlef');
      expect(participantRange(tester, _k(l2)), const TextRange(start: 0, end: 3));
      for (final key in [r1, r2, r3, r4]) {
        expect(participantRange(tester, _k(key)), isNull, reason: '右栏 $key 不应被选中');
      }
    });

    testWidgets('从左栏中部拖到右栏中部：左栏起点之后全部 + 右栏开头到落点', (tester) async {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(twoColumns(controller));
      await mouseDrag(tester, caretPoint(tester, _k(l1), 3), caretPoint(tester, _k(r2), 4));
      expect(controller.text, 't one\nleft two\nright one\nrigh');
      expect(participantRange(tester, _k(r2)), const TextRange(start: 0, end: 4));
      expect(participantRange(tester, _k(r3)), isNull);
    });
  });

  testWidgets('卡片网格：指针落在卡片 padding 内解析到该卡片的最近行，不吸回上方横跨整页的标题', (tester) async {
    const title = Key('title');
    const card1 = Key('card1');
    const card2 = Key('card2');
    const c1l1 = Key('c1l1');
    const c1l2 = Key('c1l2');
    const c2l1 = Key('c2l1');
    const c2l2 = Key('c2l2');
    Widget card(Key key, Key first, String a, Key second, String b) => Div(
      key: key,
      style: const Style(padding: EdgeInsets.all(16)),
      child: _column([_text(first, a), _text(second, b)]),
    );
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: _column([
            _text(title, 'page title', style: const Style(fontSize: 20, lineHeight: 1, width: 460)),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                card(card1, c1l1, 'card one', c1l2, 'card more'),
                const Div(style: Style(width: 20)),
                card(card2, c2l1, 'card two', c2l2, 'card last'),
              ],
            ),
          ]),
        ),
      ),
    );
    final second = tester.getRect(_k(card2));
    expect(second.top, tester.getRect(_k(title)).bottom, reason: '卡片紧贴标题，顶部 padding 正好在标题下方');

    // 从第二张卡片末尾反向拖到它左上角的 padding：解析到该卡片首行起点。
    // 若按全局块轴 floor 吸回标题，选区会把第一张卡片也包含进来。
    await mouseDrag(tester, caretPoint(tester, _k(c2l2), 9, after: true), second.topLeft + const Offset(4, 4));
    expect(controller.text, 'card two\ncard last');
    expect(participantRange(tester, _k(title)), isNull);
    expect(participantRange(tester, _k(c1l2)), isNull);

    // 从标题起点拖到第一张卡片首行右侧的 padding：解析到该行行尾，而不是停在标题。
    final first = tester.getRect(_k(card1));
    final firstLine = tester.getRect(_k(c1l1));
    await mouseDrag(tester, textStart(tester, _k(title)), Offset(first.right - 4, firstLine.center.dy));
    expect(controller.text, 'page title\ncard one');
    expect(participantRange(tester, _k(c1l2)), isNull);
  });

  testWidgets('同一行两个行内块之间的横向间隙：取横向最近的块', (tester) async {
    const head = Key('head');
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: _column([
            _text(head, 'head'),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _text(_a, 'aa11\naa22'),
                const Div(style: Style(width: 80)),
                _text(_b, 'bb11\nbb22'),
              ],
            ),
          ]),
        ),
      ),
    );
    final a = tester.getRect(_k(_a));
    final b = tester.getRect(_k(_b));
    expect(b.left - a.right, 80);

    // 靠近左块（第一行高度）：解析到左块第一行行尾。
    await mouseDrag(tester, textStart(tester, _k(head)), Offset(a.right + 15, a.top + 10));
    expect(controller.text, 'head\naa11');
    expect(participantRange(tester, _k(_b)), isNull);

    // 靠近右块（第二行高度）：解析到右块第二行行首，即插入点 5。
    await mouseDrag(tester, textStart(tester, _k(head)), Offset(b.left - 15, b.top + 30));
    expect(controller.text, 'head\naa11\naa22\nbb11\n');
    expect(participantRange(tester, _k(_b)), const TextRange(start: 0, end: 5));
  });

  testWidgets('不同高度的行内块共边时，按行带与包含关系取点', (tester) async {
    await tester.pumpWidget(
      _app(
        SelectionArea(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _text(_a, 'aa11\naa22'),
              _text(_b, 'bb'),
              for (var index = 0; index < 3; index++) _text(ValueKey(index), 'cc'),
            ],
          ),
        ),
      ),
    );
    final resolver = selectionRoots(tester).single.resolver;
    final left = tester.getRect(_k(_a));
    final right = tester.getRect(_k(_b));
    expect(left.right, right.left);
    final aboveRight = Offset(right.left, left.top + 10);
    final insideRight = right.centerLeft;

    for (final origin in [right.center, Offset(left.center.dx, aboveRight.dy)]) {
      resolver.resolve(origin);
      final leftEnd = resolver.resolve(aboveRight)!;
      expect(leftEnd.participant.box, same(tester.renderObject(_k(_a))));
      expect(leftEnd.offset, 4);
      expect(resolver.resolve(insideRight)?.participant.box, same(tester.renderObject(_k(_b))));
    }
  });

  testWidgets('Stack：指针在全部子盒之外时选最近分支，不退回起手所在的正文分支', (tester) async {
    const body = Key('body');
    const note = Key('note');
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: Div(
            style: Style(width: 400, height: 200),
            child: Stack(
              children: [
                Positioned(left: 40, top: 0, child: _text(body, 'body text')),
                Positioned(left: 200, top: 120, child: _text(note, 'side note')),
              ],
            ),
          ),
        ),
      ),
    );
    final noteRect = tester.getRect(_k(note));
    // 右侧旁注之外 10px：离旁注最近，离正文很远。
    final outside = Offset(noteRect.right + 10, noteRect.center.dy);
    expect(tester.getRect(_k(body)).contains(outside), isFalse);
    expect(noteRect.contains(outside), isFalse);

    await mouseDrag(tester, textStart(tester, _k(body)), outside);
    expect(controller.text, 'body text\nside note');
    expect(participantRange(tester, _k(note)), const TextRange(start: 0, end: 9));

    // 反向：从旁注插入点 5 拖到正文左侧之外（同样不在任何子盒内），取正文分支的行首。
    final bodyRect = tester.getRect(_k(body));
    final leftOfBody = Offset(bodyRect.left - 20, bodyRect.center.dy);
    expect(bodyRect.contains(leftOfBody), isFalse);
    await mouseDrag(tester, caretPoint(tester, _k(note), 5), leftOfBody);
    expect(controller.text, 'body text\nside ');
    expect(participantRange(tester, _k(body)), const TextRange(start: 0, end: 9));
    expect(participantRange(tester, _k(note)), const TextRange(start: 0, end: 5));
  });

  testWidgets('Stack 重叠处始终解析到绘制最上层的分支', (tester) async {
    await tester.pumpWidget(
      _app(
        SelectionArea(
          child: Div(
            style: Style(width: 300, height: 100),
            child: Stack(
              children: [
                Positioned(left: 0, top: 0, child: _text(_a, 'lower')),
                Positioned(left: 60, top: 0, child: _text(_b, 'upper cover')),
              ],
            ),
          ),
        ),
      ),
    );
    final resolver = selectionRoots(tester).single.resolver;
    final lower = tester.getRect(_k(_a));
    final upper = tester.getRect(_k(_b));
    final overlap = lower.intersect(upper).center;

    for (final (key, origin) in [(_a, lower.center), (_b, upper.center)]) {
      expect(resolver.resolve(origin)?.participant.box, same(tester.renderObject(_k(key))));
      expect(resolver.resolve(overlap)?.participant.box, same(tester.renderObject(_k(_b))));
    }
  });

  testWidgets('行尾右侧空白（同一行带内）解析到该行行尾，不是下一行开头', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: _text(_a, 'short\nsecond line', style: const Style(fontSize: 20, lineHeight: 1, width: 300)),
        ),
      ),
    );
    final rect = tester.getRect(_k(_a));
    final blank = Offset(rect.left + 250, rect.top + 10);

    await mouseDrag(tester, caretPoint(tester, _k(_a), 0), blank);
    expect(controller.text, 'short', reason: '行尾是插入点 5；若解析成下一行开头（插入点 6）会多出换行符');

    await mouseDrag(tester, caretPoint(tester, _k(_a), 11, line: 1, after: true), blank);
    expect(controller.text, '\nsecond line');
    expect(participantRange(tester, _k(_a)), const TextRange(start: 5, end: 17));
  });

  testWidgets('混排 RTL 片段外缘与相邻正文共用插入点，内部仍按反向文字顺序取点', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(SelectionArea(controller: controller, child: _text(_a, 'ABC אבג DEF'))));
    final first = textStart(tester, _k(_a));
    for (final (x, text) in [(82, 'ABC '), (98, 'ABC אב'), (122, 'ABC א'), (138, 'ABC אבג')]) {
      await mouseDrag(tester, first, first + Offset(x - 1, 0));
      expect(controller.text, text);
    }
  });

  testWidgets('RTL 段落：视觉行尾一侧的空白解析到逻辑末尾', (tester) async {
    const text = 'אבג דהו';
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: _text(
            _a,
            text,
            style: const Style(
              fontSize: 20,
              lineHeight: 1,
              width: 300,
              direction: TextDirection.rtl,
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ),
    );
    final rect = tester.getRect(_k(_a));
    // RTL 逻辑起点在最右侧；文字右对齐后左侧大片空白就是视觉行尾。
    final logicalStart = rect.centerRight - const Offset(1, 0);
    final visualEnd = Offset(rect.left + 20, rect.center.dy);

    await mouseDrag(tester, logicalStart, visualEnd);
    expect(controller.text, text);
    expect(participantRange(tester, _k(_a)), const TextRange(start: 0, end: 7));

    await mouseDrag(tester, visualEnd, logicalStart);
    expect(controller.text, text, reason: '反向起手于视觉行尾空白同样解析到逻辑末尾');
  });

  testWidgets('同一段间空白点与拖动路径无关，中点归下段', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SelectionArea(
          controller: controller,
          child: _column([
            _text(_a, 'alpha one'),
            const Div(style: Style(height: 40)),
            _text(_b, 'bravo two'),
            for (var index = 0; index < 3; index++) _text(ValueKey(index), 'line $index'),
          ]),
        ),
      ),
    );
    final a = tester.getRect(_k(_a));
    final blank = Offset(caretPoint(tester, _k(_a), 3).dx, a.bottom + 20);
    final anchor = caretPoint(tester, _k(_a), 2);

    for (final via in <Offset?>[null, Offset(blank.dx, a.top - 10), caretPoint(tester, _k(_b), 6)]) {
      await mouseDragPath(tester, [anchor, ?via, blank]);
      expect(controller.text, 'pha one\nbra', reason: '途经 $via');
      expect(participantRange(tester, _k(_b)), const TextRange(start: 0, end: 3));
    }
  });

  testWidgets('同一指针位置在滚动、重新布局和重排后按当前几何解析', (tester) async {
    final scroll = GlobalKey<ScrollState>();
    Widget build(List<int> order, double spacing) => _app(
      Div(
        style: Style(width: 300, height: 120),
        child: SelectionArea(
          child: Scroll(
            key: scroll,
            children: [
              Column(
                spacing: spacing,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final index in order) _text(ValueKey(index), 'line $index')],
              ),
            ],
          ),
        ),
      ),
    );

    const order = [0, 1, 2, 3, 4, 5];
    await tester.pumpWidget(build(order, 20));
    final resolver = selectionRoots(tester).single.resolver;
    final point = tester.getCenter(_k(const ValueKey(1)));

    void expectHit(int index, {int? offset}) {
      final hit = resolver.resolve(point)!;
      expect(hit.participant.box, same(tester.renderObject(_k(ValueKey(index)))));
      if (offset != null) expect(hit.offset, offset);
    }

    expectHit(1);
    scroll.currentState!.jumpTo(40);
    await tester.pump();
    expectHit(2);

    // 行距变大后，同一屏幕点位于第二段与第三段之间，归第二段末尾。
    await tester.pumpWidget(build(order, 40));
    expectHit(1, offset: 6);

    await tester.pumpWidget(build([0, 4, 2, 3, 1, 5], 40));
    expect(selectionRoots(tester).single.resolver, same(resolver));
    expectHit(4, offset: 6);
  });

  testWidgets('Transform.scale(2) 下命中与偏移正确', (tester) async {
    const style = Style(fontSize: 10, lineHeight: 1);
    final controller = SelectionController();
    addTearDown(controller.dispose);
    // 整页缩放：Transform 在文档根外面，根与内容一起放大。
    await tester.pumpWidget(
      _app(
        Div(
          style: Style(transform: Transform.scale(2), transformOrigin: Alignment.topLeft),
          child: SelectionArea(
            controller: controller,
            child: _column([_text(_a, 'alpha one', style: style), _text(_b, 'bravo two', style: style)]),
          ),
        ),
      ),
    );
    // 屏幕上每个字 20×20。
    expect(tester.getRect(_k(_a)).size, const Size(180, 20));

    await mouseDrag(tester, caretPoint(tester, _k(_a), 2), caretPoint(tester, _k(_b), 4));
    expect(controller.text, 'pha one\nbrav');
    expect(participantRange(tester, _k(_a)), const TextRange(start: 2, end: 9));
    expect(participantRange(tester, _k(_b)), const TextRange(start: 0, end: 4));

    await mouseClick(tester, glyphCenter(tester, _k(_b), 7), count: 2);
    expect(controller.text, 'two');
  });
}
