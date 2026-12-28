import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/host/control.dart';
import 'package:win_example/src/host/explorer.dart';
import 'package:win_example/src/host/tasks.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';
import 'control_source.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late ControlSource source;
  late DeskHarness d;
  Finder action(String caption) => find.byWidgetPredicate((w) => w is WinButton && w.child == caption);

  Future<void> setup(WidgetTester t, {bool narrow = false}) async {
    source = ControlSource();
    d = DeskHarness(t, Applications.build, machine: source, useHost: true, dark: narrow);
    await d.mount();
    addTearDown(() => unawaited(source.updates.close()));
    if (narrow) d.session.prefs.update((p) => p.textScale = 1.5);
    final window = d.session.launch(.tasks);
    if (narrow) window.setBounds(const .fromLTWH(24, 36, 350, 260));
    await d.settle();
    await t.pump(const .new(seconds: 1));
    await d.settle();
  }

  testWidgets('双击切换、关闭主窗口、受保护进程禁用结束、危险操作默认取消', (t) async {
    await setup(t);
    final key = (pid: 2582, start: source.start + 1);
    await d.click(d.key('host-pid-2582'), twice: true);
    expect(source.calls.single, (TaskAction.switchTo, key));
    await d.click(d.key('host-pid-2582'), right: true);
    await d.save('live-process-menu');
    await d.click(DeskLabels.text('关闭窗口(C)'));
    expect(source.calls.last, (TaskAction.close, key));
    await d.click(d.key('host-pid-2716'));
    expect(t.widget<WinButton>(d.key('host-end-task')).disabled, isTrue);
    await d.press(.delete);
    expect(DeskLabels.text('结束任务'), findsNothing);
    await d.click(d.key('host-pid-2582'));
    await d.click(d.key('host-end-task'));
    expect(DeskLabels.containing('PID 2582'), findsOne);
    await d.save('live-end-confirm');
    await d.press(.enter);
    expect(source.calls, hasLength(2));
    await d.click(d.key('host-end-task'));
    await d.click(action('结束任务'));
    expect(source.calls.last, (TaskAction.end, key));
    d.window.close();
    await d.settle();
  });

  testWidgets('确认期间 PID 已复用，不重放旧请求，也不向新进程发送命令', (t) async {
    await setup(t);
    await d.click(d.key('host-pid-2448'));
    await d.press(.delete);
    expect(DeskLabels.containing('PID 2448'), findsOne);
    source.start += 123456789;
    await t.pump(const .new(seconds: 1));
    await d.settle();
    await d.click(action('结束任务'));
    expect(source.calls, isEmpty);
    expect(DeskLabels.containing('原进程已退出'), findsOne);
    await d.press(.escape);
    expect(t.widget<WinButton>(d.key('host-end-task')).disabled, isTrue);
    d.window.close();
    await d.settle();
  });

  testWidgets('筛选转到详细信息、设置优先级、打开映像所在目录并选中', (t) async {
    await setup(t);
    final key = (pid: 2582, start: source.start + 1);
    await d.press(.keyF, ctrl: true);
    await d.type('2582');
    expect(d.key('host-pid-2448'), findsNothing);
    await d.click(d.key('host-pid-2582'), right: true);
    await d.click(DeskLabels.text('转到详细信息(D)'));
    expect(d.key('host-field-parent'), findsOne);
    expect(t.widget<WinButton>(d.key('host-end-task')).disabled, isFalse);
    await d.save('live-details');
    await d.click(d.key('host-pid-2582'), right: true);
    await d.click(DeskLabels.text('设置优先级(P)'));
    await d.click(DeskLabels.text('低于正常'));
    await d.click(action('更改优先级'));
    expect(source.calls.single, (TaskPriority.belowNormal, key));
    await d.click(d.key('host-pid-2582'), right: true);
    await d.click(DeskLabels.text('打开文件所在的位置(O)'));
    expect(source.calls.last, ('info', key));
    expect(find.byType(HostExplorer), findsOne);
    expect(d.key('host-file-记事本.exe'), findsOne);
    expect(DeskLabels.containing('已选择 1 个项目'), findsOne);
    d.session.toggleHost();
    await d.settle();
  });

  testWidgets('文件菜单运行任务：浏览只填入路径，提交才启动，取消不执行', (t) async {
    await setup(t);
    await d.click(find.byKey(const ValueKey<Object>('文件(F)')).first);
    await d.click(DeskLabels.text('运行新任务(N)'));
    await d.click(d.key('host-browse-task'));
    expect(source.calls, ['browse']);
    await d.save('live-create-task');
    await d.click(d.key('host-start-task'));
    expect(source.calls.last, ('run', ControlSource.app));
    await d.click(find.byKey(const ValueKey<Object>('文件(F)')).first);
    await d.click(DeskLabels.text('运行新任务(N)'));
    await d.type('notepad');
    await d.press(.escape);
    expect(source.calls, hasLength(2));
    d.window.close();
    await d.settle();
  });

  testWidgets('本机开关和小窗深色任务栏，停用后所有本机窗口关闭', (t) async {
    await setup(t, narrow: true);
    await d.save('live-compact-tasks');
    await d.click(d.key('taskbar-space'), right: true);
    await d.click(DeskLabels.text('本机资源管理器和任务管理器'));
    expect(d.session.useHost, isFalse);
    expect(find.byType(HostTasks), findsNothing);
    expect(source.calls, isEmpty);
  });
}
