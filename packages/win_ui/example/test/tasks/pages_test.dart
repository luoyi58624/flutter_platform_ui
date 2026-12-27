import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('使用历史只在确认后清除，不结束现有任务；双击历史项还原应用', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true, page: .history);
    expect(d.session.launches[DeskApp.explorer], 2);
    expect(d.controller.data.length, DeskApp.values.where((app) => app.shownInStart).length);
    await d.click(d.key('task-field-transfer'));
    expect(d.controller.data.first['id'], DeskApp.edge);
    await d.save('tasks-history');
    final clear = d.key('task-history-clear');
    await d.click(clear);
    await d.press(LogicalKeyboardKey.escape);
    expect(d.session.launches[DeskApp.explorer], 2);
    await d.click(clear);
    await d.click(find.byWidgetPredicate((w) => w is WinButton && w.child == '删除'));
    expect(d.session.launches, isEmpty);
    expect(d.session.running(.explorer), hasLength(2));
    await d.click(d.row(DeskApp.edge), twice: true);
    expect(d.session.running(.edge).single.window.active, isTrue);
  });

  testWidgets('启动项和会话共享状态、发布者开关及各页的选择单独保留', (t) async {
    final d = TaskFixture(t);
    await d.setup(page: .startup);
    expect(t.widget<WinButton>(d.primary).disabled, isTrue);
    await d.click(d.row(DeskApp.calendar));
    await d.click(d.primary);
    expect(d.session.prefs.startup, contains(DeskApp.calendar));
    expect(t.widget<WinButton>(d.primary).child, '禁用(D)');
    await d.save('tasks-startup');
    d.menu('查看(V)').children.singleWhere((item) => item.title == '显示发布者').onPressed!();
    await d.settle();
    expect(d.key('task-field-publisher'), findsNothing);
    await d.tab(.users);
    await d.click(d.row('current'));
    expect(t.widget<WinButton>(d.primary).child, '锁定(L)');
    await d.tab(.startup);
    expect(d.controller.currentRowKey, DeskApp.calendar);
    await d.click(d.row(DeskApp.calendar), twice: true);
    expect(d.session.prefs.startup, isEmpty);
    d.session.prefs.update((p) => p.startup.add(.calendar));
    await d.settle();
    expect(t.widget<WinButton>(d.primary).child, '禁用(D)');
  });

  testWidgets('用户明细只列本地用户，方向键折叠回父项，子进程可结束', (t) async {
    final d = TaskFixture(t, dark: true);
    await d.setup(running: true, page: .users);
    final pid = d.session.running(.notepad).single.pid;
    expect(d.controller.data, hasLength(1));
    await d.click(d.expand('current'));
    expect(d.controller.data, hasLength(1 + d.model.processes.where((p) => p.user).length));
    expect(d.controller.data.map((row) => row['id']), isNot(contains(TaskService.audio.initialPid)));
    await d.click(d.row(pid));
    await d.save('tasks-users');
    expect(d.controller.focusNode!.hasPrimaryFocus, isTrue);
    await d.press(LogicalKeyboardKey.arrowLeft);
    expect(d.controller.currentRowKey, isNot(pid));
    await d.press(LogicalKeyboardKey.arrowLeft);
    expect(d.controller.data, hasLength(1));
    await d.press(LogicalKeyboardKey.arrowRight);
    await d.click(d.row(pid));
    await d.click(d.primary);
    expect(d.session.running(.notepad), isEmpty);
    expect(d.row(pid), findsNothing);
  });

  testWidgets('服务启停、重新分配 PID、定位详情和受保护服务', (t) async {
    final d = TaskFixture(t);
    await d.setup(page: .services);
    const service = TaskService.audio;
    final old = d.model.pidFor(service);
    await d.click(d.row(service));
    expect(t.widget<WinButton>(d.primary).child, '停止(T)');
    await d.save('tasks-services');
    await d.click(d.primary);
    expect(d.model.pidFor(service), isNull);
    expect(d.model.processes.any((p) => p.pid == old), isFalse);
    expect(t.widget<WinButton>(d.primary).child, '开始(S)');
    await d.click(d.primary);
    final next = d.model.pidFor(service);
    expect(next, isNotNull);
    expect(next, isNot(old));
    await d.command(service, '重新启动(R)');
    final restart = d.model.pidFor(service)!;
    expect(restart, isNot(next));
    await d.command(service, '转到详细信息(D)');
    expect(d.controller.currentRowKey, restart);
    expect(d.row(restart), findsOne);
    await d.save('tasks-details');
    await d.command(restart, '转到服务(S)');
    expect(d.controller.currentRowKey, service);
    await d.click(d.row(TaskService.network));
    expect(t.widget<WinButton>(d.primary).disabled, isTrue);
    await d.click(d.row(TaskService.network), right: true);
    expect(d.commands.singleWhere((item) => item.title == '停止(T)').disabled, isTrue);
    await d.press(LogicalKeyboardKey.escape);
  });

  testWidgets('键盘切换页签、简略详情往返、置顶与文件菜单运行新任务', (t) async {
    final d = TaskFixture(t);
    await d.setup();
    await d.click(d.row(DeskApp.tasks));
    await d.press(LogicalKeyboardKey.tab, ctrl: true);
    expect(d.key('task-plot'), findsOne);
    await d.press(LogicalKeyboardKey.tab, ctrl: true, shift: true);
    expect(d.controller.currentRowKey, DeskApp.tasks);
    await d.press(LogicalKeyboardKey.keyD, alt: true);
    expect(d.key('quick-tasks'), findsOne);
    await d.press(LogicalKeyboardKey.keyD, alt: true);
    expect(d.table, findsOne);
    final top = d.menu('选项(O)').children.first;
    top.onPressed!();
    await d.settle();
    expect(d.tasks.alwaysOnTop, isTrue);
    top.onPressed!();
    await d.settle();
    await d.press(LogicalKeyboardKey.keyF, alt: true);
    await d.save('tasks-file-menu');
    await d.press(LogicalKeyboardKey.enter);
    expect(d.session.running(.run).single.route.value, 'new-task');
    expect(d.window, isNot(d.tasks));
  });

  testWidgets('小窗口大字体逐页往返，切换期间不残留上一个列表的选中项', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true, scale: 2);
    d.tasks.setBounds(const Rect.fromLTWH(15, 55, 320, 271));
    await d.settle();
    for (final page in TaskPage.values) {
      d.session.launch(.tasks, page: page.name);
      await d.settle();
      if (page == .performance) {
        expect(d.key('choose-device'), findsOne);
      } else {
        expect(d.controller.currentRowKey, isNull);
      }
      await d.save('tasks-small-${page.name}');
    }
  });
}
