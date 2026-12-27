import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  late WinWindowManager m;
  setUp(() => m = WinWindowManager());
  tearDown(() => m.dispose());

  int serial = 0;
  WinWindow open([Widget? child]) =>
      m.open(id: ++serial, title: '文档 $serial', child: child ?? Text('正文 $serial'), size: const Size(410, 230));

  test('虚拟桌面分别保留焦点、置顶分组与显示桌面的还原记录，跨桌面激活只通知一次', () {
    final first = m.currentWorkspace;
    final a = open()..arrange(.right);
    final b = open()..minimize();
    final c = open()..alwaysOnTop = true;
    a.activate();
    expect(first.frontToBack, [c, a, b]);
    m.toggleDesktop();
    expect(m.showingDesktop, isTrue);
    final second = m.createWorkspace(name: '  工作  ');
    expect(second.name, '工作');
    expect(m.showingDesktop, false);
    expect(m.active, isNull);
    final d = open();
    expect(first.windows, [a, b, c]);
    expect(second.windows, [d]);
    expect(m.windows, [a, b, c, d]);
    first.activate();
    expect(m.showingDesktop, true);
    expect(d.visible, false);
    expect(d.minimized, false);
    m.toggleDesktop();
    expect(b.minimized, true);
    expect(a.visible, true);
    expect(a.mode, WinWindowMode.right);
    a.activate();
    var called = 0;
    m.addListener(() => called++);
    d.activate();
    expect(called, 1);
    expect(m.currentWorkspace, second);
    expect(d.active, true);
    first.activate();
    expect(a.active, true);
    expect(first.frontToBack, [c, a, b]);
    expect(called, 2);
  });

  test('移动、跨桌面显示和取消共享不丢窗口；移除桌面不触发关闭确认或越权访问', () {
    final other = WinWindowManager();
    addTearDown(other.dispose);
    final shared = open()..onEveryWorkspace = true;
    final first = m.currentWorkspace;
    var asked = 0;
    final editor = m.open(
      id: 'dirty',
      title: '未保存',
      child: const Text('正文'),
      canClose: () {
        asked++;
        return false;
      },
    );
    final second = m.createWorkspace();
    expect(shared.visible, true);
    expect(m.active, shared);
    final background = m.createWorkspace(activate: false);
    final top = open();
    expect(editor.moveTo(other.currentWorkspace), false);
    expect(editor.moveTo(second), true);
    expect(editor.moveTo(second), false);
    expect(top.active, true);
    expect(second.frontToBack.first, top);
    top.moveTo(background);
    expect(m.active, editor);
    shared.onEveryWorkspace = false;
    expect(first.windows, isEmpty);
    expect(shared.workspace, second);
    expect(second.close(), true);
    expect(m.currentWorkspace, first);
    expect(first.windows, [shared, editor]);
    expect(editor.active, true);
    expect(editor.moveTo(second), false);
    second.activate();
    expect(second.closed, true);
    expect(second.close(), false);
    expect(asked, 0);
    expect(first.close(), true);
    expect(m.currentWorkspace, background);
    expect(background.close(), false);
    expect(m.windows, [shared, editor, top]);
    expect(editor.close(), false);
    expect(asked, 1);
  });

  test('固定到全部桌面的窗口只有一份最小化状态，其他桌面已还原的窗口不会再被误唤回', () {
    final first = m.currentWorkspace;
    final a = open();
    final shared = open()..onEveryWorkspace = true;
    final second = m.createWorkspace();
    m.toggleDesktop();
    expect(m.showingDesktop, true);
    first.activate();
    expect(a.active, true);
    expect(shared.minimized, true);
    shared.activate();
    second.activate();
    expect(m.showingDesktop, false);
    expect(shared.active, true);
    shared.close();
    expect(m.active, isNull);
    first.activate();
    expect(m.active, a);
  });

  test('随机窗口切换、删除和转移序列始终只有一个前台窗口，所有任务保留有效归属', () {
    final r = math.Random(71);
    for (var i = 0; i < 600; i++) {
      final workspaces = m.workspaces;
      final target = workspaces[r.nextInt(workspaces.length)];
      final tasks = m.windows;
      final w = tasks.isEmpty ? open() : tasks.elementAt(r.nextInt(tasks.length));
      switch (r.nextInt(13)) {
        case 0:
          if (workspaces.length < 8) m.createWorkspace(activate: r.nextBool());
        case 1:
          target.activate();
        case 2:
          target.close();
        case 3:
          w.moveTo(target);
        case 4:
          w.onEveryWorkspace = !w.onEveryWorkspace;
        case 5:
          w.minimize();
        case 6:
          w.activate();
        case 7:
          w.alwaysOnTop = !w.alwaysOnTop;
        case 8:
          w.close();
        case 9:
          if (tasks.length < 16) open();
        case 10:
          m.toggleDesktop();
        case 11:
          m.deactivate();
        case 12:
          w.restore();
      }
      expect(m.currentWorkspace.active, true);
      expect(m.workspaces.where((d) => d.active), hasLength(1));
      expect(m.windows.every((w) => m.workspaces.contains(w.workspace)), true);
      expect(m.stack, unorderedEquals(m.windows));
      expect(m.recent, unorderedEquals(m.windows));
      if (m.active != null) expect(m.recent.first, m.active);
      final unpinned = m.stack.skipWhile((w) => !w.alwaysOnTop);
      expect(unpinned.every((w) => w.alwaysOnTop), true);
      expect(m.windows.where((w) => w.active), m.active == null ? isEmpty : [m.active]);
      expect(m.active?.visible ?? true, true, reason: '操作 $i');
    }
  });

  testWidgets('速览只更改显示，预览最小化和其他桌面的窗口不能唤醒、抢焦点或改变激活历史', (t) async {
    final focus = FocusNode();
    final editor = GlobalKey<InputState>();
    final peek = ValueNotifier<WinWindowPeek?>(null);
    addTearDown(focus.dispose);
    addTearDown(peek.dispose);
    final first = m.currentWorkspace;
    final minimized = open(const Text('收起'))..minimize();
    final front = open(WinInput(key: editor, focusNode: focus, autofocus: true));
    m.createWorkspace();
    final other = open(const Text('第二桌面'));
    first.activate();
    await t.pumpWidget(
      WidgetsApp(
        color: const Color(0xff0078d4),
        builder: (context, _) => ComponentProvider(
          components: const WinComponents(),
          child: ValueListenableBuilder(
            valueListenable: peek,
            builder: (context, value, _) => WinWindowHost(manager: m, peek: value),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final before = editor.currentState;
    final order = m.stack.toList(), recents = m.recent;
    t.testTextInput.enterText('工作记录');
    await t.pumpAndSettle();
    peek.value = const WinWindowPeek.desktop();
    await t.pumpAndSettle();
    expect(find.byType(WinInput), findsNothing);
    expect(focus.hasFocus, true);
    for (final (w, label) in [(minimized, '收起'), (other, '第二桌面')]) {
      peek.value = WinWindowPeek.window(w);
      await t.pumpAndSettle();
      expect(find.text(label), findsOne);
      expect(find.text(label).hitTestable(), findsNothing);
      expect(TickerMode.valuesOf(t.element(find.text(label))).enabled, false);
      expect(m.currentWorkspace, first);
      expect(m.active, front);
      expect(m.stack, order);
      expect(m.recent, recents);
      expect(minimized.minimized, true);
    }
    other.close();
    await t.pumpAndSettle();
    expect(find.byType(WinInput), findsOne);
    expect(editor.currentState, same(before));
    expect(before!.text, '工作记录');
    expect(focus.hasFocus, true);
  });

  testWidgets('跨桌面输入框不重新挂载，离开时不拦截焦点与 ticker，返回后继续编辑', (t) async {
    final first = m.currentWorkspace;
    final focus = FocusNode();
    final key = GlobalKey<InputState>();
    addTearDown(focus.dispose);
    final w = open(
      Center(
        child: WinInput(key: key, focusNode: focus, autofocus: true),
      ),
    );
    await t.pumpWidget(
      WidgetsApp(
        color: const Color(0xff0078d4),
        builder: (context, _) => ComponentProvider(
          components: const WinComponents(),
          child: WinWindowHost(manager: m),
        ),
      ),
    );
    await t.pumpAndSettle();
    final editor = key.currentState!;
    expect(focus.hasFocus, true);
    t.testTextInput.enterText('未保存草稿');
    await t.pumpAndSettle();
    final next = m.createWorkspace();
    await t.pumpAndSettle();
    expect(focus.hasFocus, false);
    expect(w.minimized, false);
    expect(find.byType(WinInput), findsNothing);
    expect(TickerMode.valuesOf(editor.context).enabled, false);
    final second = open();
    await t.pumpAndSettle();
    expect(second.visible, true);
    first.activate();
    await t.pumpAndSettle();
    expect(w.active, true);
    expect(focus.hasFocus, true);
    expect(TickerMode.valuesOf(editor.context).enabled, true);
    expect(key.currentState, same(editor));
    expect(editor.text, '未保存草稿');
    w.moveTo(next);
    await t.pumpAndSettle();
    expect(find.byType(WinInput), findsNothing);
    w.activate();
    await t.pumpAndSettle();
    expect(next.active, true);
    expect(focus.hasFocus, true);
    first.close();
    await t.pumpAndSettle();
    t.testTextInput.enterText('继续编辑');
    await t.pumpAndSettle();
    expect(editor.text, '继续编辑');
  });
}
