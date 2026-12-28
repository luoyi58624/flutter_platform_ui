import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/edge.dart';
import 'package:win_example/src/apps/registry.dart';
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
  late FileStore fs;
  late ExplorerModel model;
  Finder button(String title) => find.byWidgetPredicate((w) => w is WinButton && w.child == title);
  Finder row(Entry e) => d.key('file-${e.id}');
  Future<void> mount(WidgetTester t, {bool compact = false, bool drive = false, bool desktop = false}) async {
    d = DeskHarness(t, Applications.build, dark: compact);
    fs = d.session.files;
    await d.mount(size: compact ? const Size(352, 436) : const Size(1280, 768), scale: compact ? 1.65 : 1);
    d.session.launch(
      .explorer,
      file: drive
          ? fs.computer
          : desktop
          ? fs.desktop
          : fs.documents,
    );
    await d.settle();
    model = (d.window.child as ExplorerApp).model;
  }

  Future<void> show(Entry e) async {
    await d.click(row(e));
    await d.press(LogicalKeyboardKey.enter, alt: true);
    expect(find.byType(WinDialog), findsOneWidget);
  }

  testWidgets('常规和详细信息共享草稿，无效名称阻止部分提交，应用后取消只丢弃后续操作', (t) async {
    await mount(t);
    final item = model.rows.firstWhere((e) => e.name == '待办事项.txt');
    await show(item);
    expect(t.widget<WinButton>(button('应用(A)')).disabled, isTrue);
    await d.save('explorer-file-properties');
    await d.click(d.key('properties-name'));
    await d.type('CON');
    await d.click(d.key('properties-readonly'));
    await d.click(button('应用(A)'));
    expect(DeskLabels.containing('系统保留'), findsOneWidget);
    expect(item.readOnly, isFalse);
    await d.click(d.key('properties-name'));
    await d.type('今日待办.txt');
    await d.click(DeskLabels.text('详细信息'));
    await d.save('explorer-file-details');
    await d.click(DeskLabels.text('常规'));
    expect(t.widget<WinCheckbox>(d.key('properties-readonly')).value, isTrue);
    await d.click(button('应用(A)'));
    expect(item.name, '今日待办.txt');
    expect(item.readOnly, isTrue);
    expect(t.widget<WinButton>(button('应用(A)')).disabled, isTrue);
    await d.click(d.key('properties-hidden'));
    await d.click(button('取消'));
    expect(item.hidden, isFalse);
    expect(item.readOnly, isTrue);
    expect(fs.undoLabel, '撤销属性');
    await d.press(LogicalKeyboardKey.keyZ, ctrl: true);
    expect(item.name, '待办事项.txt');
    expect(item.readOnly, isFalse);
  });

  testWidgets('混合只读属性保持半选，更改隐藏后一起撤回；另一窗口更改不能被草稿覆盖', (t) async {
    await mount(t);
    final items = model.rows.where((e) => e.kind == .text).take(2).toList();
    fs.setAttributes(items.first, readOnly: true);
    model.select(items);
    await d.settle();
    await d.press(LogicalKeyboardKey.enter, alt: true);
    expect(t.widget<WinCheckbox>(d.key('properties-readonly')).indeterminate, isTrue);
    await d.click(d.key('properties-hidden'));
    await d.click(button('确定'));
    expect(items.every((e) => e.hidden), isTrue);
    expect(items.last.readOnly, isFalse);
    expect(model.selected, isEmpty);
    fs.undo();
    await d.settle();
    expect(items.every((e) => !e.hidden), isTrue);
    await show(items.last);
    await d.click(d.key('properties-hidden'));
    fs.rename(items.last, '重命名.md');
    await d.settle();
    await d.click(button('确定'));
    expect(DeskLabels.text('项目已更改，请重新打开属性。'), findsOneWidget);
    expect(items.last.name, '重命名.md');
    expect(items.last.hidden, isFalse);
    await d.press(LogicalKeyboardKey.escape);
  });

  testWidgets('属性中选择默认应用先写草稿，确定后供双击使用，临时打开方式仅影响本次', (t) async {
    await mount(t);
    final session = d.session;
    final item = model.rows.firstWhere((e) => e.kind == .text);
    await show(item);
    await d.click(d.key('properties-association'));
    await d.click(d.key('use-edge'));
    expect(session.prefs.textInBrowser, isFalse);
    await d.click(button('取消'));
    expect(session.prefs.textInBrowser, isFalse);
    await show(item);
    await d.click(d.key('properties-association'));
    await d.click(d.key('use-edge'));
    await d.click(button('确定'));
    expect(session.prefs.textInBrowser, isTrue);
    await d.click(row(item), twice: true);
    final browser = (d.window.child as EdgeApp).browser;
    expect(browser.entry(browser.route), item);
    expect(fs.accessed(item), session.now());
    d.window.close();
    await d.settle();
    await d.click(row(item), right: true);
    await d.press(LogicalKeyboardKey.keyH);
    await d.save('explorer-openwith');
    await d.press(LogicalKeyboardKey.enter);
    await d.save('explorer-opened');
    expect(session.running(.notepad).single.file, item);
    expect(session.prefs.textInBrowser, isTrue);
    fs.clearRecent();
    expect(fs.accessed(item), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('磁盘属性按虚拟使用量显示容量圆环并能直达存储设置', (t) async {
    await mount(t, drive: true);
    final drive = fs.system;
    await show(drive);
    final ring = t.widget<WinProgressRing>(find.byType(WinProgressRing));
    expect(ring.value, (drive.driveBytes - drive.freeBytes) / drive.driveBytes);
    await d.save('explorer-drive-properties');
    await d.click(d.key('properties-storage'));
    expect(find.byType(WinDialog), findsNothing);
    expect(d.session.running(.settings), hasLength(1));
    expect(DeskLabels.text('存储'), findsWidgets);
  });

  testWidgets('快捷方式属性页打开映像所在目录，而非执行目标', (t) async {
    await mount(t, desktop: true);
    final shortcut = model.rows.firstWhere((e) => e.kind == .shortcut);
    await show(shortcut);
    await d.click(find.descendant(of: find.byType(WinDialog), matching: DeskLabels.text('快捷方式')));
    await d.save('explorer-shortcut');
    await d.click(button('打开文件所在的位置'));
    expect(d.session.running(.explorer), hasLength(2));
    final selected = (d.window.child as ExplorerApp).model.selected.single;
    expect(selected.kind, FileKind.app);
    expect(selected.target, shortcut.target);
    expect(d.session.running(.edge), isEmpty);
  });

  testWidgets('属性窗口深色窄屏、高文字倍率保留页签和退出入口', (t) async {
    await mount(t, compact: true);
    await show(model.rows.first);
    await d.save('explorer-properties-compact');
    await d.click(DeskLabels.text('详细信息'));
    await d.press(LogicalKeyboardKey.escape);
    expect(find.byType(WinDialog), findsNothing);
  });
}
