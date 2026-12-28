import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/document.dart';
import 'package:win_example/src/apps/notepad.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  test('文本的 CRLF、末尾空行、代理对、字面量替换、反向查找和循环', () {
    final source = PlainText('一\r\n😀好\r\n');
    expect(source.text, '一\n😀好\n');
    expect(source.position(source.text, 4), (2, 2));
    expect(source.index(source.text), 3);
    expect(source.lineStart(source.text, 3), source.text.length);
    expect(source.encode('行一\n二'), '行一\r\n二');
    expect(PlainText('Unix\n').encode('a\n'), 'a\n');
    final search = WinTextSearch()
      ..term = 'a.'
      ..replacement = r'$1';
    const body = 'a. af A.';
    final next = search.next(body, const TextSelection.collapsed(offset: 0))!;
    expect(next.start, 0);
    expect(search.selected(body, next), true);
    expect(search.next(body, next)!.start, 6);
    expect(search.next(body, next, backwards: true)!.start, 6);
    expect(search.replaceAll(body), (r'$1 af $1', 2));
    search
      ..wrap = false
      ..matchCase = true;
    expect(search.next(body, next), isNull);
    expect(search.next(body, next, backwards: true), isNull);
    expect(search.replaceAll(body), (r'$1 af A.', 1));
  });

  late DeskHarness d;
  late FileStore files;
  late WinWindow window;
  Finder button(String caption) => find.byWidgetPredicate((w) => w is WinButton && w.child == caption);
  Future<void> setup(WidgetTester t, {bool narrow = false, String? path}) async {
    d = DeskHarness(t, NotepadApp.open, dark: narrow);
    await d.mount(size: narrow ? const Size(320, 332) : const Size(1070, 680), scale: narrow ? 2 : 1);
    files = d.session.files;
    window = d.session.launch(.notepad, file: path == null ? null : files.resolve(path)!);
    await d.settle();
  }

  InputState editor() => d.t.state<InputState>(find.byType(WinTextEditor));

  testWidgets('记事本选区右键使用中文编辑命令；Alt+F 接管后不叠两张菜单，退出回到原选区', (t) async {
    await setup(t);
    await d.type('hello world');
    const selection = TextSelection(baseOffset: 0, extentOffset: 5);
    final point = t.getTopLeft(find.byType(WinTextEditor)) + const Offset(20, 9);
    final menu = find.byType(WinMenu);
    editor().setSelection(selection);
    await d.settle();
    await t.tapAt(point, kind: .mouse, buttons: kSecondaryMouseButton);
    await d.settle();
    expect(t.widget<WinMenu>(menu).items.map((i) => i.title), ['剪切(T)', '复制(C)', '粘贴(P)', null, '全选(A)']);
    await d.save('notepad-selection');
    await d.press(.keyF, alt: true);
    expect(menu, findsOneWidget);
    expect(t.widget<WinMenu>(menu).items.first.title, '新建(N)');
    await d.press(.escape);
    await d.press(.escape);
    expect(menu, findsNothing);
    expect(editor().selection, selection);
    expect(editor().focused, isTrue);
    await t.tapAt(point, kind: .mouse, buttons: kSecondaryMouseButton);
    await d.settle();
    await d.press(.keyA);
    expect(menu, findsNothing);
    expect(editor().selection.textInside(editor().text), 'hello world');
    expect(editor().focused, isTrue);
  }, variant: TargetPlatformVariant.only(.windows));

  testWidgets('从无标题创建 UTF-8 文档；另存为、撤销与标题星号、重命名和窗口关闭同步', (t) async {
    await setup(t);
    expect(editor().focused, true);
    await d.type('下周计划\n一、整理文档。\n二、确认演示时间。');
    expect(window.title, '*无标题 - 记事本');
    expect(DeskLabels.text('第 3 行，第 10 列'), findsOne);
    await d.save('notepad');
    await d.press(.keyS, ctrl: true);
    expect(find.byType(WinDialog), findsOne);
    await d.type('安排', enter: true);
    final item = files.resolve(r'文档\安排.txt')!;
    expect(item.text, '下周计划\r\n一、整理文档。\r\n二、确认演示时间。');
    expect((window.id as AppInstance).file, item);
    expect(window.title, '安排.txt - 记事本');
    await d.press(.keyZ, ctrl: true);
    expect(window.title, startsWith('*'));
    await d.press(.keyY, ctrl: true);
    expect(window.title, '安排.txt - 记事本');
    files.rename(item, '下周.txt');
    await d.settle();
    expect(window.title, '下周.txt - 记事本');
    expect(window.close(), true);
    await d.settle();
  });

  testWidgets('查找定位、F3 循环、全部替换可整步撤销，转到最后一行和缩放快捷键直接可用', (t) async {
    await setup(t);
    await d.type('One two\none three\nONE.');
    editor().setSelection(const TextSelection.collapsed(offset: 0));
    await d.press(.keyF, ctrl: true);
    await d.type('one');
    await d.click(d.key('note-next'));
    expect(editor().selection.start, 0);
    await d.press(.escape);
    await d.press(.f3);
    expect(editor().selection.start, 8);
    await d.press(.f3, shift: true);
    expect(editor().selection.start, 0);
    await d.press(.keyH, ctrl: true);
    await d.click(d.key('note-replacement'));
    await d.type('新');
    await d.click(d.key('note-all'));
    await d.save('notepad-replace');
    expect(editor().text, '新 two\n新 three\n新.');
    expect(DeskLabels.text('已替换 3 处。'), findsOne);
    await d.press(.escape);
    await d.press(.keyZ, ctrl: true);
    expect(editor().text, 'One two\none three\nONE.');
    await d.press(.keyG, ctrl: true);
    await d.type('9', enter: true);
    expect(DeskLabels.text('请输入 1 到 3 之间的行号。'), findsOne);
    await d.type('3', enter: true);
    expect(editor().selection.start, 18);
    await d.press(.equal, ctrl: true);
    expect(DeskLabels.text('110%'), findsOne);
    await d.press(.digit0, ctrl: true);
    expect(DeskLabels.text('100%'), findsOne);
    await d.press(.f5);
    expect(editor().text, contains('15:26 2026/12/15'));
  });

  testWidgets('打开新文件时撤销、键盘与菜单状态不沿用；外部冲突重检后才能写入', (t) async {
    await setup(t);
    await d.type('旧的草稿');
    await d.press(.keyO, ctrl: true);
    await d.click(d.key('note-discard'));
    await d.type('阅读笔记.md', enter: true);
    final item = files.resolve(r'文档\阅读笔记.md')!;
    expect(editor().text, PlainText.normalize(item.text));
    expect(editor().canUndo, false);
    expect(editor().focused, true);
    await d.type('我的草稿');
    files.save(item, '外部版本');
    await d.settle();
    await d.press(.keyS, ctrl: true);
    expect(find.byType(WinDialog), findsOne);
    files.save(item, '对话期间的更新');
    await d.settle();
    await d.click(button('替换'));
    expect(item.text, '对话期间的更新');
    expect(window.title, startsWith('*'));
    await d.click(button('确定'));
    await d.press(.keyS, ctrl: true);
    await d.click(button('替换'));
    expect(item.text, '我的草稿');
    expect(window.title, '阅读笔记.md - 记事本');
  });

  testWidgets('关闭、保存对话取消、重启检查多窗口草稿均不丢内容', (t) async {
    await setup(t);
    await d.type('不要丢失');
    expect(window.close(), false);
    expect(window.close(), false);
    await d.settle();
    expect(find.byType(WinDialog), findsOne);
    await d.click(d.key('note-keep'));
    await d.press(.escape);
    expect(window.closed, false);
    expect(editor().text, '不要丢失');
    await d.press(.keyN, ctrl: true, shift: true);
    expect(d.session.running(.notepad), hasLength(2));
    await d.type('另一份文档');
    final power = d.session.requestPower(t.element(find.byType(NotepadApp).first));
    await d.settle();
    await d.click(button('重启'));
    await d.click(d.key('note-discard'));
    await d.click(d.key('note-cancel'));
    expect(await power, false);
    final texts = t.stateList<InputState>(find.byType(WinTextEditor)).map((s) => s.text);
    expect(texts, unorderedEquals(['不要丢失', '另一份文档']));
    expect(window.closed, false);
  });

  testWidgets('插入带 Windows 换行的内容，保存不会重叠换行或留下未保存星号', (t) async {
    await setup(t, path: r'文档\阅读笔记.md');
    editor().selectAll();
    editor().insertText('甲\r\n乙\r\n');
    await d.settle();
    await d.press(.keyS, ctrl: true);
    expect((window.id as AppInstance).file!.text, '甲\r\n乙\r\n');
    expect(window.title, '阅读笔记.md - 记事本');
    expect(window.close(), true);
    await d.settle();
  });

  testWidgets('小窗替换连续输入，校验、取消、未保存提示能退出', (t) async {
    await setup(t, narrow: true);
    await d.type('甲乙丙');
    await d.press(.keyH, ctrl: true);
    await d.type('乙', enter: true);
    expect(editor().selection.start, 1);
    await d.type('丙', enter: true);
    expect(editor().selection.start, 2);
    await d.save('notepad-dialog-small');
    await d.press(.escape);
    expect(window.close(), false);
    await d.settle();
    await d.save('notepad-close-small');
    await d.press(.escape);
    expect(window.closed, false);
  });

  testWidgets('小窗双倍字号下可以保存已移除文件的副本，不复活原路径', (t) async {
    await setup(t, narrow: true, path: r'文档\阅读笔记.md');
    final original = (window.id as AppInstance).file!;
    files.recycleItems([original]);
    await d.settle();
    await d.type('保留这段文字');
    await d.save('notepad-dark-narrow');
    await d.press(.keyS, ctrl: true);
    await d.type('恢复', enter: true);
    expect(files.available(original), false);
    expect((window.id as AppInstance).file!.text, '保留这段文字');
    expect(window.title, '恢复.txt - 记事本');
  });
}
