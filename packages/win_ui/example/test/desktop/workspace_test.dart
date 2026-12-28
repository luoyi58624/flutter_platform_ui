import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/app.dart';
import 'package:win_example/src/desktop/catalog.dart' show ShellIcon;
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DesktopSession session;
  setUp(() {
    session = DesktopSession(
      clock: () => DateTime(2026, 12, 15, 15, 26, 43),
      buildContent: (s, app) => WindowContent(child: Center(child: Text('窗口 ${app.pid}'))),
    );
  });
  tearDown(() => session.dispose());

  Finder key(String value) => find.byKey(ValueKey(value));
  Future<GlobalKey> mount(WidgetTester t, {Size size = const Size(1280, 768), double scale = 1}) async {
    await Evidence.desktopAssets(t);
    return Evidence.mount(t, DesktopApp(session: session), size, scale: scale);
  }

  Future<void> click(WidgetTester t, String id) async {
    await t.tap(key(id), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  test('窗口复用按当前文件匹配，关闭和退出会话分别释放各自的控制器一次', () {
    final closed = <int>[];
    final desktop = DesktopSession(
      buildContent: (s, app) => WindowContent(child: const SizedBox(), onClosed: () => closed.add(app.pid)),
    );
    final one = desktop.launch(.notepad, file: desktop.files.recent.first);
    final instance = one.id as AppInstance;
    instance.file = desktop.files.recent.last;
    expect(desktop.launch(.notepad, file: desktop.files.recent.last), same(one));
    final two = desktop.launch(.notepad, file: desktop.files.recent.first);
    expect(two, isNot(same(one)));
    one.close();
    expect(closed, [instance.pid]);
    desktop.dispose();
    expect(closed, [instance.pid, (two.id as AppInstance).pid]);
  });

  testWidgets('桌面几何与开始菜单：固定磁贴启动，任务栏最小化和还原，显示桌面', (t) async {
    final root = await mount(t);
    expect(t.getRect(key('start')), const Rect.fromLTWH(0, 728, 48, 40));
    expect(t.getSize(key('desktop-grid')), const Size(1280, 728));
    expect(DeskLabels.text('此电脑'), findsOne);
    expect(DeskLabels.text('回收站'), findsOne);
    await Evidence.save(t, root, 'shell-desktop');
    await click(t, 'start');
    expect(session.panel.value, ShellPanel.start);
    expect(t.getRect(key('start-panel')), const Rect.fromLTWH(0, 104, 648, 624));
    await Evidence.save(t, root, 'shell-start');
    await click(t, 'tile-settings');
    expect(session.panel.value, ShellPanel.none);
    final window = session.running(.settings).single.window;
    expect(window.active, isTrue);
    expect(window.boundsFor(session.workArea).bottom, lessThanOrEqualTo(728));
    await click(t, 'task-settings');
    expect(window.minimized, isTrue);
    await click(t, 'task-settings');
    expect(window.active, isTrue);
    await click(t, 'show-desktop');
    expect(window.minimized, isTrue);
    await click(t, 'show-desktop');
    expect(window.active, isTrue);
  });

  testWidgets('开始按键转入搜索，回车启动、Esc 和点击外部均关闭面板', (t) async {
    final root = await mount(t);
    await click(t, 'start');
    await t.sendKeyEvent(LogicalKeyboardKey.keyT, character: 't');
    await t.pumpAndSettle();
    expect(session.panel.value, ShellPanel.search);
    final field = t.state<InputState>(find.byType(WinInput));
    expect(field.text, 't');
    expect(t.testTextInput.hasAnyClients, isTrue);
    // 首字母由开始菜单转发，后续正文由平台输入连接送达而不是重复解释按键。
    t.testTextInput.enterText('task');
    await t.pumpAndSettle();
    expect(field.text, 'task');
    await Evidence.save(t, root, 'shell-search');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(session.running(.tasks), hasLength(1));
    await click(t, 'search');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(session.panel.value, ShellPanel.none);
    await click(t, 'start');
    await t.tapAt(const Offset(1120, 80));
    await t.pumpAndSettle();
    expect(session.panel.value, ShellPanel.none);
  });

  testWidgets('磁贴拖动只重排，松手后仍能单击启动', (t) async {
    await mount(t);
    await click(t, 'start');
    final source = t.getCenter(key('tile-calendar'));
    final target = t.getCenter(key('tile-photos'));
    final mouse = await t.startGesture(source, kind: PointerDeviceKind.mouse);
    await mouse.moveTo(target);
    await t.pump();
    await mouse.up();
    await t.pumpAndSettle();
    expect(session.instances, isEmpty);
    expect(t.getCenter(key('tile-calendar')), target);
    await click(t, 'tile-calendar');
    expect(session.running(.calendar), hasLength(1));
  });

  testWidgets('桌面双击、Ctrl 多选、框选和取消，右键打开菜单不误启动', (t) async {
    final root = await mount(t);
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    const computer = Offset(38, 28), recycle = Offset(38, 114);
    await mouse.addPointer(location: computer);
    await mouse.down(const Offset(120, 170));
    await mouse.moveTo(const Offset(10, 8));
    await t.pump();
    await Evidence.save(t, root, 'shell-selection');
    await mouse.up();
    await t.pump();
    expect(session.instances, isEmpty);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    await t.tapAt(computer);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.tapAt(recycle);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pump();
    expect(session.instances, isEmpty);
    await t.tapAt(const Offset(420, 170), kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await t.pumpAndSettle();
    expect(session.instances, isEmpty);
    await Evidence.save(t, root, 'shell-context');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    await mouse.down(computer);
    await mouse.up();
    await t.pump(const .new(milliseconds: 100));
    expect(session.instances, isEmpty);
    await mouse.down(computer);
    final window = session.running(.explorer).single.window;
    expect(window.active, isTrue);
    await t.pump();
    await mouse.up();
    await t.pumpAndSettle();
    expect(session.running(.explorer).single.file, session.files.computer);
    expect(window.active, isTrue);
  });

  testWidgets('桌面右键查看：单选圆点和独立勾选同时可见，切换大小不影响对齐', (t) async {
    final root = await mount(t);
    final mouse = await t.createGesture(kind: .mouse);
    await mouse.addPointer(location: const Offset(400, 120));
    addTearDown(mouse.removePointer);
    await t.tapAt(const Offset(420, 170), kind: .mouse, buttons: kSecondaryMouseButton);
    await t.pumpAndSettle();
    for (final icon in ['display', 'personalize']) {
      final glyph = find.byWidgetPredicate((w) => w is ShellIcon && w.asset == icon);
      expect(t.getSize(glyph), const Size.square(16));
    }
    final menu = t.widget<WinContextMenu>(
      find.ancestor(of: key('desktop-grid'), matching: find.byType(WinContextMenu)).first,
    );
    final view = menu.getItems!().firstWhere((item) => item.title == '查看(V)').children;
    await mouse.moveTo(t.getCenter(find.bySemanticsLabel('查看(V)').first));
    await t.pump();
    await t.pump(const Duration(milliseconds: 410));
    await t.pumpAndSettle();
    final sizes = view.take(3);
    expect(sizes.where((entry) => entry.selected).single.title, '中等图标(M)');
    final radio = sizes.where((entry) => entry.leading != null).single;
    expect(radio.selected, isTrue);
    final dot = find.byWidget(radio.leading! as Widget);
    expect(t.getSize(dot), const Size.square(6));
    expect(view.last.leading, isNull);
    expect(view.last.selected, session.prefs.showIcons);
    await Evidence.save(t, root, 'shell-context-view');
    final aligned = session.prefs.alignToGrid;
    await t.tap(find.bySemanticsLabel('小图标(N)').first, kind: .mouse);
    await t.pumpAndSettle();
    expect(dot, findsNothing);
    expect(menu.popupKey!.currentState!.isOpen, isFalse);
    expect(session.prefs.iconSize, 24);
    expect(session.prefs.alignToGrid, aligned);
    expect(session.instances, isEmpty);
  }, variant: TargetPlatformVariant({.windows}));

  testWidgets('通知区域：音量、网络、时钟和快捷操作在同一会话同步', (t) async {
    final root = await mount(t);
    for (final type in ['volume', 'network', 'clock', 'language', 'tray', 'notifications']) {
      await click(t, 'tray-$type');
      expect(key('panel-$type'), findsOne);
      await Evidence.save(t, root, 'tray-$type');
      if (type == 'volume') {
        await click(t, 'mute');
        expect(session.prefs.muted, isTrue);
        await click(t, 'volume');
        expect(session.prefs.muted, isFalse);
      }
    }
    await t.tap(DeskLabels.text('夜间模式'));
    await t.pumpAndSettle();
    expect(session.prefs.nightLight, isTrue);
  });

  testWidgets('同应用分组预览、切换和单独关闭保留任务顺序', (t) async {
    final root = await mount(t);
    final a = session.launch(.explorer);
    final b = session.launch(.explorer, newWindow: true);
    await t.pumpAndSettle();
    expect(a, isNot(same(b)));
    await click(t, 'task-explorer');
    expect(find.byType(WinWindowThumbnail), findsNWidgets(2));
    await Evidence.save(t, root, 'shell-previews');
    await t.tap(find.byType(WinWindowThumbnail).first);
    await t.pumpAndSettle();
    expect(a.active, isTrue);
    await click(t, 'task-view');
    await Evidence.save(t, root, 'shell-task-view');
    expect(find.byType(WinWindowThumbnail), findsNWidgets(2));
    await t.tap(find.byType(WinWindowThumbnail).last);
    await t.pumpAndSettle();
    expect(b.active, isTrue);
    b.close();
    await t.pumpAndSettle();
    expect(a.active, isTrue);
    expect(session.instances, hasLength(1));
  });

  testWidgets('320x348 高文字倍率：桌面、紧凑开始菜单与时钟均可达', (t) async {
    final root = await mount(t, size: const Size(320, 348), scale: 1.5);
    await click(t, 'start');
    await Evidence.save(t, root, 'shell-compact');
    await click(t, 'start-switch');
    expect(key('tile-calendar'), findsOne);
    await click(t, 'tray-clock');
    expect(key('panel-clock'), findsOne);
    await Evidence.save(t, root, 'shell-clock-compact');
    await t.tap(DeskLabels.text('2026 年 12 月'));
    await t.pumpAndSettle();
    expect(DeskLabels.text('2026 年'), findsOne);
    expect(t.takeException(), isNull);
  });
}
