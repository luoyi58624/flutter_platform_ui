import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show TextPainter;
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

Future<EditorProbe> _pump(
  WidgetTester tester, {
  EditingStyle style = const EditingStyle(),
  String text = 'aaaa\nbb\ncccc',
  bool selectionExtendToLineEnd = false,
  double? selectionRadius,
}) async {
  final editor = EditorProbe(text: text);
  addTearDown(editor.dispose);
  await tester.pumpWidget(
    ElTestApp(
      home: Div(
        style: Style(alignment: Alignment.topLeft),
        child: Div(
          style: Style(width: 240, height: 120),
          child: editor.editor(
            retainSelectionOnBlur: true,
            softWrap: style.softWrap,
            selectionExtendToLineEnd: selectionExtendToLineEnd,
            selectionRadius: selectionRadius,
            style: EditingStyle(
              style: const Style(fontSize: 16).merge(style.style),
              placeholderStyle: style.placeholderStyle,
              caretStyle: style.caretStyle,
            ),
          ),
        ),
      ),
    ),
  );
  editor.setSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
  await tester.pump();
  return editor;
}

List<RenderEditableLine> _lines(WidgetTester tester) =>
    tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).toList()
      ..sort((a, b) => a.index.compareTo(b.index));

double _spaceWidth(RenderEditableLine line) {
  final painter = flutter.TextPainter(
    text: TextSpan(text: ' ', style: line.scope.config.style),
    textDirection: line.scope.config.direction,
    textScaler: line.scope.config.scaler,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

void main() {
  for (final (direction, alignment, anchor) in <(TextDirection, TextAlign, double)>[
    (.ltr, .start, 0),
    (.ltr, .center, .5),
    (.rtl, .start, 1),
  ]) {
    testWidgets('不折行按最长行对齐，横移保留整行选区，删短后收回行程：$direction $alignment', (tester) async {
      final editor = await _pump(
        tester,
        text: 'ab\n${'a' * 80}\ncd',
        style: .new(
          softWrap: false,
          style: .new(direction: direction, textAlign: alignment),
        ),
        selectionExtendToLineEnd: true,
      );
      final scroll = editor.scroll;
      final max = scroll.dimensionsOf(.horizontal)!.max;
      expect(max, greaterThan(240));
      final lines = _lines(tester);
      final first = lines.first, wide = lines[1];
      final start = first.localToGlobal(.zero);
      expect(start.dx - wide.localToGlobal(.zero).dx, closeTo(max * anchor, .01));
      final selection = editor.selection;
      await scroll.scrollTo(x: max);
      await tester.pump();
      expect(first.localToGlobal(.zero).dx, closeTo(start.dx - max, .01));
      expect(first.selectionBands(selection)!.rects.single.width, closeTo(wide.size.width, .01));
      expect(editor.selection, selection);
      final layout = tester.allRenderObjects.whereType<RenderEditableLayout>().first;
      expect(
        layout,
        paints..path(
          color: first.scope.config.selectionColor,
          includes: [.new(layout.viewportRect.center.dx, first.size.height / 2)],
        ),
      );

      editor.text = 'ab\nx\ncd';
      await tester.pumpAndSettle();
      expect(scroll.dimensionsOf(.horizontal)!.max, 0);
      expect(scroll.offset2D.dx, 0);
    });
  }

  for (final (direction, text) in [(TextDirection.ltr, 'aa\nbb'), (TextDirection.rtl, 'אב\nגד')]) {
    for (final onlyNewline in [false, true]) {
      testWidgets('选中换行时在行末补一个空格宽的色块：$direction onlyNewline=$onlyNewline', (tester) async {
        final editor = await _pump(
          tester,
          text: text,
          style: EditingStyle(
            style: Style(direction: direction),
            caretStyle: const CaretStyle(width: 4),
          ),
        );
        editor.setSelection(TextSelection(baseOffset: onlyNewline ? 2 : 0, extentOffset: 3));
        await tester.pump();
        final line = _lines(tester).first;
        final spaceWidth = _spaceWidth(line);
        final end = line.lineLayout.caretRect(2, TextAffinity.upstream, 0).left;
        final bands = line.selectionBands(editor.selection)!;
        expect(
          direction == TextDirection.ltr
              ? bands.rects.map((rect) => rect.right).reduce((a, b) => a > b ? a : b)
              : bands.rects.map((rect) => rect.left).reduce((a, b) => a < b ? a : b),
          closeTo(direction == TextDirection.ltr ? end + spaceWidth : end - spaceWidth, 0.01),
          reason: '换行的可见宽度应取字体空格宽度，不取光标宽度',
        );
        expect(editor.selectedText, onlyNewline ? '\n' : text.substring(0, 3));
      });
    }
  }

  testWidgets('缺省跨行选区止于字符末尾，不铺满行盒空白', (tester) async {
    final editor = await _pump(tester);
    for (final line in _lines(tester)) {
      final bands = line.selectionBands(editor.selection)!;
      expect(bands.fillsLine, isFalse);
      expect(bands.rects.every((rect) => rect.right < line.size.width / 2), isTrue);
    }
    expect(editor.selectedText, 'aaaa\nbb\ncccc');
    expect(_lines(tester).first.scope.config.selectionRadius, 0);
    expect(_lines(tester).first.scope.config.composingUnderline, isTrue);
  });

  testWidgets('长段落全选只为可见视觉行查询选框', (tester) async {
    final editor = await _pump(tester, text: 'w' * 5000);
    final line = _lines(tester).single;
    expect(line.lineLayout.height, greaterThan(1000));
    final bands = line.selectionBands(editor.selection, clip: const Rect.fromLTWH(0, 0, 240, 120))!;
    expect(bands.rects.length, lessThan(12), reason: '屏外的数百个折行不生成矩形');
    expect(bands.rects.every((r) => r.top < 140), isTrue);
  });

  for (final direction in TextDirection.values) {
    for (final extend in [false, true]) {
      testWidgets('双向文字与大圆角的选区轮廓有效：$direction extend=$extend', (tester) async {
        final editor = await _pump(
          tester,
          text: 'abc אבגד\nאב\nxyz אב',
          style: EditingStyle(style: Style(direction: direction)),
          selectionExtendToLineEnd: extend,
          selectionRadius: 1000,
        );
        final line = _lines(tester).first;
        final layout = tester.allRenderObjects.whereType<RenderEditableLayout>().first;
        final box = line.selectionBands(editor.selection)!.rects.first;
        expect(
          layout,
          paints..path(
            color: line.scope.config.selectionColor,
            includes: [layout.globalToLocal(line.localToGlobal(box.center))],
          ),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('显式启用行尾延伸时保留完整行铺满与换行补齐', (tester) async {
    final editor = await _pump(tester, selectionExtendToLineEnd: true);
    final lines = _lines(tester);
    expect(lines.first.selectionBands(editor.selection)!.fillsLine, isTrue);
    expect(lines.first.selectionBands(editor.selection)!.rects.single.width, lines.first.size.width);
    expect(lines.last.selectionBands(editor.selection)!.fillsLine, isFalse);
    expect(editor.selectedText, 'aaaa\nbb\ncccc');
  });

  testWidgets('缺省空行给一个空格宽的标记，半开终点与复制内容保持原样', (tester) async {
    final editor = await _pump(tester, text: 'a\n\n');
    for (final line in _lines(tester).skip(1)) {
      final bands = line.selectionBands(editor.selection)!;
      expect(bands.fillsLine, isFalse);
      expect(bands.rects.single.width, closeTo(_spaceWidth(line), 0.01));
    }
    expect(editor.selectedText, 'a\n\n');
  });

  testWidgets('圆角沿连续选区外轮廓绘制，行间没有圆角缺口', (tester) async {
    await _pump(tester, selectionRadius: 4);
    final lines = _lines(tester);
    final layout = tester.allRenderObjects.whereType<RenderEditableLayout>().first;
    Offset at(int row, Offset p) => layout.globalToLocal(lines[row].localToGlobal(p));
    final rowHeight = lines.first.size.height;
    expect(
      layout,
      paints..path(
        color: lines.first.scope.config.selectionColor,
        includes: [at(0, const Offset(8, 4)), at(1, const Offset(8, .1)), at(0, Offset(8, rowHeight - .1))],
        excludes: [at(0, const Offset(.1, .1)), at(1, const Offset(180, 8))],
      ),
    );
  });

  testWidgets('只改变选区外观不改变排版版本或行尺寸', (tester) async {
    final editor = await _pump(tester);
    final first = _lines(tester).first;
    final revision = first.scope.layoutRevision;
    final size = first.size;
    await tester.pumpWidget(
      ElTestApp(
        home: Div(
          style: Style(alignment: Alignment.topLeft),
          child: Div(
            style: Style(width: 240, height: 120),
            child: editor.editor(
              retainSelectionOnBlur: true,
              selectionExtendToLineEnd: true,
              selectionRadius: 6,
              style: const EditingStyle(style: Style(fontSize: 16)),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_lines(tester).first, same(first));
    expect(first.scope.layoutRevision, revision);
    expect(first.size, size);
    expect(first.scope.config.selectionRadius, 6);
    expect(first.scope.config.selectionExtendToLineEnd, isTrue);
  });
}
