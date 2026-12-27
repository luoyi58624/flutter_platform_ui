import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/explorer/model.dart';
import 'package:win_example/src/files/commands.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late FileStore fs;
  late ExplorerModel model;
  late WinWindow left;
  Finder file(Entry item) => d.key('file-${item.id}');
  Finder editor() => find.byType(FileNameEditor);
  WinContextMenu openMenu() => d.t
      .widgetList<WinContextMenu>(find.byType(WinContextMenu))
      .singleWhere((w) => w.popupKey?.currentState?.isOpen == true);
  Future<void> setup(WidgetTester t, {bool pair = false}) async {
    d = DeskHarness(t, ExplorerApp.open);
    fs = d.session.files;
    await d.mount(size: pair ? const Size(1460, 830) : const Size(1280, 768));
    left = d.session.launch(.explorer, file: fs.documents);
    model = (left.child as ExplorerApp).model;
    if (pair) {
      left.arrange(.left);
      d.session.launch(.explorer, file: fs.downloads, newWindow: true).arrange(.right);
      left.activate();
    }
    await d.settle();
  }

  testWidgets('缩小窗口的双轴轨道滚动不取消多选，不框选或拖动文件', (t) async {
    await setup(t);
    left.setBounds(const Rect.fromLTWH(100, 100, 576, 299));
    final selected = model.rows.take(2).toList();
    model.select(selected);
    await d.settle();
    Finder arrow(String label) => find.descendant(
      of: find.byType(WinDetailsView),
      matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label),
    );
    await d.click(arrow('向右滚动'));
    await d.click(arrow('向下滚动'));
    expect(model.selected, selected);
    await d.save('explorer-bars');
    final gesture = await t.startGesture(
      t.getCenter(arrow('向上滚动')) + const Offset(0, 32),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 150));
    await t.pump();
    await gesture.up();
    await d.settle();
    expect(model.selected, selected);
    expect(file(model.rows.last), findsOne);
    expect(fs.canUndo, isFalse);
  });

  testWidgets('新建和重命名：非法名称可重试，F2、Esc 与撤销重做都有真实结果', (t) async {
    await setup(t);
    await d.press(LogicalKeyboardKey.keyN, ctrl: true, shift: true);
    final folder = model.selected.single;
    expect(folder.name, '新建文件夹');
    expect(editor(), findsOne);
    await d.type('A?B', enter: true);
    expect(editor(), findsOne);
    expect(folder.name, '新建文件夹');
    await d.save('explorer-rename-invalid');
    await d.type('项目评审', enter: true);
    expect(folder.name, '项目评审');
    expect(editor(), findsNothing);
    await d.press(LogicalKeyboardKey.f2);
    expect(editor(), findsOne);
    await d.type('保留原名');
    await d.press(LogicalKeyboardKey.escape);
    expect(folder.name, '项目评审');
    await d.press(LogicalKeyboardKey.keyZ, ctrl: true);
    expect(folder.name, '新建文件夹');
    await d.press(LogicalKeyboardKey.keyY, ctrl: true);
    expect(folder.name, '项目评审');
    await d.click(d.key('quick-new-folder'));
    expect(editor(), findsOne);
    expect(model.selected.single, isNot(folder));
  });

  testWidgets('剪贴板跨窗口复制和移动，源列表、目标选区与撤销同时生效', (t) async {
    await setup(t, pair: true);
    final right = d.session.windows.windows.last;
    final dest = (right.child as ExplorerApp).model;
    final txt = model.rows.firstWhere((e) => e.name == '待办事项.txt');
    await d.click(file(txt));
    await d.press(LogicalKeyboardKey.keyC, ctrl: true);
    expect(fs.clipboard, [txt]);
    await d.click(file(fs.downloads.children.first));
    expect(d.window, same(right));
    await d.press(LogicalKeyboardKey.keyV, ctrl: true);
    final copy = dest.selected.single;
    expect(copy.name, txt.name);
    expect(copy.text, txt.text);
    expect(copy, isNot(same(txt)));
    await d.press(LogicalKeyboardKey.keyX, ctrl: true);
    expect(fs.isCut(copy), isTrue);
    await d.click(file(model.rows.first));
    expect(left.active, isTrue);
    await d.press(LogicalKeyboardKey.keyV, ctrl: true);
    expect(d.key('conflict-replace'), findsOneWidget);
    expect(copy.parent, fs.downloads);
    await d.save('explorer-conflict');
    await d.press(LogicalKeyboardKey.escape);
    expect(fs.isCut(copy), isTrue);
    expect(copy.parent, fs.downloads);
    await d.press(LogicalKeyboardKey.keyV, ctrl: true);
    await d.press(LogicalKeyboardKey.keyL);
    await d.click(d.key('conflict-src-${copy.id}'));
    await d.save('explorer-compare');
    await d.click(d.key('conflict-accept'));
    expect(model.selected, [copy]);
    expect(copy.parent, fs.documents);
    expect(copy.name, isNot(txt.name));
    expect(dest.rows, isNot(contains(copy)));
    expect(fs.clipboard, isEmpty);
    await d.save('explorer-multi');
    await d.press(LogicalKeyboardKey.keyZ, ctrl: true);
    expect(copy.parent, fs.downloads);
    expect(model.selected, isEmpty);
    expect(file(copy), findsOne);
  });

  testWidgets('重名文件拖放不会直接覆盖，跳过、键盘确认替换和一次撤销分别作用在正确的窗口', (t) async {
    await setup(t, pair: true);
    final right = d.session.windows.windows.last;
    final dest = (right.child as ExplorerApp).model;
    final txt = model.rows.firstWhere((e) => e.name == '待办事项.txt');
    final old = fs.create(fs.downloads, kind: .text, name: txt.name, text: '原件');
    final rightPane = find.descendant(of: find.byWidget(right.child), matching: d.key('explorer-view'));
    fs.copy([old]);
    await d.settle();
    Future<void> drop() async {
      final gesture = await t.startGesture(t.getCenter(file(txt)), kind: PointerDeviceKind.mouse);
      await gesture.moveBy(const Offset(12, 3));
      await t.pump();
      await gesture.moveTo(t.getRect(rightPane).bottomRight - const Offset(42, 60));
      await t.pump();
      await gesture.up();
      await d.settle();
      expect(d.key('conflict-skip'), findsOneWidget);
      expect(old.parent, fs.downloads);
      expect(txt.parent, fs.documents);
    }

    await drop();
    await d.click(d.key('conflict-skip'));
    expect(txt.parent, fs.documents);
    expect(fs.clipboard, [old]);
    await drop();
    await d.press(LogicalKeyboardKey.keyR);
    expect(txt.parent, fs.downloads);
    expect(fs.available(old), isFalse);
    expect(dest.selected, [txt]);
    fs.undo();
    await d.settle();
    expect(fs.clipboard, [old]);
    expect(old.parent, fs.downloads);
    expect(txt.parent, fs.documents);
    expect(old.text, '原件');
  });

  testWidgets('只读目标禁用替换；窄窗口深色大字下可以比较、取消且保留剪切', (t) async {
    d = DeskHarness(t, ExplorerApp.open, dark: true);
    fs = d.session.files;
    await d.mount(size: const Size(444, 556), scale: 1.45);
    final src = fs.create(fs.desktop, name: '周会的会议纪要（产品和研发评审）- 2026.txt', kind: .text);
    final dst = fs.create(fs.objects, name: src.name, kind: .text);
    fs.setAttributes(dst, readOnly: true);
    fs.copy([src], cut: true);
    d.session.launch(.explorer, file: fs.objects);
    await d.settle();
    await d.click(file(dst));
    await d.press(LogicalKeyboardKey.keyV, ctrl: true);
    expect(t.widget<WinCommandLink>(d.key('conflict-replace')).onPressed, isNull);
    await d.press(LogicalKeyboardKey.keyR);
    expect(dst.parent, fs.objects);
    await d.press(LogicalKeyboardKey.keyL);
    expect(t.widget<WinCheckbox>(d.key('conflict-dst-${src.id}')).disabled, isTrue);
    await d.save('explorer-compare-narrow');
    await d.press(LogicalKeyboardKey.escape);
    expect(find.byType(WinDialog), findsNothing);
    expect(fs.isCut(src), isTrue);
  });

  testWidgets('文件跨窗口拖放：实际命中空白和文件夹；跨驱动器默认复制，取消不改文件', (t) async {
    await setup(t, pair: true);
    final right = d.session.windows.windows.last;
    final dest = (right.child as ExplorerApp).model;
    final txt = model.rows.firstWhere((e) => e.name == '待办事项.txt');
    final rightPane = find.descendant(of: find.byWidget(right.child), matching: d.key('explorer-view'));
    final to = t.getRect(rightPane).bottomRight - const Offset(80, 120);
    Future<TestGesture> drag(Entry item, Offset position) async {
      final gesture = await t.startGesture(t.getCenter(file(item)), kind: PointerDeviceKind.mouse);
      await gesture.moveBy(const Offset(10, 5));
      await t.pump();
      await gesture.moveTo(position);
      await t.pump();
      return gesture;
    }

    final move = await drag(txt, to);
    expect(txt.parent, fs.documents);
    expect(find.textContaining('移动到'), findsOne);
    await d.save('explorer-drag');
    await move.up();
    await d.settle();
    expect(txt.parent, fs.downloads);
    expect(dest.selected, [txt]);
    final folder = fs.documents.children.first;
    final drop = await drag(txt, t.getCenter(file(folder)));
    await drop.up();
    await d.settle();
    expect(txt.parent, folder);
    dest.navigate(fs.data);
    await d.settle();
    final entry = model.rows.last;
    final gesture = await drag(entry, to);
    expect(find.textContaining('复制到'), findsOne);
    await gesture.cancel();
    await d.settle();
    expect(entry.parent, fs.documents);
    expect(fs.data.children.any((e) => e.name == entry.name), isFalse);
    final again = await drag(entry, to);
    await again.up();
    await d.settle();
    expect(entry.parent, fs.documents);
    expect(fs.data.children.any((e) => e.name == entry.name), isTrue);
  });

  testWidgets('文件从桌面拖进窗口并拖回桌面，再拖入回收站，右键还原回原目录', (t) async {
    await setup(t);
    final txt = fs.desktop.children.last;
    Finder desktop(Entry item) => d.key('desktop-${item.id}');
    Future<void> drag(Finder source, Offset target) async {
      final start = t.getCenter(source);
      final pointer = await t.startGesture(start, kind: PointerDeviceKind.mouse);
      await pointer.moveBy(const Offset(9, 8));
      await t.pump();
      await pointer.moveTo(target);
      await t.pump();
      await pointer.up();
      await d.settle();
    }

    await drag(desktop(txt), t.getRect(d.key('explorer-view')).bottomCenter - const Offset(0, 80));
    expect(txt.parent, fs.documents);
    expect(model.selected, [txt]);
    await drag(file(txt), const Offset(32, 580));
    expect(txt.parent, fs.desktop);
    await drag(desktop(txt), t.getCenter(desktop(fs.recycle)));
    expect(txt.parent, fs.recycle);
    model.navigate(fs.recycle);
    await d.settle();
    await d.click(file(txt), right: true);
    expect(openMenu().getItems!().first.title, '还原(E)');
    await d.save('explorer-recycle');
    await d.press(LogicalKeyboardKey.home);
    await d.press(LogicalKeyboardKey.enter);
    expect(txt.parent, fs.desktop);
    expect(model.rows, isEmpty);
  });

  testWidgets('框选可见行、删除、撤销、右键显示当前选择，属性对话框不误删文件', (t) async {
    await setup(t);
    final start = t.getRect(d.key('explorer-view')).bottomRight - const Offset(90, 90);
    final target = t.getCenter(file(model.rows[4]));
    final pointer = await t.startGesture(start, kind: PointerDeviceKind.mouse);
    await pointer.moveTo(target);
    await t.pump();
    expect(model.count, model.rows.length - 4);
    await d.save('explorer-lasso');
    await pointer.up();
    await d.settle();
    final selected = model.selected;
    await d.click(file(selected.first), right: true);
    expect(model.selected, selected);
    expect(openMenu().getItems!().any((m) => m.title == '删除(D)'), isTrue);
    await d.save('explorer-context');
    await d.press(LogicalKeyboardKey.escape);
    await d.press(LogicalKeyboardKey.enter, alt: true);
    expect(find.byType(WinDialog), findsOne);
    await d.save('explorer-properties');
    await d.press(LogicalKeyboardKey.escape);
    await d.press(LogicalKeyboardKey.delete);
    expect(fs.recycle.children, containsAll(selected));
    await d.press(LogicalKeyboardKey.keyZ, ctrl: true);
    expect(fs.recycle.children, isEmpty);
    expect(model.rows, containsAll(selected));
  });

  testWidgets('导航树：单击立即切换，右键仅打开菜单不换目录，调整分隔条后仍可键盘导航', (t) async {
    await setup(t);
    Finder node(Entry location) => find.byKey(ValueKey<Object>((fs.quick, location)));
    await d.click(node(fs.downloads));
    expect(model.folder, fs.downloads);
    await d.click(node(fs.pictures), right: true);
    expect(model.folder, fs.downloads);
    expect(openMenu().getItems!().first.title, '打开(O)');
    await d.press(LogicalKeyboardKey.escape);
    final pane = t.getRect(find.byType(WinTree));
    await t.dragFrom(pane.centerRight, const Offset(62, 0), kind: PointerDeviceKind.mouse);
    await d.settle();
    expect(t.getRect(find.byType(WinTree)).width, greaterThan(pane.width + 40));
    await d.click(node(fs.desktop));
    expect(model.folder, fs.desktop);
    await d.press(LogicalKeyboardKey.arrowDown);
    expect(model.folder, fs.downloads);
  });

  testWidgets('快捷菜单按选区打开，Esc 不误触下层；工具栏新建与多窗口关闭可反复进行', (t) async {
    await setup(t);
    final doc = model.rows.firstWhere((e) => e.name == '待办事项.txt');
    await d.click(file(doc));
    await d.press(LogicalKeyboardKey.f10, shift: true);
    expect(openMenu().getItems!().first.title, '打开(O)');
    await d.press(LogicalKeyboardKey.escape);
    expect(model.selected, [doc]);
    await d.press(LogicalKeyboardKey.keyN, ctrl: true);
    expect(d.session.running(.explorer), hasLength(2));
    expect(d.window, isNot(same(left)));
    await d.press(LogicalKeyboardKey.keyW, ctrl: true);
    expect(d.session.running(.explorer), hasLength(1));
    expect(d.window, same(left));
    expect(model.selected, [doc]);
    await d.click(d.key('ribbon-tab-home'));
    await d.click(d.key('ribbon-新建\n文件夹'));
    expect(editor(), findsOne);
    await d.type('由功能区创建', enter: true);
    expect(model.selected.single.name, '由功能区创建');
  });

  testWidgets('文件右键不显示剪贴板组合键文字，Ctrl+C 仍执行该行一次并关闭面板', (t) async {
    await setup(t);
    final doc = model.rows.firstWhere((e) => e.name == '待办事项.txt');
    await d.click(file(doc), right: true);
    final menu = openMenu();
    expect(menu.style?.shortcutPolicy?.name, 'hidden');
    expect(menu.getItems!().singleWhere((i) => i.title == '复制(C)').shortcut, Shortcut.copy);
    expect(fs.clipboard, isEmpty);
    var writes = 0;
    fs.addListener(() {
      if (fs.clipboard.isNotEmpty) writes++;
    });
    await d.press(.keyC, ctrl: true);
    expect(fs.clipboard, [doc]);
    expect(writes, 1);
    expect(menu.popupKey!.currentState!.isOpen, isFalse);
    expect(model.selected, [doc]);
  });

  testWidgets('八种视图、深浅色、项目复选框与功能区各页在窗口缩放下均不溢出', (t) async {
    await setup(t);
    await d.click(d.key('ribbon-tab-view'));
    await d.click(find.byType(WinCheckbox).first);
    await d.click(d.key('ribbon-pin'));
    await d.click(d.key('ribbon-tab-home'));
    await d.save('explorer-home');
    await d.click(d.key('ribbon-tab-share'));
    await d.save('explorer-share');
    d.session.prefs.update((p) {
      p.dark = true;
      p.textScale = 1.25;
    });
    left.setBounds(const Rect.fromLTWH(46, 30, 750, 502));
    for (final layout in ExplorerLayout.values) {
      model.changeView(layout);
      await d.settle();
      expect(file(model.rows.first), findsOne);
    }
    await d.save('explorer-dark');
  });
}
