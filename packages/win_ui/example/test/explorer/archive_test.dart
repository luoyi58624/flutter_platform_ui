import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/explorer/model.dart';
import 'package:win_example/src/files/commands.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late FileStore fs;
  late Entry zip;
  late ExplorerModel model;
  Finder item(Entry e) => d.key('file-${e.id}');
  Future<void> mount(WidgetTester t, {bool narrow = false}) async {
    d = DeskHarness(t, ExplorerApp.open, dark: narrow);
    await d.mount(size: narrow ? const Size(420, 542) : const Size(1280, 768), scale: narrow ? 1.55 : 1);
    fs = d.session.files;
    zip = fs.downloads.children.singleWhere((e) => e.kind == .archive);
    final win = d.session.launch(.explorer, file: fs.downloads);
    model = (win.child as ExplorerApp).model;
    await d.settle();
  }

  Future<void> extract() async {
    await d.click(d.key('ribbon-tab-archive'));
    await d.click(d.key('ribbon-全部提取'));
    expect(d.key('extract-path'), findsOneWidget);
  }

  testWidgets('双击 ZIP 原窗浏览、子目录和返回、提取向导校验目标、完成后打开实际目录', (t) async {
    await mount(t);
    await d.click(item(zip), twice: true);
    expect(model.folder, zip);
    expect(model.columns, contains(FileColumn.compressed));
    expect(d.session.windows.windows, hasLength(1));
    final icons = model.rows.first;
    await d.click(item(icons), twice: true);
    expect(model.trail, contains(zip));
    expect(model.archive, zip);
    await d.press(LogicalKeyboardKey.arrowUp, alt: true);
    expect(model.folder, zip);
    expect(model.selected, [icons]);
    final top = t.getTopLeft(d.key('explorer-view'));
    await d.click(d.key('ribbon-context-archive'));
    expect(t.getTopLeft(d.key('explorer-view')), top);
    await d.click(d.key('ribbon-pin'));
    expect(t.getTopLeft(d.key('explorer-view')).dy, greaterThan(top.dy));
    await d.save('explorer-zip');
    await d.click(d.key('ribbon-全部提取'));
    await d.save('explorer-extract');
    await d.type(r'Q:\missing\dir', enter: true);
    expect(DeskLabels.containing('找不到上级目录'), findsOneWidget);
    await d.click(d.key('extract-path'));
    await d.type(r'%USERPROFILE%\Documents\提取内容');
    await d.click(d.key('extract-ok'));
    final other = (d.window.child as ExplorerApp).model;
    expect(d.session.windows.windows, hasLength(2));
    expect(other.folder, fs.resolve(r'文档\提取内容'));
    expect(other.columns, isNot(contains(FileColumn.compressed)));
    expect(other.rows.first.name, icons.name);
    expect(other.rows.first.readOnly, isFalse);
    expect(other.rows.first, isNot(icons));
    expect(fs.undoLabel, '撤销提取');
    fs.undo();
    await d.settle();
    expect(fs.resolve(r'文档\提取内容'), isNull);
    expect(model.folder, zip);
    expect(zip.children, isNotEmpty);
  });

  testWidgets('已有目录用浏览选择目标、嵌套冲突可取消重试，未勾选完成后显示则不新开窗口', (t) async {
    await mount(t);
    final dest = fs.create(fs.downloads, name: zip.stem);
    final member = zip.children.firstWhere((e) => e.kind == .text);
    final old = fs.create(dest, kind: .text, name: member.name, text: '已有内容');
    await d.settle();
    await d.click(item(zip), twice: true);
    await extract();
    await d.click(d.key('extract-browse'));
    expect(find.byType(ExplorerApp), findsNWidgets(2));
    await d.click(d.key('picker-submit'));
    await d.click(d.key('extract-reveal'));
    await d.click(d.key('extract-ok'));
    expect(d.key('conflict-compare'), findsOneWidget);
    await d.press(LogicalKeyboardKey.escape);
    expect(dest.children, [old]);
    expect(d.key('extract-path'), findsOneWidget);
    await d.click(d.key('extract-ok'));
    await d.click(d.key('conflict-replace'));
    expect(d.session.windows.windows, hasLength(1));
    expect(fs.available(old), isFalse);
    expect(dest.children.singleWhere((e) => e.kind == .text).text, member.text);
    fs.undo();
    await d.settle();
    expect(dest.children, [old]);
    expect(find.byType(WinDialog), findsNothing);
  });

  testWidgets('共享压缩保留原件，新包自动进入重命名；添加剪贴板副本，回到上级恢复普通列', (t) async {
    await mount(t);
    final file = model.rows.firstWhere((e) => e.kind == .text);
    await d.click(item(file));
    await d.click(d.key('ribbon-tab-share'));
    await d.click(d.key('ribbon-压缩'));
    final archive = model.selected.single;
    expect(archive.kind, FileKind.archive);
    expect(find.byType(FileNameEditor), findsOneWidget);
    await d.press(LogicalKeyboardKey.escape);
    await d.click(item(archive), twice: true);
    expect(model.folder, archive);
    fs.copy([file]);
    await d.settle();
    await d.press(LogicalKeyboardKey.keyV, ctrl: true);
    expect(archive.children, hasLength(2));
    expect(model.selected.single.name, '下载记录 (2).txt');
    expect(model.selected.single.readOnly, isTrue);
    await d.press(LogicalKeyboardKey.arrowUp, alt: true);
    expect(model.folder, fs.downloads);
    expect(model.selected, [archive]);
    expect(model.columns, isNot(contains(FileColumn.compressed)));
    expect(fs.available(file), isTrue);
  });

  testWidgets('窄屏深色右键提取可以安全退出，不写文件', (t) async {
    await mount(t, narrow: true);
    await d.click(item(zip), right: true);
    await d.press(LogicalKeyboardKey.keyA);
    expect(d.key('extract-browse'), findsOneWidget);
    await d.save('explorer-extract-narrow');
    await d.press(LogicalKeyboardKey.escape);
    expect(find.byType(WinDialog), findsNothing);
    expect(fs.resolve(r'下载\示例素材'), isNull);
  });
}
