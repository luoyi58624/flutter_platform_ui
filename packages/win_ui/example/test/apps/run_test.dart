import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/notepad.dart';
import 'package:win_example/src/apps/run.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late DesktopSession s;
  late WinWindow run;
  Future<void> setup(WidgetTester t, {bool narrow = false, bool task = false}) async {
    d = DeskHarness(
      t,
      (s, i) => switch (i.app) {
        .run => RunApp.open(s, i),
        .notepad => NotepadApp.open(s, i),
        .explorer => ExplorerApp.open(s, i),
        _ => WindowContent(child: Text(i.app.title)),
      },
      dark: narrow,
    );
    s = d.session;
    await d.mount(size: narrow ? const Size(320, 348) : const Size(950, 575), scale: narrow ? 2 : 1);
    run = s.launch(.run, page: task ? 'new-task' : null);
    await d.settle();
  }

  Finder button(String caption) => find.byWidgetPredicate((w) => w is WinButton && w.child == caption);

  testWidgets('新建任务和运行可来回切换，找不到命令保留输入和焦点，不污染历史', (t) async {
    await setup(t, task: true);
    expect(run.title, '新建任务');
    expect(d.button('最大化'), findsNothing);
    expect(t.widget<WinButton>(d.key('run-ok')).disabled, true);
    await d.type('未知文件.exe');
    await d.save('run-new-task');
    expect(s.launch(.run), run);
    await d.settle();
    expect(run.title, '运行');
    expect(t.state<InputState>(find.byType(WinInput)).selection.textInside('未知文件.exe'), '未知文件.exe');
    await d.press(.enter);
    expect(find.byType(WinDialog), findsOne);
    expect(s.runHistory, isEmpty);
    await d.click(button('确定').last);
    await d.type('taskmgr', enter: true);
    expect(run.closed, true);
    expect(s.running(.tasks).single.window.active, true);
    expect(s.runHistory, ['taskmgr']);
  });

  testWidgets('历史只回填，Esc 先关候选；引用路径和 explorer 定位只在虚拟磁盘上生效', (t) async {
    await setup(t);
    final file = s.files.resolve(r'文档\阅读笔记.md')!;
    const first = r'notepad.exe "文档\阅读笔记.md"';
    s.runHistory.addAll([first, 'taskmgr', 'calc']);
    await d.press(.f4);
    await d.save('run-history');
    await d.press(.escape);
    expect(run.closed, false);
    await d.press(.f4);
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(run.closed, false);
    expect(t.state<InputState>(find.byType(WinInput)).text, first);
    await d.press(.enter);
    expect(run.closed, true);
    expect(s.running(.notepad).single.file, file);
    expect(s.runHistory, [first, 'taskmgr', 'calc']);
    expect(s.execute(r'explorer /select,"文档\阅读笔记.md"'), true);
    await d.settle();
    expect(t.widget<ExplorerApp>(find.byType(ExplorerApp)).model.selected, [file]);
    expect(s.execute(r'explorer /select,文档\会议纪要'), true);
    await d.settle();
    final models = t.widgetList<ExplorerApp>(find.byType(ExplorerApp)).map((a) => a.model);
    expect(models.any((m) => m.selected.single.name == '会议纪要'), true);
    expect(s.execute(r'notepad 文档'), false);
    expect(s.execute(r'notepad /select,文档\阅读笔记.md'), false);
  });

  testWidgets('浏览虚拟程序返回完整路径，确认前不启动，关闭搜索历史后不记录', (t) async {
    await setup(t);
    s.prefs.update((p) => p.keepSearchHistory = false);
    await d.click(d.key('run-browse'));
    final app = s.applicationFile(.notepad)!;
    await d.click(d.key('file-${app.id}'), twice: true);
    expect(t.state<InputState>(find.byType(WinInput)).text.toLowerCase(), app.path.toLowerCase());
    expect(s.running(.notepad), isEmpty);
    await d.save('run-browse');
    await d.click(d.key('run-ok'));
    expect(run.closed, true);
    expect(s.running(.notepad), hasLength(1));
    expect(s.runHistory, isEmpty);
  });

  testWidgets('高倍率小屏运行框可以提交设置链接，关闭只作用于此窗口', (t) async {
    await setup(t, narrow: true);
    await d.type('ms-settings:network-wifi');
    expect(d.key('run-ok').hitTestable(), findsOne);
    expect(d.key('run-browse').hitTestable(), findsOne);
    await d.save('run-narrow');
    await d.press(.enter);
    expect(run.closed, true);
    final task = s.running(.settings).single;
    expect(task.route.value, 'wifi');
    s.launch(.run);
    await d.settle();
    await d.press(.escape);
    expect(s.running(.run), isEmpty);
    expect(task.window.active, true);
  });
}
