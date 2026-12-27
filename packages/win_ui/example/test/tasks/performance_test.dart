import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  testWidgets('性能页 CPU 单图、多核、内核曲线、双击图形摘要与键盘返回', (t) async {
    final d = TaskFixture(t);
    await d.setup(page: .performance);
    Finder chart() => find.descendant(of: d.key('task-plot'), matching: find.byType(WinHistoryChart));
    expect(chart(), findsOne);
    expect(t.widget<WinHistoryChart>(chart()).samples, hasLength(61));
    expect(find.byType(WinHistoryChart), findsNWidgets(7));
    final plot = t.getRect(chart());
    expect(t.getRect(DeskLabels.text('100%')).right, closeTo(plot.right, 1));
    expect(t.getRect(DeskLabels.text('0').last).right, closeTo(plot.right, 1));
    expect(t.getRect(DeskLabels.containing('i7-1165G7')).right, closeTo(plot.right, 1));
    expect(t.getRect(DeskLabels.text('正常运行时间')).top, greaterThan(t.getRect(DeskLabels.text('句柄')).bottom));
    await d.save('tasks-cpu');
    final menu = d.menu('查看(V)').children;
    menu.singleWhere((item) => item.title == '将图形更改为').children.last.onPressed!();
    menu.singleWhere((item) => item.title == '显示内核时间').onPressed!();
    await d.settle();
    expect(chart(), findsNWidgets(8));
    expect(t.widget<WinHistoryChart>(chart().first).secondary, hasLength(61));
    final first = t.getRect(chart().first);
    final fifth = t.getRect(chart().at(4));
    expect(first.top, closeTo(plot.top, 1));
    expect(fifth.top - first.bottom, closeTo(3, 1));
    expect(fifth.bottom, closeTo(plot.bottom, 1));
    await d.save('tasks-cores');
    await d.click(d.key('task-plot'), twice: true);
    expect(find.byType(WinMenuBar), findsNothing);
    expect(chart(), findsNWidgets(8));
    await d.save('tasks-summary');
    await d.press(LogicalKeyboardKey.escape);
    expect(find.byType(WinMenuBar), findsOne);
  });

  testWidgets('内存组成、磁盘读写与无线收发同源，切换不同设备不重置一分钟历史', (t) async {
    final d = TaskFixture(t);
    await d.setup();
    await d.tab(.performance);
    final monitor = d.model;
    await d.click(d.key('device-memory'));
    expect(DeskLabels.text('内存组成'), findsOne);
    await d.save('tasks-memory');
    await d.click(d.key('device-systemDisk'));
    expect(DeskLabels.text('磁盘传输速率'), findsOne);
    await d.save('tasks-disk');
    await d.click(d.key('device-dataDisk'));
    expect(DeskLabels.text('SATA SSD 512 GB'), findsOne);
    await d.click(d.key('device-network'));
    expect(DeskLabels.text('吞吐量'), findsOne);
    await d.save('tasks-network');
    d.session.prefs.setAirplane(true);
    await d.settle();
    expect(monitor.latest.received, 0);
    expect(DeskLabels.text('未连接'), findsWidgets);
    await d.click(d.key('device-gpu'));
    expect(DeskLabels.text('Video Decode'), findsOne);
    expect(monitor.history, hasLength(61));
    await d.save('tasks-gpu');
    await d.press(LogicalKeyboardKey.home);
    expect(DeskLabels.text('利用率'), findsOne);
  });

  testWidgets('从不同设备进入资源详情按对应指标降序，不保留过时设备列', (t) async {
    final d = TaskFixture(t);
    await d.setup(running: true);
    for (final (name, field) in const [
      ('network', 'network'),
      ('systemDisk', 'disk'),
      ('memory', 'private'),
      ('gpu', 'gpu'),
      ('cpu', 'cpu'),
    ]) {
      d.session.launch(.tasks, page: name);
      await d.settle();
      await d.click(d.key('tasks-resource-details'));
      expect(d.controller.sortState?.ascending, isFalse);
      expect((d.controller.sortState!.columnKey as Enum).name, field);
      expect(d.key('task-field-$field'), findsOne);
      if (field != 'network') expect(d.key('task-field-network'), findsNothing);
    }
  });

  testWidgets('更新速度、手动刷新和最小化停采样，关闭后不再持有时钟', (t) async {
    final d = TaskFixture(t);
    await d.setup();
    final monitor = d.model;
    final speeds = d.menu('查看(V)').children.singleWhere((m) => m.title == '更新速度(U)').children;
    speeds.last.onPressed!();
    await d.settle();
    final tick = monitor.tick;
    await t.pump(const Duration(seconds: 5));
    expect(monitor.tick, tick);
    expect(DeskLabels.text('已暂停'), findsOne);
    await d.click(d.row(TaskGroup.apps));
    await d.press(LogicalKeyboardKey.f5);
    expect(monitor.tick, tick + 1);
    speeds.first.onPressed!();
    await d.settle();
    await t.pump(const Duration(seconds: 2));
    expect(monitor.tick, greaterThan(tick + 1));
    d.tasks.minimize();
    await d.settle();
    final stopped = monitor.tick;
    await t.pump(const Duration(seconds: 8));
    expect(monitor.tick, stopped);
    d.tasks.activate();
    await d.settle();
    await t.pump(const Duration(seconds: 2));
    expect(monitor.tick, greaterThan(stopped));
    d.tasks.close();
    await d.settle();
    await t.pump(const Duration(seconds: 4));
    expect(t.takeException(), isNull);
  });

  testWidgets('缩小性能页切换到设备选择菜单，深色高倍率及视图往返不溢出', (t) async {
    final d = TaskFixture(t, dark: true);
    await d.setup(page: .performance, scale: 1.6);
    await d.save('tasks-cpu-dark');
    d.tasks.setBounds(const Rect.fromLTWH(82, 69, 360, 313));
    await d.settle();
    expect(d.key('choose-device'), findsOne);
    await d.save('tasks-narrow');
    for (final device in Resource.values) {
      d.session.launch(.tasks, page: device.name);
      await d.settle();
      expect(d.model.history, hasLength(61));
    }
    d.tasks.arrange(.maximized);
    await d.settle();
    await d.click(d.key('device-memory'));
    await d.save('tasks-large-fonts');
  });
}
