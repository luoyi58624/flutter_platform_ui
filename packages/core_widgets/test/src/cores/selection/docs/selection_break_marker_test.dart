import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';

const _capture = Key('capture');
const _first = Key('first');
const _second = Key('second');
const _white = Color(0xffffffff);
const _blue = Color(0xff3367d1);

Widget _host({String text = 'aa', TextDirection direction = TextDirection.ltr, bool second = false}) => ElTestApp(
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: RepaintBoundary(
      key: _capture,
      child: Div(
        style: Style(bgColor: _white),
        child: Div(
          style: Style(width: 260, height: 180),
          child: Div(
            style: Style(padding: const EdgeInsets.all(24)),
            child: SelectionArea(
              child: Div(
                style: Style(
                  direction: direction,
                  fontFamily: 'Ahem',
                  fontSize: 20,
                  lineHeight: 1.5,
                  color: const Color(0x00000000),
                  onSelection: const Style(bgColor: _blue),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Div(key: _first, child: text),
                    if (second) const Div(key: _second, child: 'bb'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

SelectionParticipant _member(WidgetTester tester, Key key) =>
    selectionParticipantOf(tester.renderObject<RenderDiv>(find.byKey(key)))!;

void _select(WidgetTester tester, int from, int to, {Key end = _first}) {
  final document = tester.allRenderObjects.whereType<RenderSelectionView>().single.document;
  document.setEdges(
    document.endpointOf(_member(tester, _first), from)!,
    document.endpointOf(_member(tester, end), to)!,
  );
}

List<Rect> _rects(SelectionParticipant member) =>
    member.adjustedSelectionPaintRectsForRange(member.currentSelectionRange!);

Future<Color> _pixel(WidgetTester tester, SelectionParticipant member, Offset local) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_capture));
  final point = MatrixUtils.transformPoint(member.box.getTransformTo(boundary), local);
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final index = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      return Color.fromARGB(
        bytes.getUint8(index + 3),
        bytes.getUint8(index),
        bytes.getUint8(index + 1),
        bytes.getUint8(index + 2),
      );
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('跨段选区补一个空格宽的标记，收回后清除：$direction', (tester) async {
      final text = direction == TextDirection.ltr ? 'aa' : 'אב';
      await tester.pumpWidget(_host(text: text, direction: direction, second: true));
      final member = _member(tester, _first);
      final size = member.size;
      final caret = member.selectionCaretGeometryAt(text.length)!;
      final marker = caret.position + Offset(direction == TextDirection.ltr ? 10 : -10, caret.lineHeight / 2);
      _select(tester, 0, text.length);
      await tester.pump();
      expect(await _pixel(tester, member, marker), _white, reason: '只选到当前段末尾，没有跨段换行');

      _select(tester, 0, 0, end: _second);
      await tester.pump();
      expect(await _pixel(tester, member, marker), _blue, reason: '只跨过段落边界、尚未选中下一段字符，也要使原范围重绘');
      final document = tester.allRenderObjects.whereType<RenderSelectionView>().single.document;
      expect(document.selectedText(), '$text\n');
      _select(tester, text.length, 0, end: _second);
      await tester.pump();
      expect(document.selectedText(), '\n');
      expect(await _pixel(tester, member, marker), _blue);
      _select(tester, text.length, 1, end: _second);
      expect(document.selectedText(), '\nb');

      _select(tester, 0, 1, end: _second);
      await tester.pump();
      final band = _rects(member).reduce((a, b) => a.expandToInclude(b));
      expect(
        direction == TextDirection.ltr ? band.right - caret.position.dx : caret.position.dx - band.left,
        closeTo(20, .01),
        reason: 'Ahem 20 字号的换行标记应为一个空格宽',
      );
      expect(await _pixel(tester, member, marker), _blue, reason: '自然宽度节点外也能看到新增色块');
      expect(member.currentSelectionRange, TextRange(start: 0, end: text.length));
      expect(member.size, size);
      expect(document.selectedText(), '$text\nb', reason: '复制不能增加显示用的空格');

      // 本段的真实范围不变，仅段落换行退出选区，也必须使缓存与绘制一起更新。
      _select(tester, 0, text.length);
      await tester.pump();
      expect(await _pixel(tester, member, marker), _white);
    });
  }

  testWidgets('仅选显式换行也绘制窄色块，空行可见，末行不无条件加宽', (tester) async {
    await tester.pumpWidget(_host(text: 'aa\n\nbb'));
    final member = _member(tester, _first);
    _select(tester, 2, 4);
    await tester.pump();
    final markers = _rects(member);
    expect(markers, hasLength(2));
    for (final rect in markers) {
      expect(rect.width, closeTo(20, .01));
      expect(await _pixel(tester, member, rect.center), _blue);
    }
    final document = tester.allRenderObjects.whereType<RenderSelectionView>().single.document;
    expect(document.selectedText(), '\n\n');

    _select(tester, 0, 6);
    await tester.pump();
    final last = member.selectionCaretGeometryAt(6)!;
    expect(
      await _pixel(tester, member, last.position + Offset(10, last.lineHeight / 2)),
      _white,
      reason: '最后一行没有选中的换行，不额外补空白',
    );
    expect(document.selectedText(), 'aa\n\nbb');
  });

  testWidgets('选区到达末尾空行时也保留窄标记', (tester) async {
    await tester.pumpWidget(_host(text: 'aa\n'));
    final member = _member(tester, _first);
    _select(tester, 0, 3);
    await tester.pump();
    final caret = member.selectionCaretGeometryAt(3)!;
    expect(await _pixel(tester, member, caret.position + Offset(10, caret.lineHeight / 2)), _blue);
    expect(tester.allRenderObjects.whereType<RenderSelectionView>().single.document.selectedText(), 'aa\n');
  });
}
