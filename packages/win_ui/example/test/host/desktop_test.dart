import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/explorer/app.dart';
import 'package:win_example/src/host/explorer.dart';
import 'package:win_example/src/host/folder.dart' show HostOrder;
import 'package:win_example/src/host/tasks.dart';
import 'package:win_example/src/tasks/app.dart';
import 'package:win_example/src/ui.dart';

import '../../../test/support/pixels.dart';
import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';
import 'source.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late TestMachine source;
  late DeskHarness d;

  Future<void> setup(WidgetTester t, {bool useHost = true, bool dark = false}) async {
    source = TestMachine();
    d = DeskHarness(t, Applications.build, machine: source, useHost: useHost, dark: dark);
    await d.mount();
    t.view.physicalSize = t.view.physicalSize * 1.75;
    t.view.devicePixelRatio = 1.75;
    await d.settle();
    addTearDown(() => unawaited(source.updates.close()));
  }

  testWidgets('开关：默认零读取；任务栏切换不改变已打开的模拟窗口和虚拟地址', (t) async {
    await setup(t, useHost: false);
    final s = d.session;
    final virtual = s.launch(.explorer, file: s.files.documents);
    final tasks = s.launch(.tasks);
    await d.settle();
    expect(source.roots + source.samples, 0);
    expect(find.byType(ExplorerApp), findsOne);
    expect(find.byType(TasksApp), findsOne);
    await d.click(d.key('taskbar-space'), right: true);
    await d.save('host-menu');
    await d.click(DeskLabels.text('本机数据（只读）'));
    expect(s.useHost, isTrue);
    expect(source.roots, 1);
    expect(find.byType(HostExplorer), findsOne);
    expect(s.pasteTarget, isNull);
    expect((d.window.id as AppInstance).file, isNull);
    expect(s.launch(.explorer, file: s.files.documents), same(virtual));
    s.pressTask(.tasks);
    await d.settle();
    expect(find.byType(HostTasks), findsOne);
    expect(source.samples, greaterThanOrEqualTo(1));
    final local = d.window;
    s.toggleHost();
    await d.settle();
    expect(local.closed, isTrue);
    expect(virtual.closed || tasks.closed, isFalse);
    expect(s.launch(.tasks), same(tasks));
    expect(s.running(.explorer).single.file, same(s.files.documents));
    expect(s.instances.every((i) => i.machine == null), isTrue);
    tasks.close();
    virtual.close();
    await d.settle();
  });

  testWidgets('本机文件滚到末页的首帧就有系统类型，窄列不换行', (t) async {
    source = .new()..onDirectory = (_) => .value([for (var i = 100; i < 150; i++) .new('$i.xlsx', 0, 1024, 0)]);
    addTearDown(() => unawaited(source.updates.close()));
    d = .new(t, Applications.build, machine: source, useHost: true);
    d.session.openPlace(.downloads);
    d.window.setBounds(const .fromLTWH(12, 12, 1000, 350));
    await d.mount();
    final table = t.widget<WinDetailsView>(find.byType(WinDetailsView)).controller;
    table.setColumnWidth(HostOrder.type, 76);
    await d.settle();
    expect(d.key('host-file-149.xlsx'), findsNothing);
    expect(await table.scrollTo('149.xlsx'), isTrue);
    await t.pump();
    expect(d.key('host-file-149.xlsx'), findsOne);
    expect(DeskLabels.text('XLSX 文件'), findsNothing);
    final name = t.getRect(DeskLabels.text('149.xlsx'));
    final type = t.getRect(DeskLabels.text('Microsoft Excel 工作表').last);
    expect(type.height, closeTo(name.height, .01));
    expect(type.center.dy, closeTo(name.center.dy, .01));
    expect(source.icons, 1);
    expect(source.reads, 1);
  });

  testWidgets('路径：此电脑、已知目录、文件属性、返回和隐藏，不能经由命令行或粘贴执行', (t) async {
    await setup(t);
    final s = d.session;
    s.openEntry(s.files.computer);
    await d.settle();
    expect(source.roots, 1);
    await d.save('host-home');
    await d.click(d.key('host-location-${TestMachine.downloads}'), twice: true);
    expect(source.reads, 1);
    expect(source.watched, 1);
    expect(d.key('host-file-使用说明.txt'), findsOne);
    expect(d.key('host-file-隐藏项目.txt'), findsNothing);
    expect(s.pasteTarget, isNull);
    await d.save('host-explorer');
    await d.click(d.key('host-file-使用说明.txt'), twice: true);
    expect(DeskLabels.text('使用说明.txt 属性'), findsOne);
    expect(s.instances, hasLength(1));
    await d.press(.escape);
    await d.click(d.key('host-file-项目资料'), twice: true);
    expect(source.reads, 2);
    await d.press(.arrowLeft, alt: true);
    expect(d.key('host-file-使用说明.txt'), findsOne);
    await d.click(d.key('host-file-使用说明.txt'), right: true);
    expect(DeskLabels.text('删除(D)'), findsNothing);
    await d.click(DeskLabels.text('隐藏的项目(H)'));
    expect(d.key('host-file-隐藏项目.txt'), findsOne);
    await d.press(.keyL, ctrl: true);
    await d.type('notepad.exe', enter: true);
    expect(s.instances, hasLength(1));
    expect(source.reads, 3);
    await d.type('C:\\', enter: true);
    expect(source.reads, 4);
    await d.press(.f5);
    expect(source.reads, 5);
    d.window.close();
    await d.settle();
    expect(source.watched, 0);
  });

  testWidgets('可见性：锁屏、最小化、恢复、关闭都正确控制监视和采样', (t) async {
    await setup(t);
    final s = d.session;
    final files = s.launch(.explorer);
    await d.settle();
    await d.click(d.key('host-location-${TestMachine.downloads}'), twice: true);
    final tasks = s.launch(.tasks);
    await d.settle();
    expect(source.samples, greaterThanOrEqualTo(1));
    expect(source.watched, 1);
    files.minimize();
    tasks.minimize();
    await d.settle();
    final samples = source.samples;
    expect(source.watched, 0);
    await t.pump(const .new(seconds: 2));
    expect(source.samples, samples);
    tasks.activate();
    files.activate();
    await d.settle();
    expect(source.samples, greaterThan(samples));
    expect(source.watched, 1);
    s.screen.value = .locked;
    await d.settle();
    expect(source.watched, 0);
    final locked = source.samples;
    await t.pump(const .new(seconds: 2));
    expect(source.samples, locked);
    s.screen.value = .desktop;
    await d.settle();
    expect(source.watched, 1);
    s.toggleHost();
    await d.settle();
    expect(source.watched, 0);
    final stopped = source.samples;
    await t.pump(const .new(seconds: 3));
    expect(source.samples, stopped);
  });

  testWidgets('采样：进程数据、整行悬停、排序、只读上下文菜单和物理 I/O 图表', (t) async {
    await setup(t);
    final tasks = d.session.launch(.tasks);
    await d.settle();
    await t.pump(const .new(seconds: 1));
    await d.settle();
    expect(d.key('host-pid-2448'), findsOne);
    expect(source.windowIcons, 3);
    expect(DeskLabels.text('4.0%'), findsOne);
    expect(DeskLabels.text('17%'), findsWidgets);
    await t.tap(d.key('host-field-cpu'));
    await d.settle();
    final rect = t.getRect(d.key('host-pid-2448'));
    final mouse = await t.createGesture(kind: .mouse);
    await mouse.addPointer(location: .zero);
    try {
      await mouse.moveTo(rect.center);
      await d.settle();
      // 名称的 Row 随字体收缩。按表格实际行高找顶边，避开测试方块字体和真实字形。
      final table = find.byType(WinDetailsView);
      final rowTop = rect.center.dy - t.widget<WinDetailsView>(table).rowHeight / 2;
      final strip = await Pixels.read(t, d.root, region: .fromLTWH(0, rowTop + 2, t.getRect(table).right, 1));
      for (final name in ['name', 'pid', 'threads', 'cpu', 'memory', 'read', 'write']) {
        final x = t.getCenter(d.key('host-field-$name')).dx * t.view.devicePixelRatio;
        strip.check(x.round(), 0, 0xe5f3ff);
      }
      await d.save('host-tasks');
    } finally {
      await mouse.removePointer();
    }
    await d.click(d.key('host-pid-2448'), right: true);
    expect(DeskLabels.containing('结束任务'), findsNothing);
    expect(DeskLabels.text('属性(R)'), findsOne);
    await d.press(.escape);
    await d.click(d.key('host-performance'));
    expect(find.byType(WinHistoryChart), findsNWidgets(5));
    await d.click(d.key('host-resource-disk'));
    for (var i = 0; i < 8; i++) {
      await t.pump(const .new(seconds: 1));
    }
    expect(DeskLabels.text('读取速度'), findsOne);
    expect(DeskLabels.text('写入速度'), findsOne);
    await d.save('host-performance');
    tasks.close();
    await d.settle();
  });

  testWidgets('窄窗：最小尺寸、深色和大字体下可导航、切换性能页和关闭', (t) async {
    await setup(t, dark: true);
    final s = d.session;
    s.prefs.update((p) => p.textScale = 1.5);
    final files = s.launch(.explorer)..setBounds(const .fromLTWH(24, 36, 340, 245));
    await d.settle();
    await d.press(.keyL, ctrl: true);
    await d.type(TestMachine.downloads, enter: true);
    await d.settle();
    expect(source.reads, 1);
    final tasks = s.launch(.tasks)..setBounds(const .fromLTWH(402, 36, 350, 260));
    await d.settle();
    await d.click(d.key('host-performance'));
    expect(find.byType(WinHistoryChart), findsOne);
    await d.save('host-small-dark');
    files.close();
    tasks.close();
    await d.settle();
  });
}
