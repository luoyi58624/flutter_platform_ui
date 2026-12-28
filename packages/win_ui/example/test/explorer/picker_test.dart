import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/workspace.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/explorer/model.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late FileStore fs;
  late BuildContext parent;

  Future<void> setup(WidgetTester t, {bool narrow = false}) async {
    d = DeskHarness(t, ExplorerApp.open, dark: narrow);
    await d.mount(size: narrow ? const Size(320, 335) : const Size(1120, 720), scale: narrow ? 2 : 1);
    fs = d.session.files;
    parent = t.element(find.byType(DesktopWorkspace));
  }

  Finder item(Entry file) => d.key('file-${file.id}');
  ExplorerModel current(WidgetTester t) => t.widget<ExplorerApp>(find.byType(ExplorerApp)).model;
  Finder input() => find.byWidgetPredicate((w) => w is WinInput && w.focusNode?.debugLabel == '文件名称');

  testWidgets('打开面板浏览、在当前文件夹搜索，双击只传回虚拟文件不启动新窗口', (t) async {
    await setup(t);
    d.session.prefs.singleClick = true;
    final future = VirtualFileDialog.open(parent, filter: .text);
    await d.settle();
    final model = current(t);
    expect(model.folder, fs.documents);
    expect(model.rows.any((e) => e.kind == .sheet), false);
    expect(model.rows.any((e) => e.kind == .text), true);
    final meeting = fs.resolve(r'文档\会议纪要')!;
    await d.click(item(meeting));
    expect(model.selected, [meeting]);
    await d.press(.arrowDown, shift: true);
    expect(model.count, 1);
    await d.save('picker-open');
    await d.press(.keyF, ctrl: true);
    await d.type('周会');
    final target = model.rows.single;
    await d.press(.escape);
    expect(model.searching, false);
    await d.click(item(meeting), twice: true);
    expect(model.folder, meeting);
    await d.click(item(target), twice: true);
    expect(find.byType(WinDialog), findsNothing);
    expect(await future, target);
    expect(d.session.windows.active, isNull);
  });

  testWidgets('另存为默认扩展名与相对路径，新建后全桌面可见，取消不会创建文件', (t) async {
    await setup(t);
    final future = VirtualFileDialog.saveText(parent, '一二三');
    await d.settle();
    await d.type(r'会议纪要\技术交流');
    fs.create(fs.documents, name: '新的会议');
    await d.settle();
    await d.save('picker-save');
    await d.press(.enter);
    expect(find.byType(WinDialog), findsNothing);
    final saved = await future;
    expect(saved, fs.resolve(r'文档\会议纪要\技术交流.txt'));
    expect(saved!.text, '一二三');
    final next = VirtualFileDialog.saveText(parent, '不会写入');
    await d.settle();
    await d.type('要取消');
    await d.click(d.key('picker-cancel'));
    expect(await next, isNull);
    expect(fs.resolve(r'文档\要取消.txt'), isNull);
  });

  testWidgets('保留名、非文本覆盖、撤销确认和确认期间的并发修改均不会损坏原文', (t) async {
    await setup(t);
    final original = fs.resolve(r'文档\待办事项.txt')!;
    final saved = original.text;
    final future = VirtualFileDialog.saveText(parent, '新正文');
    await d.settle();
    for (final name in ['con', '旅行计划.docx', '无效路径/第二段']) {
      await d.click(input());
      await d.type(name, enter: true);
      expect(find.byType(WinDialog), findsNWidgets(2));
      await d.press(.escape);
    }
    await d.click(item(original));
    await d.click(d.key('picker-submit'));
    expect(DeskLabels.text('确认另存为'), findsOne);
    await d.save('picker-replace');
    await d.press(.escape);
    expect(original.text, saved);
    await d.click(d.key('picker-submit'));
    fs.save(original, '更高版本');
    await d.settle();
    await d.click(find.byWidgetPredicate((w) => w is WinButton && w.child == '是(Y)'));
    expect(DeskLabels.containing('目标已发生更改'), findsOne);
    await d.press(.escape);
    expect(original.text, '更高版本');
    await d.click(d.key('picker-submit'));
    await d.click(find.byWidgetPredicate((w) => w is WinButton && w.child == '是(Y)'));
    expect(await future, original);
    expect(original.text, '新正文');
    fs.undo();
    expect(original.text, '更高版本');
  });

  testWidgets('选择文件夹支持地址栏、新建目录和回车改名，文件不会混入目录列表', (t) async {
    await setup(t);
    final future = VirtualFileDialog.folder(parent);
    await d.settle();
    expect(current(t).rows.every((e) => e.folder), true);
    await d.press(.keyL, ctrl: true);
    await d.type('下载', enter: true);
    expect(current(t).folder, fs.downloads);
    await d.click(d.key('picker-new-folder'));
    final location = current(t).folder;
    await d.type('工作文件', enter: true);
    final created = fs.resolve('工作文件', from: location);
    expect(created, isNotNull);
    await d.click(d.key('picker-submit'));
    expect(await future, created);
  });

  testWidgets('隐藏扩展名下可按名称打开，变更文件类型立即重筛，磁盘别名不截走文件名', (t) async {
    await setup(t);
    final open = VirtualFileDialog.open(parent, filter: .text);
    await d.settle();
    final model = current(t);
    final sheet = fs.resolve(r'文档\家庭月度预算.xlsx')!;
    expect(model.rows, isNot(contains(sheet)));
    await d.click(d.key('picker-type'));
    await d.click(find.byKey(const ValueKey(FileFilter.all)));
    expect(model.rows, contains(sheet));
    await d.click(d.key('picker-type'));
    await d.click(find.byKey(const ValueKey(FileFilter.text)));
    await d.click(input());
    await d.type('待办事项', enter: true);
    expect(find.byType(WinDialog), findsNothing);
    expect(await open, fs.resolve(r'文档\待办事项.txt'));
    final save = VirtualFileDialog.saveText(parent, '本地草稿');
    await d.settle();
    await d.type('c', enter: true);
    expect(find.byType(WinDialog), findsNothing);
    expect(await save, fs.resolve(r'文档\c.txt'));
  });

  testWidgets('可移动磁盘拔出后不再接受断开的文件；Esc 不清除虚拟剪贴板', (t) async {
    await setup(t);
    fs.insertCard(true);
    fs.copy([fs.documents.children.last]);
    final future = VirtualFileDialog.open(parent, start: fs.card);
    await d.settle();
    expect(current(t).folder, fs.card);
    fs.insertCard(false);
    await d.settle();
    final model = current(t);
    expect(model.folder, model.home);
    await d.click(item(fs.documents));
    await d.press(.escape);
    expect(find.byType(WinDialog), findsNothing);
    expect(await future, isNull);
    expect(fs.clipboard, isNotEmpty);
  });

  testWidgets('320 像素暗色窗口、二倍字号可输入路径并提交，树与工具不挤压编辑区', (t) async {
    await setup(t, narrow: true);
    final future = VirtualFileDialog.open(parent, filter: .text);
    await d.settle();
    expect(find.byType(WinTree), findsNothing);
    await d.type(r'文档\待办事项.txt');
    await d.save('picker-narrow');
    await d.click(d.key('picker-submit'));
    expect(find.byType(WinDialog), findsNothing);
    expect(await future, fs.resolve(r'文档\待办事项.txt'));
  });
}
