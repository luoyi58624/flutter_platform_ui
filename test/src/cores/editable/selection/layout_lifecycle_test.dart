import 'dart:ui' as ui;

import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/editable/rendering/line.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/el_test_app.dart';
import '../support/selection_probe.dart';

const _head = 'before editor';
const _body = 'selected first line\nselected second line';
const _tail = 'after editor';

Widget _editor(EditorProbe controller, bool readOnly, {Key? key}) => ElView(
  style: ElStyle(height: 100),
  child: KeyedSubtree(
    key: key,
    child: controller.editor(readOnly: readOnly, style: EditingStyle()),
  ),
);

Widget _document(ElSelectionController controller, ValueNotifier<double> width, LayoutWidgetBuilder builder) =>
    ElTestApp(
      home: ElView(
        style: ElStyle(alignment: Alignment.topLeft),
        child: ValueListenableBuilder<double>(
          valueListenable: width,
          builder: (context, value, child) => ElView(
            style: ElStyle(width: value),
            child: child,
          ),
          child: ElDocsSelection(
            controller: controller,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ElView(child: _head),
                LayoutBuilder(builder: builder),
                const ElView(child: _tail),
              ],
            ),
          ),
        ),
      ),
    );

Future<({int red, int white, int green})> _foregroundPixels(WidgetTester tester, RenderEditableLine line) async {
  final recorder = ui.PictureRecorder();
  line.lineLayout.paintText(Canvas(recorder), Offset.zero);
  final picture = recorder.endRecording();
  try {
    return (await tester.runAsync(() async {
      final image = await picture.toImage(line.size.width.ceil(), line.size.height.ceil());
      try {
        final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        var red = 0, white = 0, green = 0;
        for (var offset = 0; offset < pixels.lengthInBytes; offset += 4) {
          if (pixels.getUint8(offset + 3) != 255) continue;
          final r = pixels.getUint8(offset), g = pixels.getUint8(offset + 1), b = pixels.getUint8(offset + 2);
          if (r == 255 && g == 0 && b == 0) red++;
          if (r == 255 && g == 255 && b == 255) white++;
          if (r == 0 && g == 255 && b == 0) green++;
        }
        return (red: red, white: white, green: green);
      } finally {
        image.dispose();
      }
    }))!;
  } finally {
    picture.dispose();
  }
}

void main() {
  testWidgets('回退字体到达时重新排版已选中的行并保留文字范围', (tester) async {
    final document = ElSelectionController();
    final editor = EditorProbe(text: '项目名称');
    final width = ValueNotifier<double>(420);
    addTearDown(document.dispose);
    addTearDown(editor.dispose);
    addTearDown(width.dispose);
    await tester.pumpWidget(_document(document, width, (context, constraints) => _editor(editor, true)));
    document.selectAll();
    await tester.pumpAndSettle();
    final line = tester.renderObject<RenderEditableLine>(find.byType(EditableLine));
    final revision = line.scope.layoutRevision;
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    expect(line.debugNeedsLayout, isTrue);
    expect(line.scope.layoutRevision, greaterThan(revision));
    await tester.pumpAndSettle();
    expect(line.scope.documentSelection, const TextRange(start: 0, end: 4));
    expect(document.text, contains('项目名称'));
    await tester.pumpWidget(const ElView());
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    expect(tester.takeException(), isNull);
  });

  for (final readOnly in [true, false]) {
    testWidgets('LayoutBuilder 移除文档已选中的${readOnly ? '只读' : '可编辑'}编辑器时不在布局中触发行重排', (tester) async {
      final document = ElSelectionController();
      final editor = EditorProbe(text: _body);
      final width = ValueNotifier<double>(420);
      addTearDown(() async {
        await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
        width.dispose();
        editor.dispose();
        document.dispose();
      });

      await tester.pumpWidget(
        _document(
          document,
          width,
          (context, constraints) => constraints.maxWidth >= 400
              ? _editor(editor, readOnly)
              : const ElView(style: ElStyle(width: 0, height: 0)),
        ),
      );
      await tester.pumpAndSettle();
      document.selectAll();
      await tester.pumpAndSettle();
      expect(document.text, '$_head\n$_body\n$_tail');

      // 由约束变化触发布局回调，旧编辑器必须在 performLayout 内被移除。
      width.value = 320;
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '移除旧选区不得在 LayoutBuilder 布局过程中同步标记仍附着的行需要重排');
      await tester.pumpAndSettle();
      expect(find.byWidgetPredicate((widget) => widget is CoreEditor), findsNothing);
      expect(document.text, '$_head\n$_tail');

      width.value = 420;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byWidgetPredicate((widget) => widget is CoreEditor), findsOneWidget);
      document.selectAll();
      await tester.pumpAndSettle();
      expect(document.text, '$_head\n$_body\n$_tail');
    }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

    testWidgets('LayoutBuilder 替换文档已选中的${readOnly ? '只读' : '可编辑'}编辑器后新内容继续处于选区内', (tester) async {
      final document = ElSelectionController();
      final original = EditorProbe(text: _body);
      final replacement = EditorProbe(text: 'replacement editor');
      final width = ValueNotifier<double>(420);
      addTearDown(() async {
        await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
        width.dispose();
        original.dispose();
        replacement.dispose();
        document.dispose();
      });
      await tester.pumpWidget(
        _document(
          document,
          width,
          (context, constraints) => constraints.maxWidth >= 400
              ? _editor(original, readOnly, key: const ValueKey('original'))
              : _editor(replacement, readOnly, key: const ValueKey('replacement')),
        ),
      );
      await tester.pumpAndSettle();
      document.selectAll();
      await tester.pumpAndSettle();
      expect(document.text, '$_head\n$_body\n$_tail');
      expect(original.selection.isCollapsed, isTrue, reason: '外层文档选区不写入编辑器自身选区');

      width.value = 320;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('original')), findsNothing);
      expect(find.byKey(const ValueKey('replacement')), findsOneWidget);
      expect(document.text, '$_head\nreplacement editor\n$_tail');
      expect(replacement.selection.isCollapsed, isTrue, reason: '外层文档选区不写入新编辑器自身选区');
    }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

    testWidgets('LayoutBuilder 在同一文档内重挂${readOnly ? '只读' : '可编辑'}编辑器时保留范围', (tester) async {
      final document = ElSelectionController();
      final editor = EditorProbe(text: _body);
      final editorKey = GlobalKey();
      final width = ValueNotifier<double>(420);
      addTearDown(() async {
        await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
        width.dispose();
        editor.dispose();
        document.dispose();
      });
      await tester.pumpWidget(
        _document(document, width, (context, constraints) {
          final child = _editor(editor, readOnly, key: editorKey);
          return constraints.maxWidth >= 400
              ? ElView(
                  style: ElStyle(padding: EdgeInsets.zero),
                  child: child,
                )
              : KeyedSubtree(child: child);
        }),
      );
      await tester.pumpAndSettle();
      document.selectAll();
      await tester.pumpAndSettle();
      expect(document.text, '$_head\n$_body\n$_tail');
      final element = editorKey.currentContext;

      width.value = 320;
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(editorKey.currentContext, same(element));
      expect(document.text, '$_head\n$_body\n$_tail');
    }, variant: const TargetPlatformVariant({TargetPlatform.windows}));
  }

  testWidgets('全选与清空只改变编辑器选区外观，不使已排版的文本行重新布局', (tester) async {
    final document = ElSelectionController();
    final editor = EditorProbe(text: _body);
    final width = ValueNotifier<double>(420);
    addTearDown(() async {
      await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
      width.dispose();
      editor.dispose();
      document.dispose();
    });
    await tester.pumpWidget(_document(document, width, (context, constraints) => _editor(editor, true)));
    await tester.pumpAndSettle();
    final lines = tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).toList();
    expect(lines, hasLength(2));
    expect(lines.where((line) => line.debugNeedsLayout), isEmpty);

    document.selectAll();
    final layoutRequests = {'selectAll': lines.where((line) => line.debugNeedsLayout).length};
    await tester.pumpAndSettle();
    expect(document.text, '$_head\n$_body\n$_tail');
    document.clear();
    layoutRequests['clear'] = lines.where((line) => line.debugNeedsLayout).length;
    await tester.pumpAndSettle();
    expect(document.hasSelection, isFalse);
    expect(layoutRequests, {'selectAll': 0, 'clear': 0}, reason: '仅范围变化不改变行的宽高，选中字色应刷新绘制缓存而非请求行重排');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));

  testWidgets('文档全选、调整字色、缩小范围与清空时，编辑器无需行重排也会刷新前景', (tester) async {
    final document = ElSelectionController();
    final editor = EditorProbe(text: _body);
    final width = ValueNotifier<double>(420);
    final foreground = ValueNotifier<Color>(Color(0xFFFFFFFF));
    addTearDown(() async {
      await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
      width.dispose();
      foreground.dispose();
      editor.dispose();
      document.dispose();
    });
    await tester.pumpWidget(
      ValueListenableBuilder<Color>(
        valueListenable: foreground,
        builder: (context, color, child) => ElView(
          style: ElStyle(
            fontSize: 20,
            color: const Color(0xffff0000),
            onSelection: ElStyle(bgColor: Color(0xFF2196F3), color: color),
          ),
          child: child,
        ),
        child: _document(document, width, (context, constraints) => _editor(editor, true)),
      ),
    );
    await tester.pumpAndSettle();
    final line = tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).first;
    final bodySpan = line.lineLayout.painter.text;
    final initial = await _foregroundPixels(tester, line);
    expect(initial.red, greaterThan(0));
    expect(initial.white, 0);

    document.selectAll();
    expect(line.debugNeedsLayout, isFalse);
    await tester.pumpAndSettle();
    final selected = await _foregroundPixels(tester, line);
    expect(selected.red, 0);
    expect(selected.white, greaterThan(0));

    foreground.value = const Color(0xff00ff00);
    await tester.pumpAndSettle();
    final recolored = await _foregroundPixels(tester, line);
    expect(recolored.red, 0);
    expect(recolored.white, 0);
    expect(recolored.green, greaterThan(0));
    expect(line.lineLayout.painter.text, same(bodySpan), reason: '选中字色变化也不重新装配正文');
    foreground.value = Color(0xFFFFFFFF);
    await tester.pumpAndSettle();

    Offset at(int offset) => line.localToGlobal(line.lineLayout.caretRect(offset, TextAffinity.downstream, 0).center);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.down(at(2));
    await tester.pump(const Duration(milliseconds: 16));
    await mouse.moveTo(at(8));
    await tester.pump(const Duration(milliseconds: 16));
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(document.text, 'lected');
    final partial = await _foregroundPixels(tester, line);
    expect(partial.red, greaterThan(0));
    expect(partial.white, greaterThan(0));

    document.clear();
    expect(line.debugNeedsLayout, isFalse);
    await tester.pumpAndSettle();
    final cleared = await _foregroundPixels(tester, line);
    expect(cleared.red, initial.red);
    expect(cleared.white, 0);
    expect(line.lineLayout.painter.text, same(bodySpan), reason: '范围变化不重新装配正文 span');
  }, variant: const TargetPlatformVariant({TargetPlatform.windows}));
}
