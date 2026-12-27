import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/explorer/model.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late ExplorerModel model;
  late FileStore fs;
  Finder file(Entry item) => d.key('file-${item.id}');
  Future<void> setup(
    WidgetTester t, {
    String? location,
    Size size = const Size(1280, 768),
    double scale = 1,
    bool dark = false,
  }) async {
    d = DeskHarness(t, ExplorerApp.open, dark: dark);
    fs = d.session.files;
    await d.mount(size: size, scale: scale);
    final entry = location == null ? null : fs.resolve(location);
    if (location != null) expect(entry, isNotNull);
    d.session.launch(.explorer, file: entry);
    await d.settle();
    model = (d.window.child as ExplorerApp).model;
  }

  testWidgets('快速访问有常用文件夹与可打开的最近文件，进入目录再后退恢复选择', (t) async {
    await setup(t);
    expect(model.quick, isTrue);
    expect(file(fs.documents), findsOne);
    expect(file(fs.recent.first), findsOne);
    await d.save('explorer-quick');
    await d.click(file(fs.documents), twice: true);
    expect(model.folder, fs.documents);
    expect(find.byType(WinDetailsView), findsOne);
    expect(d.window.title, fs.documents.name);
    await d.save('explorer-documents');
    await d.click(d.key('explorer-back'));
    expect(model.quick, isTrue);
    expect(model.selected, [fs.documents]);
    await d.press(LogicalKeyboardKey.arrowRight, alt: true);
    expect(model.folder, fs.documents);
  });

  testWidgets('此电脑分组、容量与父级导航；折叠分组不切换路径', (t) async {
    await setup(t, location: '此电脑');
    expect(model.computer, isTrue);
    expect(find.byType(WinProgressBar), findsNWidgets(2));
    expect(file(fs.objects), findsOne);
    await d.save('explorer-pc');
    await d.click(file(fs.objects), twice: true);
    expect(model.folder, fs.objects);
    await d.click(d.key('explorer-up'));
    expect(model.folder, fs.computer);
    await d.click(d.key('section-文件夹'));
    expect(file(fs.documents), findsNothing);
    expect(model.computer, isTrue);
    await d.click(file(fs.system), twice: true);
    expect(model.folder, fs.system);
    await d.save('explorer-system');
    await d.click(d.key('explorer-up'));
    expect(model.computer, isTrue);
    expect(model.selected, [fs.system]);
  });

  testWidgets('地址栏、任意层级跳转、无效地址保留、搜索结果与 Esc 清除', (t) async {
    await setup(t);
    await d.press(LogicalKeyboardKey.keyL, ctrl: true);
    await d.type(r'D:\不存在', enter: true);
    expect(model.quick, isTrue);
    expect(t.widgetList<WinInput>(find.byType(WinInput)).where((w) => w.error), hasLength(1));
    await d.type(r'D:\工作资料\桌面应用', enter: true);
    expect(model.folder.name, '桌面应用');
    await d.save('explorer-path');
    await d.press(LogicalKeyboardKey.keyE, ctrl: true);
    await d.type('*.md');
    expect(model.rows.single.name, 'README.md');
    await d.save('explorer-search');
    await d.press(LogicalKeyboardKey.escape);
    expect(model.query, isEmpty);
    expect(model.rows.length, 4);
    await d.press(LogicalKeyboardKey.arrowUp, alt: true);
    expect(model.folder.name, '工作资料');
  });

  testWidgets('搜索工具组合筛选、切换递归、历史隐私、后退恢复范围和原选区', (t) async {
    await setup(t, location: '文档');
    final nested = fs.create(fs.documents.children.first, kind: .text, name: '会议待办.txt', text: '会议总结');
    final direct = fs.documents.children.firstWhere((e) => e.name == '待办事项.txt');
    await d.click(file(direct));
    await d.press(.keyF, ctrl: true);
    await d.type('待办', enter: true);
    expect(d.session.fileSearchHistory, ['待办']);
    expect(model.rows, containsAll([direct, nested]));
    await d.press(.f1, ctrl: true);
    await d.save('explorer-search-pinned');
    await d.click(d.key('ribbon-当前文件夹'));
    expect(model.rows, [direct]);
    await d.click(d.key('ribbon-种类'));
    await d.save('explorer-filters');
    await d.press(.home);
    await d.press(.arrowDown);
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(model.query, '待办 种类:文档');
    expect(model.visit.recursive, false);
    expect(model.rows, [direct]);
    await d.save('explorer-filtered');
    model.navigate(fs.downloads);
    model.back();
    await d.settle();
    expect(model.query, '待办 种类:文档');
    expect(model.visit.recursive, false);
    await d.click(d.key('ribbon-所有子文件夹'));
    expect(model.rows, containsAll([direct, nested]));
    await d.click(d.key('ribbon-关闭搜索'));
    expect(model.query, isEmpty);
    expect(model.selected, [direct]);
    expect(d.session.fileSearchHistory, ['待办 种类:文档', '待办']);
    d.session.clearSearchHistory();
    d.session.prefs.update((p) => p.keepSearchHistory = false);
    d.session.rememberFileSearch('不会记录');
    expect(d.session.fileSearchHistory, isEmpty);
  });

  testWidgets('单击即时选中，键盘和 Ctrl/Shift 范围选择，排序及切换布局保持文件身份', (t) async {
    await setup(t, location: '文档');
    final first = model.rows.first, second = model.rows[1];
    await d.click(file(first));
    expect(model.selected, [first]);
    await d.press(LogicalKeyboardKey.arrowDown, shift: true);
    expect(model.selected, [first, second]);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await d.click(file(first));
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(model.selected, [second]);
    await d.click(DeskLabels.text('大小'));
    expect(model.sort, FileColumn.size);
    expect(model.selected, [second]);
    await d.click(d.key('view-large'));
    expect(model.layout, ExplorerLayout.large);
    expect(model.selected, [second]);
    await d.save('explorer-icons');
    await d.press(LogicalKeyboardKey.keyA, ctrl: true);
    expect(model.count, model.rows.length);
  });

  testWidgets('展开功能区可以实际显示隐藏文件、扩展名和预览窗格', (t) async {
    await setup(t, location: '文档');
    final txt = fs.documents.children.firstWhere((e) => e.name == '待办事项.txt');
    await d.click(file(txt));
    await d.click(d.key('ribbon-tab-view'));
    await d.save('explorer-view');
    expect(find.byType(WinCheckbox), findsNWidgets(3));
    await d.click(find.byType(WinCheckbox).at(1));
    await d.click(find.byType(WinCheckbox).at(2));
    expect(model.prefs.showExtensions, isTrue);
    expect(model.rows.any((e) => e.hidden), isTrue);
    await d.click(DeskLabels.text('预览窗格'));
    expect(DeskLabels.text(txt.text), findsOne);
    await d.save('explorer-preview');
  });

  testWidgets('窄视口高文字倍率隐藏导航窗格，不影响切换视图和打开路径', (t) async {
    await setup(t, location: '此电脑', size: const Size(356, 376), scale: 1.55, dark: true);
    expect(find.byType(WinTree), findsNothing);
    await d.save('explorer-narrow');
    await d.press(LogicalKeyboardKey.keyD, alt: true);
    await d.type('文档', enter: true);
    expect(model.folder, fs.documents);
    await d.click(d.key('view-large'));
    await d.save('explorer-narrow-icons');
  });
}
