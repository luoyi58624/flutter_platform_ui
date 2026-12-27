import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;

  Future<void> setup(WidgetTester t, {bool small = false}) async {
    d = DeskHarness(t, Applications.build, dark: small);
    await d.mount(size: small ? const Size(320, 348) : const Size(1280, 768), scale: small ? 2 : 1);
  }

  Future<void> meta(WidgetTester t, LogicalKeyboardKey key, {bool ctrl = true}) async {
    await t.sendKeyDownEvent(.metaLeft);
    await d.press(key, ctrl: ctrl);
    await t.sendKeyUpEvent(.metaLeft);
    await d.settle();
  }

  Finder preview(WinWindow w) => d.key('view-window-${(w.id as AppInstance).pid}');

  Future<void> drag(WidgetTester t, WinWindow w, String id) async {
    final from = t.getCenter(preview(w));
    final target = t.getCenter(d.key(id));
    final mouse = await t.startGesture(from, kind: PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(12, 4));
    await t.pump();
    await mouse.moveTo(target);
    await t.pump(const Duration(milliseconds: 400));
    await mouse.up();
    await d.settle();
  }

  testWidgets('新建与重命名桌面，跨桌面打开同一应用，合并后草稿与焦点保留', (t) async {
    await setup(t);
    final s = d.session;
    final one = s.launch(.notepad);
    await d.settle();
    await d.type('没保存的文字');
    final editor = t.state<InputState>(find.byType(WinTextEditor));
    await d.click(d.key('task-view'));
    await d.click(d.key('new-desktop'));
    expect(s.windows.workspaces, hasLength(2));
    expect(s.windows.active, isNull);
    expect(DeskLabels.text('没有打开的窗口'), findsOne);
    await d.press(.f2);
    await d.type('  演示  ', enter: true);
    final second = s.windows.currentWorkspace;
    expect(second.name, '演示');
    await d.click(d.key('inspect-desktop-1'));
    expect(s.panel.value, ShellPanel.none);
    final two = s.launch(.notepad);
    await d.settle();
    expect(two, isNot(same(one)));
    expect(s.taskGroup(.notepad).single.window, two);
    expect(s.running(.notepad), hasLength(2));
    expect(s.switchOrder, [two]);
    s.prefs.update((p) => p.showAllDesktopTasks = true);
    expect(s.taskGroup(.notepad), hasLength(2));
    expect(s.switchOrder, [two]);
    s.prefs.update((p) => p.switchAllDesktopWindows = true);
    expect(s.switchOrder, [two, one]);
    await meta(t, .arrowLeft);
    expect(one.active, isTrue);
    expect(editor.text, '没保存的文字');
    expect(editor.focused, isTrue);
    await meta(t, .arrowRight);
    expect(two.active, isTrue);
    await meta(t, .f4);
    expect(second.closed, isTrue);
    expect(two.workspace, one.workspace);
    expect(s.windows.workspaces, hasLength(1));
    expect(editor.text, '没保存的文字');
    await meta(t, .keyD);
    expect(s.windows.workspaces, hasLength(2));
    expect(s.panel.value, ShellPanel.none);
  });

  testWidgets('任务视图拖进新桌面再拖回；通过菜单共享、取消共享窗口，保留贴靠及最小化状态', (t) async {
    await setup(t);
    final s = d.session;
    final files = s.launch(.explorer)..arrange(.left);
    await d.settle();
    final calc = s.launch(.calculator);
    await d.settle();
    calc.minimize();
    final settings = s.launch(.settings)..arrange(.right);
    await d.settle();
    await d.click(d.key('task-view'));
    await d.save('task-view');
    await drag(t, files, 'new-desktop');
    final other = s.windows.workspaces.last;
    expect(other.active, isFalse);
    expect(files.workspace, other);
    expect(files.mode, WinWindowMode.left);
    expect(preview(files), findsOne);
    expect(preview(calc), findsNothing);
    await drag(t, files, 'inspect-desktop-0');
    expect(files.onCurrentWorkspace, isTrue);
    expect(files.mode, WinWindowMode.left);
    void share() {
      final menu = t.widget<WinContextMenu>(
        find.ancestor(of: preview(calc), matching: find.byType(WinContextMenu)).first,
      );
      menu.getItems!().firstWhere((item) => item.title == '在所有桌面上显示此窗口').onPressed!();
    }

    share();
    await d.settle();
    expect(other.windows.single, calc);
    expect(calc.minimized, isTrue);
    await d.save('task-desktops');
    await d.press(.arrowRight, ctrl: true);
    expect(preview(settings), findsNothing);
    expect(preview(calc), findsOne);
    share();
    await d.settle();
    expect(calc.workspace, other);
    expect(calc.onEveryWorkspace, isFalse);
    await d.press(.enter);
    expect(calc.active, isTrue);
    expect(other.active, isTrue);
    expect(s.panel.value, ShellPanel.none);
  });

  testWidgets('小屏任务视图支持键盘浏览长窗口列表、删除和关闭桌面，不误触窗口或面板', (t) async {
    await setup(t, small: true);
    final s = d.session;
    final first = s.launch(.calculator);
    final last = s.launch(.notepad);
    await d.settle();
    expect(s.shellFocus.hasFocus, isTrue);
    await meta(t, .tab, ctrl: false);
    expect(s.panel.value, ShellPanel.taskView);
    await d.press(.end);
    expect(t.widget<WinWindowPreview>(preview(first)).selected, true);
    await d.press(.delete);
    expect(first.closed, isTrue);
    expect(last.closed, isFalse);
    for (var i = 0; i < 3; i++) {
      await d.press(.keyD, ctrl: true);
    }
    expect(s.windows.workspaces, hasLength(4));
    expect(d.key('inspect-desktop-3').hitTestable(), findsOne);
    await d.save('task-desktops-compact');
    await d.press(.f4, ctrl: true);
    expect(s.windows.workspaces, hasLength(3));
    await d.press(.escape);
    expect(s.panel.value, ShellPanel.none);
  });
}
