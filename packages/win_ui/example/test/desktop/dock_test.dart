import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/dock.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/ui.dart' show RawImage;
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late DesktopSession s;
  late DesktopPreferences p;

  Future<void> mount(WidgetTester t, {Size size = const Size(1280, 768), double scale = 1}) async {
    d = DeskHarness(t, Applications.build);
    s = d.session;
    p = s.prefs;
    await d.mount(size: size, scale: scale);
  }

  test('四边任务栏尺寸、隐藏区域和面板上限独立计算，窄屏不覆写多行选择', () {
    final prefs = DesktopPreferences();
    addTearDown(prefs.dispose);
    for (final edge in WinTaskbarEdge.values) {
      prefs
        ..taskbarEdge = edge
        ..taskbarLanes = 3
        ..autoHideTaskbar = false;
      const size = Size(1280, 768);
      final wide = DockLayout(size, prefs);
      expect(wide.lanes, 3);
      expect(wide.work, wide.panels);
      expect(wide.work.overlaps(wide.bar), false);
      expect(wide.work.expandToInclude(wide.bar), Offset.zero & size);
      prefs.autoHideTaskbar = true;
      final hide = DockLayout(size, prefs);
      expect(hide.panels, wide.panels);
      expect(hide.work.size, edge.vertical ? const Size(1278, 768) : const Size(1280, 766));
      final overlay = hide.overlayMedia(const .new(padding: .all(8), viewPadding: .all(12)));
      final screen = Offset.zero & size;
      expect(overlay.padding.deflateRect(screen), hide.panels.intersect(screen.deflate(8)));
      expect(overlay.viewPadding.deflateRect(screen), hide.panels.intersect(screen.deflate(12)));
      final small = DockLayout(const Size(382, 275), prefs);
      expect(small.lanes, 1);
      expect(prefs.taskbarLanes, 3);
      expect(small.target(const Offset(190, 138), prefs, resize: false), (edge, 1));
    }
  });

  Future<TestGesture> drag(String key, Offset target) async {
    final mouse = await d.t.startGesture(d.t.getCenter(d.key(key)), kind: PointerDeviceKind.mouse);
    await mouse.moveTo(target);
    await d.settle();
    return mouse;
  }

  Future<void> release(TestGesture mouse) async {
    await mouse.up();
    await d.settle();
  }

  testWidgets('任务栏右键助记键并排、撤销、堆叠与层叠，程序和文档保持原状态', (t) async {
    await mount(t);
    final a = s.launch(.explorer);
    final b = s.launch(.notepad)..maximize();
    await d.settle();
    final before = a.boundsFor(s.workArea);
    Future<void> action(LogicalKeyboardKey key, {String? capture}) async {
      await d.click(d.key('taskbar-space'), right: true);
      if (capture != null) await d.save(capture);
      await d.press(key);
      expect(s.instances, hasLength(2));
    }

    await action(.keyI, capture: 'dock-arrange-open');
    expect(s.windows.currentWorkspace.lastLayout, WinWindowLayout.sideBySide);
    expect(b.boundsFor(s.workArea).right, a.boundsFor(s.workArea).left);
    await d.save('dock-side');
    await action(.keyU, capture: 'dock-arrange');
    expect(b.maximized, true);
    expect(a.boundsFor(s.workArea), before);
    await action(.keyE);
    expect(b.boundsFor(s.workArea).bottom, a.boundsFor(s.workArea).top);
    await action(.keyD);
    expect(s.windows.currentWorkspace.lastLayout, WinWindowLayout.cascade);
    expect(b.boundsFor(s.workArea).top, greaterThan(a.boundsFor(s.workArea).top));
  });

  testWidgets('悬停缩略图与任务栏末端速览，不更改文档焦点、窗口选择或最小化状态', (t) async {
    await mount(t);
    final explorer = s.launch(.explorer)..minimize();
    final note = s.launch(.notepad);
    await d.settle();
    await d.type('未保存速览');
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    Future<void> hover(Finder finder, {int ms = 550}) async {
      await mouse.moveTo(t.getCenter(finder));
      await t.pump();
      await t.pump(Duration(milliseconds: ms));
      await d.settle();
    }

    await hover(d.key('task-explorer'));
    expect(find.byType(WinWindowPreview), findsOne);
    final snapshot = find.descendant(of: find.byType(WinWindowThumbnail), matching: find.byType(RawImage));
    expect(snapshot, findsNothing, reason: '首次绘制前已最小化');
    await hover(find.byType(WinWindowPreview));
    expect(snapshot, findsOne, reason: '速览触发第一次绘制后，缩略图也要出现');
    expect(s.peek.value?.target, same(explorer));
    expect(explorer.minimized, true);
    expect(s.windows.active, same(note));
    expect(find.byType(WinTextEditor), findsNothing);
    await d.save('dock-live-preview');
    await mouse.moveTo(const Offset(750, 435));
    await t.pump(const Duration(milliseconds: 310));
    await d.settle();
    expect(s.peek.value, isNull);
    expect(s.preview.value, isNull);
    expect(t.state<InputState>(find.byType(WinTextEditor)).text, '未保存速览');
    await hover(d.key('show-desktop'));
    expect(s.peek.value, isNotNull);
    expect(s.peek.value?.target, isNull);
    expect(s.windows.showingDesktop, false);
    expect(note.active, true);
    await d.save('dock-peek');
    await mouse.moveTo(const Offset(450, 748));
    await d.settle();
    expect(s.peek.value, isNull);
    await d.click(d.key('show-desktop'), right: true);
    await d.press(.keyP);
    expect(p.peekDesktop, false);
    await hover(d.key('show-desktop'));
    expect(s.peek.value, isNull);
    await d.click(d.key('show-desktop'));
    expect(s.windows.showingDesktop, true);
    await d.click(d.key('show-desktop'));
    expect(s.windows.showingDesktop, false);
    expect(note.active, true);
    expect(explorer.minimized, true);
  });

  testWidgets('按住 Win+逗号查看桌面，先放开任一按键均结束而不打开开始菜单', (t) async {
    await mount(t);
    final task = s.launch(.notepad);
    await d.settle();
    for (final metaFirst in [false, true]) {
      await t.sendKeyDownEvent(.metaLeft);
      await t.sendKeyDownEvent(.comma);
      await d.settle();
      expect(s.peek.value, isNotNull);
      expect(find.byType(WinTextEditor), findsNothing);
      await t.sendKeyUpEvent(metaFirst ? .metaLeft : .comma);
      await d.settle();
      expect(s.peek.value, isNull);
      await t.sendKeyUpEvent(metaFirst ? .comma : .metaLeft);
      await d.settle();
      expect(s.panel.value, ShellPanel.none);
      expect(task.active, true);
      expect(find.byType(WinTextEditor), findsOne);
    }
  });

  testWidgets('任务栏解锁后拖动空白处四边预览，Esc 取消；放下才更新窗口，展开菜单与时钟随停靠边定位', (t) async {
    await mount(t);
    final note = s.launch(.notepad)..maximize();
    await d.settle();
    await d.type('我不应该丢失');
    final field = t.state<InputState>(find.byType(WinTextEditor));
    const top = Offset(700, 3);
    await release(await drag('taskbar-space', top));
    expect(p.taskbarEdge, WinTaskbarEdge.bottom);
    expect(d.key('resize-taskbar'), findsNothing);
    p.update((p) => p.lockTaskbar = false);
    await d.settle();
    var mouse = await drag('taskbar-space', top);
    expect(t.getRect(d.key('taskbar-outline')), const Rect.fromLTWH(0, 0, 1280, 40));
    expect(s.workBounds, const Rect.fromLTWH(0, 0, 1280, 728));
    await d.press(.escape);
    await release(mouse);
    expect(p.taskbarEdge, WinTaskbarEdge.bottom);
    mouse = await drag('taskbar-space', top);
    await release(mouse);
    expect(p.taskbarEdge, WinTaskbarEdge.top);
    expect(s.workBounds, const Rect.fromLTWH(0, 40, 1280, 728));
    expect(t.getRect(d.key('start')), const Rect.fromLTWH(0, 0, 48, 40));
    await d.click(d.key('start'));
    expect(t.getTopLeft(d.key('start-panel')), const Offset(0, 40));
    await d.press(.escape);
    await release(await drag('taskbar-space', const Offset(0, 410)));
    expect(p.taskbarEdge, WinTaskbarEdge.left);
    expect(s.workBounds, const Rect.fromLTWH(62, 0, 1218, 768));
    expect(t.getRect(d.key('start')), const Rect.fromLTWH(0, 0, 62, 40));
    await d.click(d.key('start'));
    expect(t.getTopLeft(d.key('start-panel')), const Offset(62, 0));
    await d.save('dock-left');
    await d.press(.escape);
    await release(await drag('taskbar-space', const Offset(1279, 380)));
    expect(p.taskbarEdge, WinTaskbarEdge.right);
    expect(s.workBounds, const Rect.fromLTWH(0, 0, 1218, 768));
    await d.click(d.key('tray-clock'));
    expect(s.panel.value, ShellPanel.clock);
    expect(t.getBottomRight(find.byType(WinFlyoutSurface)), const Offset(1218, 768));
    await d.save('dock-right-clock');
    await d.press(.escape);
    expect(note.maximized, true);
    expect(field.text, '我不应该丢失');
    expect(t.state<InputState>(find.byType(WinTextEditor)), same(field));
  });

  testWidgets('自动隐藏只露两像素，鼠标和面板展开均覆盖原窗口，不重新约束客户区；外移后延迟隐藏', (t) async {
    await mount(t);
    p.update((p) => p.autoHideTaskbar = true);
    final win = s.launch(.settings)..maximize();
    await d.settle();
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(800, 300));
    await d.settle();
    expect(t.getTopLeft(d.key('start')), const Offset(0, 766));
    expect(s.workArea, const Size(1280, 766));
    final size = win.boundsFor(s.workArea);
    await mouse.moveTo(const Offset(4, 767));
    await d.settle();
    expect(t.getTopLeft(d.key('start')), const Offset(0, 728));
    expect(win.boundsFor(s.workArea), size);
    await d.click(d.key('start'));
    await mouse.moveTo(const Offset(395, 230));
    await t.pump(const Duration(milliseconds: 520));
    await d.settle();
    expect(t.getBottomLeft(d.key('start-panel')), const Offset(0, 728));
    expect(t.getTopLeft(d.key('start')), const Offset(0, 728));
    await d.press(.escape);
    expect(t.getTopLeft(d.key('start')), const Offset(0, 766));
    expect(win.boundsFor(s.workArea), size);
    await mouse.moveTo(const Offset(300, 767));
    await d.settle();
    await mouse.moveTo(const Offset(500, 500));
    await t.pump(const Duration(milliseconds: 210));
    expect(t.getTopLeft(d.key('start')), const Offset(0, 728));
    await t.pump(const Duration(milliseconds: 360));
    await d.settle();
    expect(t.getTopLeft(d.key('start')), const Offset(0, 766));
  });

  testWidgets('拉伸内沿到两行并还原；侧栏记忆列数，分组预览沿侧边排列并切换窗口', (t) async {
    await mount(t);
    p.update((p) => p.lockTaskbar = false);
    final a = s.launch(.explorer);
    await d.settle();
    s.launch(.explorer, newWindow: true);
    await d.settle();
    await release(await drag('resize-taskbar', const Offset(450, 690)));
    expect(p.taskbarRows, 2);
    expect(s.workArea, const Size(1280, 688));
    expect(t.getSize(d.key('start')), const Size(48, 80));
    expect(t.getTopLeft(d.key('task-explorer')).dy, 728);
    await d.save('dock-two-rows');
    p.update((p) => p.taskbarEdge = .left);
    await d.settle();
    expect(p.taskbarColumns, 1);
    await release(await drag('resize-taskbar', const Offset(125, 435)));
    expect(p.taskbarColumns, 2);
    expect(s.workArea, const Size(1156, 768));
    expect(s.taskGroup(.explorer), hasLength(2));
    expect(s.draggingApp.value, isNull);
    var drags = 0;
    s.draggingApp.addListener(() => drags++);
    await d.click(d.key('task-explorer'));
    expect(drags, 0, reason: '未移动时不进入拖放状态');
    expect(s.preview.value?.name, 'explorer');
    expect(find.byType(WinWindowPreview), findsNWidgets(2));
    final preview = t.getRect(find.byType(WinFlyoutSurface));
    expect(preview.left, 124);
    expect(preview.size, const Size(228, 344));
    await d.save('dock-group');
    await d.click(find.byType(WinWindowPreview).first);
    expect(a.active, true);
    p.update((p) => p.taskbarEdge = .bottom);
    await d.settle();
    expect(s.workArea, const Size(1280, 688));
    await release(await drag('resize-taskbar', const Offset(645, 746)));
    expect(p.taskbarRows, 1);
  });

  testWidgets('窄屏与双倍文字，侧边栏保留工作区宽度与时钟，滚动键可达最末任务', (t) async {
    await mount(t, size: const Size(320, 300), scale: 2);
    p.update((p) {
      p.taskbarEdge = .right;
      p.taskbarColumns = 3;
      p.showBattery = true;
    });
    final win = s.launch(.notepad);
    await d.settle();
    expect(s.workArea.width, closeTo(320, .0001));
    expect(win.maximized, true);
    expect(d.key('tray-clock').hitTestable(), findsOne);
    final next = find.byWidgetPredicate((w) => w is WinCommandButton && w.semanticLabel == '向下滚动任务栏');
    if (next.evaluate().isNotEmpty) await d.click(next);
    expect(d.key('task-notepad').hitTestable(), findsOne);
    await d.click(d.key('tray-clock'));
    await d.save('dock-narrow');
    expect(s.panel.value, ShellPanel.clock);
  });
}
