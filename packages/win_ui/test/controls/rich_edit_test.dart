import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  Future<WinRichEditBoxState> editor(
    WidgetTester t,
    String text, {
    List<WinTextRun> runs = const [],
    bool readOnly = false,
    ValueChanged<String>? onChanged,
  }) async {
    final model = ValueNotifier(text);
    addTearDown(model.dispose);
    await t.pumpWidget(
      WinStage.build(
        SizedBox(
          height: 165,
          child: WinRichEditBox(
            modelValue: model,
            readOnly: readOnly,
            initialRuns: runs,
            onChanged: onChanged,
            autofocus: true,
          ),
        ),
        width: 420,
      ),
    );
    await t.pumpAndSettle();
    return t.state<WinRichEditBoxState>(find.byType(WinRichEditBox));
  }

  Future<void> ctrl(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyDownEvent(.controlLeft);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(.controlLeft);
    await t.pumpAndSettle();
  }

  const bold = WinTextFormat(bold: true);
  const italic = WinTextFormat(italic: true);
  const both = WinTextFormat(italic: true, bold: true);

  testWidgets('反向跨行选区可在不同格式上切换效果，文本编辑与格式使用同一撤销和重做顺序', (t) async {
    final changes = <String>[];
    final e = await editor(t, 'ab\ncd', runs: const [.new(0, 1, bold), .new(3, 5, italic)], onChanged: changes.add);
    e.setSelection(const .new(baseOffset: 4, extentOffset: 1));
    await ctrl(t, .keyB);
    expect(e.runs, const <WinTextRun>[.new(0, 3, bold), .new(3, 4, both), .new(4, 5, italic)]);
    expect(changes, isEmpty);
    final snapshot = e.runs;
    expect(() => snapshot.clear(), throwsUnsupportedError);
    e.insertText('字');
    await t.pumpAndSettle();
    expect(e.text, 'a字d');
    expect(e.runs, const <WinTextRun>[.new(0, 2, bold), .new(2, 3, italic)]);
    await ctrl(t, .keyZ);
    expect(e.runs, same(snapshot));
    expect(e.selection, const TextSelection(baseOffset: 4, extentOffset: 1));
    await ctrl(t, .keyZ);
    expect(e.runs, const <WinTextRun>[.new(0, 1, bold), .new(3, 5, italic)]);
    await ctrl(t, .keyY);
    await ctrl(t, .keyY);
    expect(e.text, 'a字d');
    expect(changes, ['a字d', 'ab\ncd', 'a字d']);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('光标样式只用于后续输入，取消组字不破坏被覆盖的格式和反向选区', (t) async {
    final e = await editor(t, '初稿');
    e.setSelection(const .collapsed(offset: 1));
    expect(e.toggle(.italic), isTrue);
    expect(e.runs, isEmpty);
    expect(e.currentFormat, italic);
    e.insertText('AB');
    e.insertText('C');
    expect(e.runs, const <WinTextRun>[.new(1, 4, italic)]);
    e.setSelection(const .new(baseOffset: 5, extentOffset: 0));
    final before = e.runs;
    e.debugBuffer.applyInput(0, 5, 'p', composing: const .new(start: 0, end: 1));
    await t.pumpAndSettle();
    expect(e.toggle(.underline), isFalse);
    expect(e.undo(), isTrue);
    await t.pumpAndSettle();
    expect(e.text, '初ABC稿');
    expect(e.runs, same(before));
    expect(e.selection, const TextSelection(baseOffset: 5, extentOffset: 0));
    expect(e.undo(), isTrue);
    expect(e.text, '初稿');
    expect(e.runs, isEmpty);
    expect(e.currentFormat, italic);
    e.setSelection(const .collapsed(offset: 0));
    expect(e.currentFormat, const WinTextFormat());
    await t.pumpAndSettle();
  });

  testWidgets('格式不能切开代理对，清除不影响相邻文字，只读时不接受命令', (t) async {
    final e = await editor(t, 'A😀B');
    e.setSelection(const .new(baseOffset: 1, extentOffset: 2));
    e.toggle(.underline);
    expect(e.runs, const <WinTextRun>[.new(1, 3, .new(underline: true))]);
    e.selectAll();
    e.formatSelection((f) => f.withColor(const .new(0xff5060ff)));
    expect(e.runs, hasLength(3));
    e.setSelection(const .new(baseOffset: 1, extentOffset: 3));
    e.clearFormat();
    expect(e.runs.map((run) => (run.start, run.end)), [(0, 1), (3, 4)]);
    expect(e.clearFormat(), isFalse);
    final readOnly = await editor(t, e.text, readOnly: true);
    readOnly.selectAll();
    expect(readOnly.toggle(.bold), isFalse);
    expect(readOnly.clearFormat(), isFalse);
    await t.pumpAndSettle();
  });

  testWidgets('混合格式的随机区间切换对齐逐字参考，反复撤销与重做不漂移', (t) async {
    final e = await editor(t, 'abcdef\n' * 8);
    final model = List<WinTextFormat>.filled(e.text.length, const .new());
    final random = math.Random(1024);
    for (var step = 0; step < 120; step++) {
      final start = random.nextInt(model.length);
      final end = start + 1 + random.nextInt(model.length - start);
      final effect = WinTextEffect.values[random.nextInt(4)];
      final apply = !model.getRange(start, end).every((f) => f.has(effect));
      for (var i = start; i < end; i++) {
        model[i] = model[i].withEffect(effect, apply);
      }
      e.setSelection(.new(baseOffset: start, extentOffset: end));
      e.toggle(effect);
      if (step % 10 == 0) {
        expect(e.undo(), isTrue);
        expect(e.redo(), isTrue);
        await t.pump();
      }
      final actual = List<WinTextFormat>.filled(model.length, const .new());
      WinTextRun? previous;
      for (final run in e.runs) {
        if (previous != null) {
          expect(run.start, greaterThanOrEqualTo(previous.end));
          if (previous.end == run.start) expect(run.format, isNot(previous.format));
        }
        actual.fillRange(run.start, run.end, run.format);
        previous = run;
      }
      expect(actual, model, reason: '第 $step 步');
    }
    await t.pumpAndSettle();
  });

  testWidgets('重复行删除与撤销跟随原格式，同文换绑不得沿用上一份文档的字色', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> bind() {
      final model = ValueNotifier('AAA\nAAA');
      addTearDown(model.dispose);
      return t.pumpWidget(
        WinStage.build(
          RepaintBoundary(
            key: key,
            child: SizedBox(
              height: 84,
              child: WinRichEditBox(
                modelValue: model,
                initialRuns: const [
                  .new(0, 3, .new(color: .new(0xffff0000))),
                  .new(4, 7, .new(color: .new(0xff0000ff))),
                ],
              ),
            ),
          ),
        ),
      );
    }

    await bind();
    final state = t.state<WinRichEditBoxState>(find.byType(WinRichEditBox));
    Future<int> firstInk() async {
      await t.pumpAndSettle();
      final image = await Pixels.read(t, key);
      var score = 0;
      for (int y = 1; y < 20; y++) {
        for (int x = 2; x < 54; x++) {
          final pixel = image.rgba.getUint32(4 * (y * image.width + x));
          score += (pixel >> 24) - ((pixel >> 8) & 255);
        }
      }
      return score;
    }

    expect(await firstInk(), greaterThan(2000));
    state.replaceRange(0, 4, '');
    expect(state.runs.single.format.color, const Color(0xff0000ff));
    expect(await firstInk(), lessThan(-2000));
    state.undo();
    expect(await firstInk(), greaterThan(2000));
    await bind();
    expect(t.state(find.byType(WinRichEditBox)), same(state));
    expect(state.runs, isEmpty);
    expect(await firstInk(), closeTo(0, 100));
  });

  testWidgets('大号字符只撑高所在行，清除和撤销后光标几何随行距还原', (t) async {
    final e = await editor(t, '标题\n正文');
    Future<double> caret(int offset) async {
      e.setSelection(.collapsed(offset: offset));
      await t.pumpAndSettle();
      return e.caretGeometry.value!.height;
    }

    final base = await caret(4);
    e.setSelection(const .new(baseOffset: 0, extentOffset: 2));
    e.formatSelection((f) => f.withFont(null, 32));
    final large = await caret(1);
    expect(large, greaterThan(base * 1.8));
    expect(await caret(4), closeTo(base, .01));
    e.undo();
    expect(await caret(1), closeTo(base, .01));
    e.redo();
    expect(await caret(1), closeTo(large, .01));
  });
}
