import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/tasks/app.dart';
import 'package:win_example/src/tasks/resources.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('进程复选框和表头全选、数值排序、折叠展开、调整分组高度保留选择', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount(size: const Size(1120, 736));
    d.session.launch(.resources, page: 'cpu');
    await d.settle();
    final cpu = d.key('res-cpu');
    final first = find.descendant(of: cpu, matching: find.byType(WinDetailsView));
    TableController grid() => t.widget<WinDetailsView>(first).controller;
    final all = d.key('res-all-cpu');
    final row = d.key('res-check-cpu-4');
    await d.click(row);
    expect(t.widget<WinCheckbox>(all).indeterminate, isTrue);
    expect(DeskLabels.text('选择进程或搜索句柄以查看结果。'), findsNothing);
    await d.click(all);
    expect(t.widget<WinCheckbox>(all).value, isTrue);
    await d.click(all);
    expect(t.widget<WinCheckbox>(row).value, isFalse);
    await d.click(find.descendant(of: cpu, matching: DeskLabels.text('PID')));
    expect(grid().sortState!.ascending, isTrue);
    expect(grid().sortedRows(grid().data).first['id'], 4);
    await d.click(d.key('res-row-cpu-4'));
    await d.press(LogicalKeyboardKey.space);
    expect(t.widget<WinCheckbox>(row).value, isTrue);
    final splitter = d.key('res-split-cpu');
    final before = t.getSize(first).height;
    await t.drag(splitter, const Offset(0, 43), kind: PointerDeviceKind.mouse);
    await d.settle();
    expect(t.getSize(first).height, closeTo(before + 43, 1));
    await d.click(find.descendant(of: cpu, matching: DeskLabels.text('进程')));
    expect(first, findsNothing);
    await d.click(find.descendant(of: cpu, matching: DeskLabels.text('进程')));
    expect(t.getSize(first).height, closeTo(before + 43, 1));
    expect(grid().sortState!.columnKey, 1);
    expect(t.widget<WinCheckbox>(row).value, isTrue);
    await d.click(splitter, twice: true);
    expect(t.getSize(first).height, closeTo(before, 1));
    await d.save('resources-filter');
  });

  testWidgets('图表宽度与大小、暂停手动刷新、最小化停采样和关闭释放', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    final w = d.session.launch(.resources);
    await d.settle();
    final monitor = (w.child as ResourcesApp).monitor;
    final split = find.byWidgetPredicate((it) => it is WinSplitter && it.label == '调整图表宽度');
    final first = find.byType(WinHistoryChart).first;
    final width = t.getSize(first).width;
    await t.drag(split, const Offset(-56, 0), kind: PointerDeviceKind.mouse);
    await d.settle();
    expect(t.getSize(first).width, closeTo(width + 56, 1));
    t.widget<WinMenuButton>(d.key('res-chart-size')).items.last.onPressed!();
    await d.settle();
    expect(t.getSize(first).height, greaterThan(150));
    void command(String title) {
      final menu = t.widget<WinMenuBar>(find.byType(WinMenuBar)).items[1];
      menu.children.singleWhere((m) => m.title == title).onPressed!();
    }

    command('停止监视(T)');
    await d.settle();
    final tick = monitor.tick;
    await t.pump(const Duration(seconds: 4));
    expect(monitor.tick, tick);
    await d.press(LogicalKeyboardKey.f5);
    expect(monitor.tick, tick + 1);
    command('开始监视(S)');
    await d.settle();
    await t.pump(const Duration(seconds: 2));
    expect(monitor.tick, greaterThan(tick + 1));
    w.minimize();
    await d.settle();
    final stopped = monitor.tick;
    await t.pump(const Duration(seconds: 2));
    expect(monitor.tick, stopped);
    w.close();
    await d.settle();
    await t.pump(const Duration(seconds: 2));
    expect(t.takeException(), isNull);
  });

  testWidgets('资源监视器在深色放大文字、窄窗和断开网络下可切换图表', (t) async {
    final d = DeskHarness(t, Applications.build, dark: true);
    await d.mount(size: const Size(1050, 730), scale: 1.6);
    final w = d.session.launch(.resources, page: 'cpu');
    await d.settle();
    final pid = find.descendant(of: d.key('res-cpu'), matching: DeskLabels.text('PID'));
    final header = find.ancestor(of: pid, matching: find.byType(WinDetailsHeader));
    expect(t.getSize(header).width, greaterThan(70));
    await d.save('resources-dark');
    w.setBounds(const Rect.fromLTWH(40, 70, 342, 335));
    await d.settle();
    expect(find.byType(WinHistoryChart), findsNothing);
    await d.save('resources-narrow');
    await d.click(d.key('res-charts-toggle'));
    expect(find.byType(WinHistoryChart), findsWidgets);
    await d.click(d.key('res-charts-toggle'));
    d.session.prefs.setAirplane(true);
    for (final tab in ['memory', 'disk', 'network']) {
      d.session.launch(.resources, page: tab);
      await d.settle();
    }
    expect(DeskLabels.text('没有活动的网络连接。'), findsWidgets);
    w.arrange(.maximized);
    await d.settle();
    expect(find.byType(WinHistoryChart), findsWidgets);
    await d.save('resources-offline');
  });

  testWidgets('资源监视器从运行进入，五个视图共享一分钟样本且图表可独立折叠', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount(size: const Size(1040, 710));
    expect(d.session.execute('resmon'), isTrue);
    await d.settle();
    final monitor = (d.window.child as ResourcesApp).monitor;
    expect(monitor.history, hasLength(61));
    expect(find.byType(WinExpander), findsNWidgets(4));
    await d.save('resources-overview');
    await d.click(d.key('res-tab-cpu'));
    expect(DeskLabels.text('选择进程或搜索句柄以查看结果。'), findsOne);
    expect(t.widget<WinHistoryChart>(find.byType(WinHistoryChart).first).darkGrid, isTrue);
    await d.save('resources-cpu');
    await d.click(d.key('res-charts-toggle'));
    expect(find.byType(WinHistoryChart), findsNothing);
    await d.click(d.key('res-charts-toggle'));
    await d.press(LogicalKeyboardKey.tab, ctrl: true);
    expect(d.key('res-physical'), findsOne);
    await d.save('resources-memory');
    await d.click(d.key('res-tab-disk'));
    expect(d.key('res-storage'), findsOne);
    await d.save('resources-disk');
    await d.click(d.key('res-tab-network'));
    expect(d.key('res-ports'), findsOne);
    await d.save('resources-network');
    expect(monitor.history, hasLength(61));
    expect(d.session.launch(.resources), same(d.window));
  });

  testWidgets('从性能打开监视器，输入窗口标题筛选句柄，双击按 PID 返回详细信息', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount();
    final note = d.session.launch(.notepad)..minimize();
    final pid = (note.id as AppInstance).pid;
    final tasks = d.session.launch(.tasks, page: 'performance');
    await d.settle();
    await d.click(d.key('tasks-resource-monitor'));
    expect(d.window.child, isA<ResourcesApp>());
    await d.click(d.key('res-tab-cpu'));
    await d.click(d.key('res-search'));
    await d.type('记事本');
    final found = d.key('res-row-handles-($pid, Window)');
    expect(found, findsOne);
    await d.save('resources-handles');
    await d.click(found, twice: true);
    expect(d.window, same(tasks));
    final table = find.descendant(of: find.byType(TasksApp), matching: find.byType(WinDetailsView));
    expect(t.widget<WinDetailsView>(table).controller.currentRowKey, pid);
    expect(d.key('task-row-$pid').hitTestable(), findsOne);
  });
}
