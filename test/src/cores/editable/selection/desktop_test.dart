import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/editable/rendering/line.dart' show EditableLine, RenderEditableLine;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/components.dart';
import '../support/caret_paint.dart';
import '../support/selection_probe.dart';

const _caretColor = Color(0xffcc3300);

Future<RenderEditableLine> _mount(
  WidgetTester tester,
  EditorProbe controller, {
  double width = 360,
  FocusNode? focusNode,
  bool retainSelectionOnBlur = false,
}) async {
  await tester.pumpWidget(
    ElComponentProvider(
      components: const TestComponents(),
      child: WidgetsApp(
        locale: const Locale('zh'),
        color: const Color(0xff000000),
        builder: (_, _) => ElView(
          // 框外空白同样进入命中链，让 TapRegion 接收到真实的外部点击。
          event: const ElEvent(behavior: HitTestBehavior.opaque),
          child: ElView(
            style: ElStyle(alignment: Alignment.topLeft),
            child: ElView(
              style: ElStyle(width: width, height: 200),
              child: ElView(
                style: const ElStyle(fontSize: 16),
                child: controller.editor(
                  retainSelectionOnBlur: retainSelectionOnBlur,

                  focusNode: focusNode,
                  style: EditingStyle(caretStyle: ElCaretStyle(color: _caretColor)),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return tester.renderObject<RenderEditableLine>(find.byType(EditableLine).first);
}

Offset _at(EditorProbe controller, int offset) =>
    controller.rectsForRangeGlobal(TextRange(start: offset, end: offset + 1)).single.center;

void main() {
  testWidgets('桌面双击选词后在选区外按下即落光标，选区内按下保留选词', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = EditorProbe(text: 'alpha beta gamma');
    addTearDown(controller.dispose);
    final line = await _mount(tester, controller);
    final word = _at(controller, 2);
    final other = _at(controller, 13);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    for (var click = 0; click < 2; click++) {
      await mouse.down(word);
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 40));
    }
    final selected = controller.selection;
    expect(controller.selectedText, 'alpha');
    final caret = line.lineLayout.caretRect(selected.extentOffset, selected.affinity, line.scope.config.caretWidth);
    expectCaretPainted(controller, rectInCaretLayer(controller, line, caret), color: _caretColor);
    await tester.pump(const Duration(milliseconds: 400));

    await mouse.down(word);
    expect(controller.selection, selected);
    await mouse.cancel();
    await tester.pump(const Duration(milliseconds: 400));

    final expected = controller.positionAtGlobal(other);
    await mouse.down(other);
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.extent, expected);
    await mouse.up();
  });

  testWidgets('桌面双击选词后失焦，再单击旧选区不闪现原高亮', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const text = 'alpha beta gamma';
    final controller = EditorProbe(text: text, singleLine: true);
    final focus = FocusNode();
    addTearDown(() async {
      await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
      controller.dispose();
      focus.dispose();
    });
    final line = await _mount(tester, controller, focusNode: focus);
    final layout = tester.allRenderObjects.firstWhere(
      (render) => render.runtimeType.toString() == '_RenderEditableLayout',
    );
    final selectionPaint = (paints..path(color: line.scope.config.selectionColor)) as Matcher;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);

    // 先按真实双击选词，再通过框外点击失焦，保留控制器里的旧范围。
    final word = _at(controller, 2);
    for (var click = 0; click < 2; click++) {
      await mouse.down(word);
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(controller.selectedText, 'alpha');
    expect(focus.hasFocus, isTrue);
    expect(layout, selectionPaint);
    final previous = controller.selection;
    await tester.pump(const Duration(milliseconds: 400));
    await mouse.down(const Offset(460, 260));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(focus.hasFocus, isFalse);
    expect(controller.selection, previous);
    expect(layout, isNot(selectionPaint));

    // 重新点旧范围内部，逐阶段记录实际绘制，不能只检查等待后的最终选区。
    final clicked = _at(controller, 1);
    final expectedCaret = controller.positionAtGlobal(clicked);
    final highlights = <String, bool>{};
    void record(String phase) {
      highlights[phase] = selectionPaint.matches(layout, {});
      expect(controller.text, text, reason: '$phase 不应改动正文');
    }

    await mouse.down(clicked);
    await tester.pump(const Duration(milliseconds: 16));
    expect(focus.hasFocus, isTrue);
    record('重新按下');
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 16));
    record('重新抬起');
    await tester.pump(const Duration(milliseconds: 80));
    record('等待单击确认');
    await tester.pump(const Duration(milliseconds: 400));
    record('单击确认后');
    await mouse.removePointer();

    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.extent, expectedCaret);
    expect(highlights, {
      '重新按下': false,
      '重新抬起': false,
      '等待单击确认': false,
      '单击确认后': false,
    }, reason: '失焦后重新点击应直接定位光标，旧选区不能随获焦短暂重现再消失');
  });

  testWidgets('显式失焦保留选区时，重新按下旧范围仍保留可见高亮', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const text = 'alpha beta gamma';
    final controller = EditorProbe(text: text, singleLine: true);
    final focus = FocusNode();
    addTearDown(() async {
      await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
      controller.dispose();
      focus.dispose();
    });
    final line = await _mount(tester, controller, focusNode: focus, retainSelectionOnBlur: true);
    final layout = tester.allRenderObjects.firstWhere(
      (render) => render.runtimeType.toString() == '_RenderEditableLayout',
    );
    final selectionPaint = paints..path(color: line.scope.config.selectionColor);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final word = _at(controller, 2);
    for (var click = 0; click < 2; click++) {
      await mouse.down(word);
      await mouse.up();
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(controller.selectedText, 'alpha');
    final selected = controller.selection;
    await tester.pump(const Duration(milliseconds: 400));
    await mouse.down(const Offset(460, 260));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 400));
    expect(focus.hasFocus, isFalse);
    expect(controller.selection, selected);
    expect(layout, selectionPaint);

    // 这个范围失焦后仍可见，重新按下内部应沿用原有选区内起手语义。
    await mouse.down(word);
    await tester.pump(const Duration(milliseconds: 16));
    expect(focus.hasFocus, isTrue);
    expect(controller.selection, selected);
    expect(layout, selectionPaint);
    expect(controller.text, text);
    await mouse.cancel();
    await mouse.removePointer();
  });

  testWidgets('桌面跨行拖选时光标跟随活动端，松手后恢复闪烁', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = EditorProbe(text: 'alpha beta gamma\ndelta epsilon');
    addTearDown(controller.dispose);
    await _mount(tester, controller);
    final lines = tester.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).toList();
    final mouse = await tester.startGesture(_at(controller, 6), kind: PointerDeviceKind.mouse);

    void expectRangeCaret(Offset pointer) {
      final selection = controller.selection;
      expect(selection.isCollapsed, isFalse);
      final hit = controller.positionAtGlobal(pointer);
      expect(selection.extentOffset, hit.offset);
      final line = lines.singleWhere((line) => line.index == controller.lineAtOffset(hit.offset));
      final rect = line.lineLayout.caretRect(
        hit.offset - line.lineLayout.start,
        hit.affinity,
        line.scope.config.caretWidth,
      );
      // 光标统一画在叠层上，正文行自己不画。
      expectCaretPainted(controller, rectInCaretLayer(controller, line, rect), color: _caretColor);
      for (final other in lines) {
        expect(other, isNot(paints..rect(color: _caretColor)));
      }
    }

    final forward = _at(controller, controller.lineRange(1).start + 4);
    await mouse.moveTo(forward);
    await tester.pump();
    expectRangeCaret(forward);
    await tester.pump(const Duration(milliseconds: 600));
    expectRangeCaret(forward);
    final backwards = _at(controller, 1);
    await mouse.moveTo(backwards);
    await tester.pump();
    expectRangeCaret(backwards);
    await mouse.up();
    await tester.pump();
    expectRangeCaret(backwards);
    await tester.pump(const Duration(milliseconds: 500));
    expectNoCaretPainted(controller, reason: '松手后恢复闪烁，熄灭阶段不画');
    await tester.pump(const Duration(milliseconds: 500));
    expectRangeCaret(backwards);
  });

  testWidgets('鼠标跨越折行的相同偏移时，选区活动端光标跟随鼠标所在视觉行', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final controller = EditorProbe(text: 'abcdefghijklmnopqrstuvwx');
    addTearDown(controller.dispose);
    final line = await _mount(tester, controller, width: 100);
    final boundary = line.lineLayout.visualLineAt(const TextPosition(offset: 0)).end;
    final width = line.scope.config.caretWidth;
    final endOfRow = line.lineLayout.caretRect(boundary, TextAffinity.upstream, width);
    final startOfRow = line.lineLayout.caretRect(boundary, TextAffinity.downstream, width);
    expect(endOfRow.top, lessThan(startOfRow.top));
    final atEnd = line.localToGlobal(Offset(endOfRow.left, endOfRow.center.dy));
    final atStart = line.localToGlobal(Offset(startOfRow.left, startOfRow.center.dy));
    expect(controller.positionAtGlobal(atEnd), TextPosition(offset: boundary, affinity: TextAffinity.upstream));
    expect(controller.positionAtGlobal(atStart), TextPosition(offset: boundary, affinity: TextAffinity.downstream));
    final mouse = await tester.startGesture(_at(controller, 0), kind: PointerDeviceKind.mouse);

    await mouse.moveTo(atEnd);
    await tester.pump();
    final selected = controller.selectedText;
    expect(selected, isNotEmpty);
    expectCaretPainted(controller, rectInCaretLayer(controller, line, endOfRow), color: _caretColor);

    await mouse.moveTo(atStart);
    await tester.pump();
    expect(controller.selectedText, selected);
    expectCaretPainted(controller, rectInCaretLayer(controller, line, startOfRow), color: _caretColor);
    await mouse.up();
    await tester.pump();
    expectCaretPainted(controller, rectInCaretLayer(controller, line, startOfRow), color: _caretColor);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.windows]) {
    testWidgets('$platform 触摸长按拖选不绘制桌面光标，点击确认后才收起选区', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final controller = EditorProbe(text: 'alpha beta gamma');
      addTearDown(controller.dispose);
      final line = await _mount(tester, controller);
      final touch = await tester.startGesture(_at(controller, 2));
      await tester.pump(const Duration(milliseconds: 650));
      await touch.moveTo(_at(controller, 8));
      await tester.pump();
      expect(controller.selection.isCollapsed, isFalse);
      expectNoCaretPainted(controller, reason: '触摸选区一律不画光标');
      expect(line, isNot(paints..rect(color: _caretColor)));
      await touch.up();
      await tester.pump(const Duration(milliseconds: 350));

      final range = controller.selection;
      final tap = await tester.startGesture(_at(controller, 13));
      expect(controller.selection, range);
      await tap.up();
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.selection.isCollapsed, isTrue);
    });
  }
}
