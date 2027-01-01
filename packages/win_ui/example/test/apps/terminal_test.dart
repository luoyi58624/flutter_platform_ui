import 'package:core_widgets/cores.dart' show SelectionArea;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/console.dart';
import 'package:win_example/src/apps/terminal.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';

void main() {
  WindowContent open(DesktopSession s, AppInstance i) =>
      i.app == .terminal ? TerminalApp.open(s, i) : const WindowContent(child: SizedBox.shrink());

  group('解释器', () {
    late DesktopSession s;
    late FileStore fs;
    late VirtualConsole cmd;
    setUp(() {
      s = DesktopSession(buildContent: open);
      fs = s.files;
      cmd = VirtualConsole(s);
    });
    tearDown(() => s.dispose());
    String last() => cmd.transcript.trimRight().split('\n').last;

    test('引号、相对路径、通配符、追加并保留文件身份，复制重名不得覆盖', () {
      expect(cmd.folder, fs.profile);
      expect(VirtualConsole(s, start: fs.quick).folder, fs.profile);
      expect(VirtualConsole(s, start: fs.computer).folder, fs.profile);
      cmd
        ..submit('mkdir "a b"')
        ..submit('cd "a b"')
        ..submit('echo 哈喽 > "中文 A.txt"')
        ..submit('echo 测试 >> "中文 A.txt"');
      final folder = fs.resolve('a b', from: fs.profile)!;
      expect(cmd.folder, folder);
      final doc = folder.children.single;
      expect(doc.text, '哈喽\r\n测试\r\n');
      cmd.submit('echo 覆盖 > "中文 A.txt"');
      expect(last(), contains('只可追加'));
      expect(doc.text, startsWith('哈喽'));
      cmd.submit('type "中文 A.txt"');
      expect(last(), '测试');
      cmd.submit('COPY "中文 A.txt" next.md');
      expect(last(), contains('已复制'));
      expect(folder.children.last.text, doc.text);
      cmd.submit('copy "中文 A.txt" next.md');
      expect(last(), '目标文件已存在。');
      cmd.submit('dir /b *.t?t');
      expect(last(), '中文 A.txt');
      cmd.submit('dir /b *.MD');
      expect(last(), 'next.md');
      expect(cmd.complete('type 中'), ['type "中文 A.txt"']);
      expect(cmd.complete('cd "中'), isEmpty);
      expect(cmd.complete('ti'), ['time', 'title']);
      cmd.submit('cd..');
      expect(cmd.folder, fs.profile);
      expect(cmd.complete('cd a'), ['cd "a b"']);
      expect(cmd.complete(r'type "a b\中'), [r'type "a b\中文 A.txt"']);
    });

    test('拷贝或跨盘移动同时改名只产生一次撤销，回收当前文件夹后回到用户目录', () {
      cmd
        ..submit('md 项目')
        ..submit('cd 项目')
        ..submit('echo hello > test.txt')
        ..submit(r'copy test.txt D:\a.txt');
      final folder = cmd.folder;
      final doc = folder.children.single;
      final copy = fs.resolve(r'D:\a.txt')!;
      expect(copy, isNot(same(doc)));
      expect(copy.text, doc.text);
      fs.undo();
      expect(fs.available(copy), false);
      expect(folder.children.single, doc);
      cmd.submit(r'move test.txt D:\b.txt');
      expect(fs.resolve(r'D:\b.txt'), same(doc));
      fs.undo();
      expect(doc.parent, folder);
      expect(doc.name, 'test.txt');
      cmd.submit('ren test.txt note.md');
      expect(doc.name, 'note.md');
      cmd.submit('del note.md');
      expect(doc.inTrash, true);
      fs.recycleItems([folder]);
      expect(cmd.folder, fs.profile);
      cmd.submit('D:');
      expect(cmd.folder, fs.data);
      cmd.submit('cd..');
      expect(cmd.folder, fs.data);
      cmd.submit(r'cd /D C:\Windows\System32');
      expect(cmd.folder.name, 'System32');
      cmd.submit('cd\\');
      expect(cmd.folder, fs.system);
    });

    test('不解释链式指令、通配删除、系统变量和外部脚本，查询隐藏文件需显式开关', () {
      cmd.submit('dir /b');
      expect(cmd.transcript, isNot(contains('AppData')));
      cmd.submit('dir /b /a');
      expect(cmd.transcript, contains('AppData'));
      final before = fs.profile.count;
      for (final input in ['foo.cmd', 'md xx | dir', 'md xx & md yy', 'echo hello > zz.txt > yy', 'cd "bad', 'del *']) {
        expect(cmd.submit(input), false);
      }
      expect(fs.profile.count, before);
      expect(s.instances, isEmpty);
      cmd.submit('echo %PATH%');
      expect(last(), '%PATH%');
      cmd.submit('title 测试命令');
      expect(cmd.title, '测试命令');
      cmd.submit('color 0A');
      cmd.submit('color aa');
      expect(cmd.color, 10);
      cmd.submit('color');
      expect(cmd.color, 7);
      cmd.submit('cls');
      expect(cmd.transcript, isEmpty);
      cmd.interrupt('echo test');
      expect(last(), endsWith('test^C'));
      for (var i = 0; i < 170; i++) {
        cmd.submit('echo $i');
      }
      expect(cmd.transcript, isNot(contains('^C')));
      cmd.submit('echo ${'x' * 52000}');
      expect(cmd.transcript.length, lessThanOrEqualTo(48000));
      expect(cmd.submit('EXIT'), true);
    });
  });

  late DeskHarness d;
  late DesktopSession s;
  late VirtualConsole cmd;
  Future<void> setup(WidgetTester t, {bool narrow = false}) async {
    d = DeskHarness(t, open, dark: narrow);
    await d.mount(size: narrow ? const Size(320, 352) : const Size(1140, 711), scale: narrow ? 2 : 1);
    s = d.session;
    cmd = (s.launch(.terminal).child as TerminalApp).console;
    await d.settle();
  }

  Future<void> send(String line) => d.type(line, enter: true);

  testWidgets('录入命令，Tab 补全、历史编辑、中断、标题修改后可向资源管理器发起导航', (t) async {
    await setup(t);
    await d.save('terminal-start');
    await send('title 工程清单');
    expect(d.window.title, '工程清单');
    await send('cd Documents');
    expect(cmd.folder, s.files.documents);
    await send('dir');
    await d.save('terminal-dir');
    await d.type('type 待');
    await d.press(.tab);
    expect(t.testTextInput.editingState!['text'], 'type 待办事项.txt');
    await d.press(.enter);
    expect(cmd.transcript, contains('type 待办事项.txt'));
    await d.press(.arrowUp);
    await d.press(.keyC, ctrl: true);
    expect(cmd.transcript, contains('type 待办事项.txt^C'));
    await send('color 0a');
    await d.save('terminal-color');
    await send('explorer .');
    expect(s.running(.explorer).single.file, s.files.documents);
    expect(d.window, s.running(.explorer).single.window);
    d.window.close();
    await d.settle();
    await send('exit');
    expect(s.instances, isEmpty);
  });

  testWidgets('命令提示符与其他窗口共享文件但不共享工作目录、标题与历史', (t) async {
    await setup(t);
    await send('md Demo');
    await send('cd demo');
    await send('echo 你好 > note.txt');
    final file = cmd.folder.children.single;
    await send('start note.txt');
    expect(s.running(.notepad).single.file, file);
    d.window.close();
    await d.settle();
    final second = (s.launch(.terminal, newWindow: true).child as TerminalApp).console;
    await d.settle();
    expect(second.folder, s.files.profile);
    await d.press(.arrowUp);
    expect(t.testTextInput.editingState?['text'] ?? '', isEmpty);
    await send(r'type Demo\note.txt');
    expect(second.transcript, contains('你好'));
    await send('title 副本');
    expect(cmd.title, '命令提示符');
    await send('exit');
    expect(s.running(.terminal), hasLength(1));
    await send('del note.txt');
    expect(file.inTrash, true);
  });

  testWidgets('资源管理器地址栏执行 cmd 继承当前目录；同名目录优先导航，关闭终端可继续修改地址', (t) async {
    d = DeskHarness(t, (s, i) => i.app == .explorer ? ExplorerApp.open(s, i) : open(s, i));
    await d.mount();
    s = d.session;
    final dir = s.files.documents;
    final win = s.launch(.explorer, file: dir);
    await d.settle();
    await d.press(.keyL, ctrl: true);
    await send('cmd.exe');
    expect((d.window.child as TerminalApp).console.folder, dir);
    await send('md cmd');
    await send('exit');
    expect(d.window, win);
    await d.press(.keyL, ctrl: true);
    await send('cmd');
    expect(s.instances.single.file!.name, 'cmd');
    expect(d.window, win);
  });

  testWidgets('窄屏大字下长路径提示符换行，帮助滚到底部，选中输出与清屏后可继续输入', (t) async {
    await setup(t, narrow: true);
    await send(r'cd C:\Windows\System32');
    await send('help');
    final view = t.state<ScrollState>(
      find.descendant(of: d.key('terminal-viewport'), matching: find.byType(Scroll)).first,
    );
    expect(view.offset, greaterThan(0));
    expect(view.extentAfter, 0);
    await d.save('terminal-help-compact');
    final menu = t.widget<ContextMenu>(
      find.ancestor(of: find.byType(WinCommandLine), matching: find.byType(ContextMenu)).first,
    );
    menu.getMenus!().firstWhere((m) => m.title == '全选输出').onPressed!();
    await d.settle();
    final output = find.descendant(of: find.byType(TerminalApp), matching: find.byType(SelectionArea));
    expect(t.widget<SelectionArea>(output).controller!.text, startsWith('Microsoft Windows'));
    menu.getMenus!().firstWhere((m) => m.title == '清屏').onPressed!();
    await d.settle();
    expect(cmd.transcript, isEmpty);
    await send('echo 下一条');
    expect(cmd.transcript, contains('下一条'));
  });
}
