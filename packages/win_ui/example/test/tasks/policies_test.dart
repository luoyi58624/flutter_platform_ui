import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_example/src/tasks/system.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  Finder button(String text) => find.byWidgetPredicate((w) => w is WinButton && w.child == text);

  testWidgets('详细信息可隐藏列、选列时取消保留旧值，确认后按线程数排序并还原', (t) async {
    final d = TaskFixture(t);
    await d.setup(page: .details);
    Future<void> choose() async {
      d.menu('查看(V)').children.firstWhere((m) => m.title == '选择列(S)').onPressed!();
      await d.settle();
    }

    await d.click(d.key('task-field-status'), right: true);
    await d.press(LogicalKeyboardKey.keyH);
    expect(d.key('task-field-status'), findsNothing);
    await choose();
    expect(t.widget<WinCheckbox>(d.key('column-name')).disabled, isTrue);
    await d.click(d.key('column-pid'));
    await d.press(LogicalKeyboardKey.escape);
    expect(d.key('task-field-pid'), findsOne);
    await choose();
    await d.click(d.key('column-pid'));
    await d.click(d.key('column-threads'));
    await d.click(d.key('column-priority'));
    await d.save('tasks-columns');
    await d.click(d.key('columns-apply'));
    expect(d.key('task-field-pid'), findsNothing);
    await d.click(d.key('task-field-threads'));
    final ids = d.controller.data.map((row) => row['id']).toList();
    final pool = {for (final process in d.model.processes) process.pid: process.threads};
    expect(pool[ids.first], pool.values.reduce((a, b) => a > b ? a : b));
    await d.save('tasks-threads');
    await d.tab(.services);
    expect(d.controller.sortState, isNull);
    await d.tab(.details);
    expect((d.controller.sortState!.columnKey as Enum).name, 'threads');
    await choose();
    await d.click(d.key('columns-reset'));
    await d.click(d.key('columns-apply'));
    expect(d.key('task-field-pid'), findsOne);
    expect(d.key('task-field-threads'), findsNothing);
    expect(d.controller.sortState, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('从应用右键复用映像文件属性，进程页展示稳定 PID 和资源值', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    final pid = d.session.running(.edge).single.pid;
    await d.command(DeskApp.edge, '属性(R)');
    expect(find.byType(WinDialog), findsOne);
    await d.save('tasks-image');
    await d.press(LogicalKeyboardKey.tab, ctrl: true);
    await d.press(LogicalKeyboardKey.tab, ctrl: true);
    expect(d.key('process-name').hitTestable(), findsOne);
    expect(DeskLabels.text('$pid').hitTestable(), findsOne);
    await d.save('tasks-properties');
    await d.press(LogicalKeyboardKey.escape);
    expect(find.byType(WinDialog), findsNothing);
    expect(d.controller.currentRowKey, DeskApp.edge);
  });

  testWidgets('服务属性：更改启动类型需应用，停止重启即时生效，取消不撤销此前已应用的类型', (t) async {
    final d = TaskFixture(t);
    await d.setup(page: .services);
    const service = TaskService.audio;
    final system = d.model.system;
    final old = d.model.pidFor(service)!;
    await d.click(d.row(service), twice: true);
    expect(d.key('service-start-type'), findsOne);
    await d.save('tasks-service-properties');
    await d.click(d.key('service-restart'));
    expect(d.model.pidFor(service), isNot(old));
    await d.click(d.key('service-start-type'));
    await d.press(LogicalKeyboardKey.end);
    await d.press(LogicalKeyboardKey.enter);
    expect(system.startType(service), ServiceStart.auto);
    expect(t.widget<WinButton>(button('应用(A)')).disabled, isFalse);
    await d.click(button('应用(A)'));
    expect(system.startType(service), ServiceStart.disabled);
    expect(d.model.pidFor(service), isNotNull);
    expect(t.widget<WinButton>(d.key('service-restart')).disabled, isTrue);
    await d.click(d.key('service-stop'));
    expect(t.widget<WinButton>(d.key('service-start')).disabled, isTrue);
    expect(d.model.pidFor(service), isNull);
    await d.save('tasks-disabled-service');
    await d.click(d.key('service-start-type'));
    await d.press(LogicalKeyboardKey.home);
    await d.press(LogicalKeyboardKey.enter);
    await d.click(button('取消'));
    expect(system.startType(service), ServiceStart.disabled);
    expect(t.widget<WinButton>(d.primary).disabled, isTrue);
    await d.command(TaskService.network, '属性(R)');
    expect(t.widget<WinComboBox<ServiceStart>>(d.key('service-start-type')).disabled, isTrue);
    expect(t.widget<WinButton>(d.key('service-stop')).disabled, isTrue);
  });

  testWidgets('设置相关性不能提交空掩码，取消优先级不生效，不同窗口的策略不互相污染', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    final p = d.session.running(.explorer).first.pid;
    final q = d.session.running(.explorer).last.pid;
    final system = d.model.system;
    await d.command(DeskApp.explorer, '转到详细信息(D)');
    expect(d.controller.currentRowKey, p);
    await d.command(p, '设置相关性(F)');
    await d.click(d.key('affinity-all'));
    expect(t.widget<WinButton>(d.key('affinity-apply')).disabled, isTrue);
    await d.click(d.key('affinity-3'));
    await d.click(d.key('affinity-6'));
    await d.save('tasks-affinity');
    await d.click(d.key('affinity-apply'));
    expect(system.policy(p).mask, 72);
    expect(system.policy(q).mask, ProcessPolicy.all);
    await d.click(d.row(p), right: true);
    final priorities = d.commands.singleWhere((m) => m.title == '设置优先级(P)').children;
    final change = priorities.singleWhere((m) => m.title == '高');
    await d.press(LogicalKeyboardKey.escape);
    change.onPressed!();
    await d.settle();
    await d.press(LogicalKeyboardKey.escape);
    expect(system.policy(p).priority, TaskPriority.normal);
    change.onPressed!();
    await d.settle();
    await d.click(button('更改优先级'));
    expect(system.policy(p).priority, TaskPriority.high);
    expect(system.policy(p).mask, 72);
    expect(system.policy(q).priority, TaskPriority.normal);
  });
}
