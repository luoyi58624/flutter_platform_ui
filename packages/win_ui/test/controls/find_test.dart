import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  test('全字匹配尊重 Unicode 字母、组合附标和下划线，缓存键包含大小写及匹配方式', () {
    final search = WinTextSearch(term: '文', replacement: r'$1', wholeWord: true);
    const body = '中文 文\n_文 文A 文。';
    expect(search.replaceAll(body), (
      r'中文 $1'
          '\n'
          r'_文 文A $1。',
      2,
    ));
    search.term = 'a';
    expect(search.replaceAll('a A a\u0301 a_5').$2, 2);
    search.matchCase = true;
    expect(search.replaceAll('a A a\u0301 a_5').$2, 1);
    search.wholeWord = false;
    expect(search.replaceAll('a A a\u0301 a_5').$2, 3);
    search.term = '😀';
    expect(search.next('X😀Y', const .collapsed(offset: 0)), const TextSelection(baseOffset: 1, extentOffset: 3));
    expect(search.selected('abc', const .new(baseOffset: 6, extentOffset: 8)), isFalse);
    search.term = '';
    expect(search.replaceAll(body), (body, 0));
  });

  Future<InputState> open(WidgetTester t, {bool replace = false, bool readOnly = false, double scale = 1}) async {
    final key = GlobalKey<InputState>();
    final query = WinTextSearch(term: 'one', replacement: '替');
    await t.pumpWidget(
      WinStage.build(
        Column(
          mainAxisSize: .min,
          children: [
            SizedBox(
              height: 110,
              child: WinTextEditor(key: key, value: 'one One other', readOnly: readOnly),
            ),
            Builder(
              builder: (context) => WinButton(
                child: '查找',
                onTap: (_) =>
                    WinFindReplaceDialog.show(context, editor: key.currentState!, search: query, replace: replace),
              ),
            ),
          ],
        ),
        animations: false,
        scale: scale,
      ),
    );
    await t.pumpAndSettle();
    key.currentState!.setSelection(const .collapsed(offset: 0));
    await t.tap(find.byType(WinButton));
    await t.pumpAndSettle();
    return key.currentState!;
  }

  Future<void> alt(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyDownEvent(.altLeft);
    await t.sendKeyEvent(key);
    await t.sendKeyUpEvent(.altLeft);
    await t.pumpAndSettle();
  }

  testWidgets('175% 查找框按 EM_GETRECT 保留 4、3 物理像素起点，选区高 28，按钮缩进一个像素', (t) async {
    addTearDown(t.view.reset);
    const dpi = 1.75;
    t.view.devicePixelRatio = dpi;
    t.view.physicalSize = const Size(790, 620) * dpi;
    final boundary = GlobalKey();
    final editor = GlobalKey<InputState>();
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: WinStage.build(
          Column(
            mainAxisSize: .min,
            children: [
              WinInput(key: editor),
              Builder(
                builder: (context) => WinButton(
                  child: '查找',
                  onTap: (_) => WinFindReplaceDialog.show(
                    context,
                    editor: editor.currentState!,
                    search: WinTextSearch(term: '   '),
                  ),
                ),
              ),
            ],
          ),
          animations: false,
        ),
      ),
    );
    await t.tap(find.byType(WinButton));
    await t.pumpAndSettle();
    final bounds = t.getRect(find.byType(WinDialog)).deflate(1);
    final left = (bounds.left * dpi).round();
    final top = ((bounds.top + 30) * dpi).round();
    final pixels = await Pixels.read(t, boundary);
    pixels.check(left + 156, top + 28, 0xffffff);
    pixels.check(left + 157, top + 27, 0xffffff);
    pixels.check(left + 157, top + 28, 0x0078d7);
    pixels.check(left + 157, top + 55, 0x0078d7);
    pixels.check(left + 157, top + 56, 0xffffff);
    pixels.check(left + 618, top + 19, 0xf0f0f0);
    pixels.check(left + 619, top + 19, 0x0078d7);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('FindTextW 和 ReplaceTextW 的客户区尺寸，Enter 不丢焦点，F3 在同一份正文中前进', (t) async {
    addTearDown(t.view.reset);
    for (final (ratio, replace, w, h) in [
      (1.0, false, 427, 157),
      (1.75, false, 793, 259),
      (1.0, true, 403, 200),
      (1.75, true, 748, 329),
    ]) {
      t.view.devicePixelRatio = ratio;
      t.view.physicalSize = const Size(820, 610) * ratio;
      final editor = await open(t, replace: replace);
      final box = t.getRect(find.byType(WinDialog));
      expect((box.width - 2) * ratio, closeTo(w, .01));
      expect((box.height - 32) * ratio, closeTo(h, .01));
      final input = t.state<InputState>(find.byType(WinInput).first);
      expect(input.selection.end, 3);
      await t.sendKeyEvent(.enter);
      await t.pumpAndSettle();
      expect(editor.selection.start, 0);
      expect(input.focused, isTrue);
      await t.sendKeyEvent(.f3);
      await t.pumpAndSettle();
      expect(editor.selection.start, 4);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
    }
  });

  testWidgets('Alt+P 修改替换内容，Alt+A 只产生一步撤销；只读正文回退查找窗口', (t) async {
    final editor = await open(t, replace: true);
    await alt(t, .keyP);
    expect(t.state<InputState>(find.byType(WinInput).last).focused, isTrue);
    t.testTextInput.enterText(r'$1');
    await t.pumpAndSettle();
    await alt(t, .keyA);
    expect(editor.text, r'$1 $1 other');
    editor.undo();
    expect(editor.text, 'one One other');
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    await open(t, replace: true, readOnly: true, scale: 1.7);
    expect(find.byType(WinInput), findsOne);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
