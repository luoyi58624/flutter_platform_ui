import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/editable/rendering/layout.dart' show RenderEditableLayout;
import 'package:base_ui/src/cores/editable/rendering/line.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/components.dart' show TestComponents;
import '../../selection/support/el_test_app.dart';
import '../../selection/support/selection.dart'
    show mockClipboard, mouseClick, mouseDrag, pressCommand, withSelectionProbe;
import '../support/selection_probe.dart';

Future<({EditorProbe editor, ElSelectionController document})> _pumpEditor(
  WidgetTester tester, {
  required String text,
  bool readOnly = false,
  ElComponents? controls,
}) async {
  // CoreEditor 加载后光标在开头。
  final editor = EditorProbe(text: text);
  final document = ElSelectionController();
  addTearDown(() async {
    await tester.pumpWidget(const ElView());
    editor.dispose();
    document.dispose();
  });
  final home = ElView(
    style: ElStyle(alignment: Alignment.center),
    child: ElView(
      style: const ElStyle(width: 360, height: 220, fontSize: 16),
      child: ElDocsSelection(
        controller: document,
        child: editor.editor(
          readOnly: readOnly,
          scrollbars: false,
          selectionExtendToLineEnd: true,

          style: EditingStyle(),
        ),
      ),
    ),
  );
  await tester.pumpWidget(ElTestApp(home: controls == null ? home : withSelectionProbe(controls, home)));
  return (editor: editor, document: document);
}

List<RenderEditableLine> _lines(WidgetTester tester) =>
    tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).toList()
      ..sort((a, b) => a.index.compareTo(b.index));

RenderBox _layout(WidgetTester tester) => tester.allRenderObjects.whereType<RenderEditableLayout>().first;

Offset _at(RenderEditableLine line, int offset) =>
    line.localToGlobal(line.lineLayout.caretRect(offset, TextAffinity.downstream, 0).center + const Offset(0.5, 0));

List<Offset> _rowPoints(RenderBox layout, RenderEditableLine line) => [
  for (final x in [1.0, line.size.width / 2, line.size.width - 1])
    layout.globalToLocal(line.localToGlobal(Offset(x, line.size.height / 2))),
];

void _expectEmptyRowPainted(WidgetTester tester, RenderEditableLine empty, {RenderEditableLine? excluded}) {
  final layout = _layout(tester);
  expect(empty.lineLayout.text, isEmpty);
  expect(
    layout,
    paints..path(
      color: empty.scope.config.selectionColor,
      includes: _rowPoints(layout, empty),
      excludes: excluded == null ? const [] : _rowPoints(layout, excluded),
    ),
    reason: '空白终点行需要整行可见反馈，但不能扩亮后面的非空行',
  );
}

void _expectNoSelectionPaint(WidgetTester tester) {
  final line = _lines(tester).first;
  expect(_layout(tester), isNot(paints..path(color: line.scope.config.selectionColor)));
}

Key _handleKey(TextSelectionHandleType type) => ValueKey('empty-line-handle-${type.name}');

class _HandleProbeControls extends TestComponents {
  final anchors = <TextSelectionHandleType, Offset>{};
  @override
  ({Widget child, Size size, Offset anchor})? Function(
    BuildContext, {
    required ElHandleDirection direction,
    required Color color,
    required double stemLength,
  })
  get handleBuilder => (context, {required direction, required stemLength, required color}) {
    final handle = super.handleBuilder(context, direction: direction, stemLength: stemLength, color: color)!;
    final type = switch (direction) {
      .left => TextSelectionHandleType.left,
      .right => TextSelectionHandleType.right,
      .center => TextSelectionHandleType.collapsed,
    };
    anchors[type] = handle.anchor;
    return (child: KeyedSubtree(key: _handleKey(type), child: handle.child), size: handle.size, anchor: handle.anchor);
  };
}

/// 工具条文案只作为按钮内的可见文字存在，按文字找到所在按钮。
Finder _toolbarAction(String label) => find.ancestor(
  of: find.byWidgetPredicate((widget) => widget is ElView && widget.child == label),
  matching: find.byWidgetPredicate((widget) => widget is ElView && widget.semantics?.properties.button == true),
);

void main() {
  for (final readOnly in [false, true]) {
    final mode = readOnly ? '只读文档选区' : '本地编辑选区';
    for (final atEnd in [true, false]) {
      final position = atEnd ? '末尾' : '中间';
      for (final reversed in [false, true]) {
        final direction = reversed ? '逆向' : '正向';
        testWidgets('$mode$direction拖到$position空行时整行高亮，复制保留原始范围', (tester) async {
          final clipboard = mockClipboard(tester);
          final text = atEnd ? 'alpha\n\n' : 'alpha\n\nomega';
          final fixture = await _pumpEditor(tester, text: text, readOnly: readOnly);
          final lines = _lines(tester);
          final empty = lines[atEnd ? 2 : 1];
          final start = _at(lines.first, 0);
          final end = _at(empty, 0);
          await mouseDrag(tester, reversed ? end : start, reversed ? start : end);

          final range = lines.first.scope.visibleSelection;
          final endOffset = empty.lineLayout.start;
          expect((range.start, range.end), (0, endOffset));
          final expectedText = text.substring(0, endOffset);
          expect(readOnly ? fixture.document.text : fixture.editor.selectedText, expectedText);
          expect(fixture.editor.text, text);
          if (!readOnly) {
            expect(
              fixture.editor.selection,
              TextSelection(baseOffset: reversed ? endOffset : 0, extentOffset: reversed ? 0 : endOffset),
            );
          }
          await pressCommand(tester, LogicalKeyboardKey.keyC);
          expect(clipboard(), expectedText, reason: '视觉反馈不能多复制一个换行符');

          _expectEmptyRowPainted(tester, empty, excluded: atEnd ? null : lines.last);
          await mouseClick(tester, _at(empty, 0));
          _expectNoSelectionPaint(tester);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('$mode的空文档和折叠光标不绘色带，非空终点行保持半开范围', (tester) async {
      final clipboard = mockClipboard(tester);
      final fixture = await _pumpEditor(tester, text: '', readOnly: readOnly);
      await mouseClick(tester, _at(_lines(tester).single, 0));
      await pressCommand(tester, LogicalKeyboardKey.keyA);
      _expectNoSelectionPaint(tester);
      expect(fixture.editor.text, isEmpty);

      fixture.editor.text = 'alpha\nomega';
      await tester.pumpAndSettle();
      final lines = _lines(tester);
      await mouseDrag(tester, _at(lines.first, 0), _at(lines.last, 0));
      final range = lines.first.scope.visibleSelection;
      expect((range.start, range.end), (0, 6));
      await pressCommand(tester, LogicalKeyboardKey.keyC);
      expect(clipboard(), 'alpha\n');
      final layout = _layout(tester);
      expect(
        layout,
        paints..path(
          color: lines.first.scope.config.selectionColor,
          includes: _rowPoints(layout, lines.first),
          excludes: _rowPoints(layout, lines.last),
        ),
      );

      await mouseClick(tester, _at(lines.last, 0));
      _expectNoSelectionPaint(tester);
      expect(tester.takeException(), isNull);
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('${platform.name}长按全选后末尾空行高亮，句柄仍对齐该行底部', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.processText, (_) async => <String, String>{});
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.processText, null);
        debugDefaultTargetPlatformOverride = null;
      });
      final controls = _HandleProbeControls();
      const text = 'alpha\n\n';
      final fixture = await _pumpEditor(tester, text: text, controls: controls);
      final lines = _lines(tester);
      await tester.longPressAt(_at(lines.first, 2));
      await tester.pumpAndSettle();
      var selectAll = _toolbarAction('全选');
      if (selectAll.evaluate().isEmpty) {
        await tester.tap(_toolbarAction('更多操作'));
        await tester.pumpAndSettle();
        selectAll = _toolbarAction('全选');
      }
      expect(selectAll, findsOneWidget);
      await tester.tap(selectAll);
      await tester.pumpAndSettle();

      expect(fixture.editor.selection, const TextSelection(baseOffset: 0, extentOffset: text.length));
      expect(fixture.editor.selectedText, text);
      final last = lines.last;
      final handle = find.byKey(_handleKey(TextSelectionHandleType.right));
      expect(handle, findsOneWidget);
      final anchor = tester.getTopLeft(handle) + controls.anchors[TextSelectionHandleType.right]!;
      final caret = last.lineLayout.caretRect(0, TextAffinity.upstream, 0);
      expect((anchor - last.localToGlobal(caret.bottomLeft)).distance, lessThan(0.01));
      _expectEmptyRowPainted(tester, last);
      expect(tester.takeException(), isNull);
    });
  }
}
