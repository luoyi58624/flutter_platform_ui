import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../../selection/support/el_test_app.dart';
import '../support/selection_probe.dart';

Future<EditorProbe> _mount(
  WidgetTester tester, {
  required bool editor,
  FocusNode? focus,
  bool singleLine = false,
}) async {
  final probe = EditorProbe(text: '甲乙丙', singleLine: singleLine);
  const style = EditingStyle(
    style: Style(fontSize: 20, lineHeight: 1, padding: EdgeInsets.all(12)),
    caretStyle: CaretStyle.hidden,
  );
  await tester.pumpWidget(
    ElTestApp(
      home: Div(
        style: Style(alignment: Alignment.topLeft),
        child: TestBox(
          width: 320,
          height: 160,
          child: editor
              ? probe.editor(
                  enabledSelectionToolbar: false,
                  enabledSelectionHandles: false,
                  enabledMagnifier: false,
                  focusNode: focus,
                  style: style,
                )
              : probe.editableText(
                  enabledSelectionToolbar: false,
                  enabledSelectionHandles: false,
                  enabledMagnifier: false,
                  focusNode: focus,
                  style: style,
                  minLine: singleLine ? 1 : 3,
                  maxLine: singleLine ? 1 : 4,
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return probe;
}

Offset _glyph(EditorProbe probe) => probe.rectsForRangeGlobal(const TextRange(start: 1, end: 2)).single.center;

void main() {
  const platforms = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  for (final editor in [false, true]) {
    final name = editor ? 'CoreEditor' : 'BehaviorInput';
    for (final tapCount in [2, 3]) {
      testWidgets('$name 触摸连续 $tapCount 次点击只定位光标，随后长按仍能选词', (tester) async {
        final probe = await _mount(tester, editor: editor);
        final point = _glyph(probe);
        final expected = probe.positionAtGlobal(point);
        // 连续点击不能经双击、三击入口创建文字范围。
        for (var tap = 0; tap < tapCount; tap++) {
          await tester.tapAt(point);
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.pump(const Duration(milliseconds: 400));
        expect(probe.selectedText, isEmpty);
        expect(probe.selection.isCollapsed, isTrue);
        expect(probe.selection.extent, expected);

        final hold = await tester.startGesture(point);
        await tester.pump(const Duration(milliseconds: 600));
        expect(probe.selectedText, '乙');
        await hold.up();
        await tester.pumpWidget(const Div());
      }, variant: platforms);
    }

    for (final blank in ['right', 'bottom', 'padding']) {
      testWidgets('$name 长按 $blank 空白聚焦并进入光标拖动，不误选最近字符', (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final probe = await _mount(tester, editor: editor, focus: focus);
        final bounds = tester.getRect(find.byKey(probe.key));
        final point = switch (blank) {
          'right' => Offset(bounds.right - 30, _glyph(probe).dy),
          'bottom' => bounds.bottomRight - const Offset(30, 30),
          _ => Offset(bounds.left + 2, _glyph(probe).dy),
        };
        final expected = probe.positionAtGlobal(point);
        final hold = await tester.startGesture(point);
        await tester.pump(const Duration(milliseconds: 100));
        expect(focus.hasFocus, isFalse, reason: '触摸按下尚未确认长按，不提前聚焦');
        await tester.pump(const Duration(milliseconds: 600));
        expect(probe.selectedText, isEmpty);
        expect(focus.hasFocus, isTrue);
        expect(probe.selection.isCollapsed, isTrue);
        expect(probe.selection.extent, expected);
        final target = _glyph(probe);
        final moved = probe.positionAtGlobal(target);
        await hold.moveTo(target);
        await tester.pump();
        expect(probe.selection.isCollapsed, isTrue);
        expect(probe.selection.extent, moved);
        expect(probe.selectedText, isEmpty);
        await hold.up();
        await tester.pumpWidget(const Div());
      }, variant: platforms);
    }

    testWidgets('$name 点击空白仍定位到末尾', (tester) async {
      final probe = await _mount(tester, editor: editor);
      final bounds = tester.getRect(find.byKey(probe.key));
      await tester.tapAt(bounds.bottomRight - const Offset(30, 30));
      await tester.pump();
      expect(probe.selection.isCollapsed, isTrue);
      expect(probe.selection.extentOffset, 3);
      await tester.pumpWidget(const Div());
    }, variant: platforms);

    testWidgets('$name 文字上长按仍选词，随后拖入空白仍能扩选', (tester) async {
      final probe = await _mount(tester, editor: editor);
      final bounds = tester.getRect(find.byKey(probe.key));
      final hold = await tester.startGesture(_glyph(probe));
      await tester.pump(const Duration(milliseconds: 600));
      expect(probe.selectedText, '乙');
      await hold.moveTo(Offset(bounds.right - 30, _glyph(probe).dy));
      await tester.pump();
      expect(probe.selectedText, '乙丙');
      await hold.up();
      await tester.pumpWidget(const Div());
    }, variant: platforms);
  }

  testWidgets('定高单行输入框的文字上下留白不触发长按选词', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final probe = await _mount(tester, editor: false, singleLine: true, focus: focus);
    final bounds = tester.getRect(find.byKey(probe.key));
    final point = Offset(_glyph(probe).dx, bounds.top + 20);
    expect(point.dy, lessThan(_glyph(probe).dy - 20));
    final hold = await tester.startGesture(point);
    await tester.pump(const Duration(milliseconds: 600));
    expect(probe.selectedText, isEmpty);
    expect(focus.hasFocus, isTrue);
    expect(probe.selection.isCollapsed, isTrue);
    expect(probe.selection.extent, probe.positionAtGlobal(point));
    await hold.up();
    await tester.pumpWidget(const Div());
  }, variant: platforms);
}
