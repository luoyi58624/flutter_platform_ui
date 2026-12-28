import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/pins.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  test('固定项在 700 次跨组移动、增删、重排后没有重复、空组和失效尺寸', () {
    final pins = StartPins();
    final random = Random(1037);
    final apps = DeskApp.values.where((a) => a.shownInStart).toList();
    final present = pins.apps.toSet();
    for (var i = 0; i < 700; i++) {
      final app = apps[random.nextInt(apps.length)];
      final group = pins.groups.isEmpty ? null : pins.groups[random.nextInt(pins.groups.length)];
      switch (random.nextInt(7)) {
        case 0:
          pins.pin(app, true);
          present.add(app);
        case 1:
          pins.pin(app, false);
          present.remove(app);
        case 2:
          pins.move(app);
          present.add(app);
        case 3:
          if (group != null) {
            pins.move(app, to: group, target: group.items[random.nextInt(group.items.length)]);
            present.add(app);
          }
        case 4:
          if (group != null) pins.reorder(group, random.nextInt(pins.groups.length));
        case 5:
          if (group != null) {
            present.removeAll(group.items);
            pins.unpinGroup(group);
            pins.move(app, to: group);
          }
        case 6:
          pins.toggleLive(app);
          pins.resize(app, .large);
      }
      expect(pins.groups.every((g) => g.items.isNotEmpty), true);
      expect(pins.apps, unorderedEquals(present));
      for (final a in apps.where((a) => !present.contains(a))) {
        expect(pins.live(a), true);
        expect(pins.sizeOf(a), WinTileSize.medium);
      }
    }
  });

  late DeskHarness d;
  late DesktopSession s;
  late StartPins pins;
  Future<void> setup(WidgetTester t, {bool start = true}) async {
    d = DeskHarness(t, Applications.build);
    s = d.session;
    pins = s.prefs.start;
    await d.mount();
    if (start) await d.click(d.key('start'));
  }

  Future<void> drag(String source, String target) async {
    final from = d.t.getCenter(d.key(source));
    final to = d.t.getCenter(d.key(target));
    final mouse = await d.t.startGesture(from, kind: PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(10, 3));
    await d.t.pump();
    await mouse.moveTo(to);
    await d.t.pump();
    await mouse.up();
    await d.settle();
    expect(s.draggingApp.value, isNull);
  }

  Future<void> command(String key, String name, [String? child]) async {
    final menu = d.t.widget<WinContextMenu>(find.ancestor(of: d.key(key), matching: find.byType(WinContextMenu)).first);
    final item = menu.getItems!().firstWhere((m) => m.title == name);
    final entry = child == null ? item : item.children.firstWhere((m) => m.title == child);
    entry.onPressed!();
    await d.settle();
  }

  testWidgets('开始边框按组增减宽度、记住高度，Esc 只取消本次拖动', (t) async {
    await setup(t);
    final p = s.prefs;
    final panel = d.key('start-panel');
    Future<void> resize(String key, Offset delta, {bool cancel = false}) async {
      final mouse = await t.startGesture(t.getCenter(d.key(key)), kind: PointerDeviceKind.mouse);
      await mouse.moveBy(delta * .4);
      await t.pump();
      await mouse.moveBy(delta * .6);
      await t.pump();
      if (cancel) {
        expect(t.getSize(panel).height, 288);
        expect(p.startHeight, 624);
        await d.press(.escape);
      }
      await mouse.up();
      await d.settle();
    }

    await resize('start-height', const Offset(0, 350), cancel: true);
    expect(s.panel.value, ShellPanel.start);
    expect(t.getSize(panel), const Size(648, 624));
    await resize('start-height', const Offset(0, 91));
    await resize('start-width', const Offset(250, 0));
    expect(t.getSize(panel), const Size(996, 533));
    expect(t.getTopLeft(d.key('tile-group-1')).dy, t.getTopLeft(d.key('tile-group-0')).dy);
    expect(p.startColumns, 2);
    expect(p.startHeight, 533);
    await d.press(.escape);
    await d.click(d.key('start'));
    expect(t.getSize(panel), const Size(996, 533));
    p.update((p) => p.moreStartTiles = true);
    await d.settle();
    expect(t.getSize(d.key('tile-calendar')), const Size.square(78.5));
    await d.save('start-wide');
    p.update((p) => p.taskbarEdge = .right);
    await d.settle();
    expect(t.getTopRight(panel), const Offset(1218, 0));
    await resize('start-width', const Offset(253, 0));
    await resize('start-height', const Offset(0, 65));
    expect(t.getSize(panel), const Size(648, 598));
    expect(s.instances, isEmpty);
  });

  testWidgets('全屏开始在磁贴和字母列表之间切换，键盘选中及启动应用，退出后保留窗口模式尺寸', (t) async {
    await setup(t, start: false);
    s.prefs.update((p) => p.startFullScreen = true);
    await d.click(d.key('start'));
    expect(t.getSize(d.key('start-panel')), const Size(1280, 728));
    expect(d.key('start-height'), findsNothing);
    expect(d.key('tile-calendar').hitTestable(), findsOne);
    expect(d.key('app-calculator'), findsNothing);
    await d.save('start-fullscreen');
    await d.click(d.key('start-switch'));
    expect(d.key('app-calculator').hitTestable(), findsOne);
    await d.save('start-full-list');
    await d.click(DeskLabels.text(DeskApp.calculator.group));
    await d.click(DeskLabels.text(DeskApp.calculator.group));
    await d.click(d.key('start-switch'));
    await d.press(.arrowDown);
    expect(d.key('app-calculator'), findsOne);
    await d.press(.enter);
    expect(s.instances, hasLength(1));
    s.prefs.update((p) => p.startFullScreen = false);
    await d.click(d.key('start'));
    expect(t.getSize(d.key('start-panel')), const Size(648, 624));
  });

  testWidgets('磁贴拖到任务栏后按 Escape 保留原顺序；松开鼠标不再提交时间过期的落点', (t) async {
    await setup(t);
    final initial = s.taskbarApps;
    final mouse = await t.startGesture(t.getCenter(d.key('tile-notepad')), kind: PointerDeviceKind.mouse);
    await mouse.moveTo(t.getCenter(d.key('task-explorer')));
    await d.settle();
    expect(s.draggingApp.value, DeskApp.notepad);
    await d.press(.escape);
    expect(s.panel.value, ShellPanel.start);
    await mouse.up();
    await d.settle();
    expect(s.taskbarApps, initial);
    expect(s.instances, isEmpty);
  });

  testWidgets('最小桌面隐藏应用列表、双倍字号及长日程：动态内容不溢出，开关能回到全部应用', (t) async {
    d = DeskHarness(t, Applications.build);
    s = d.session;
    s.prefs.update((p) {
      p.showAppList = false;
      p.start.resize(.calendar, .wide);
      p.start.resize(.photos, .large);
    });
    s.calendar.save(date: s.now(), title: '项目演示和年度总结讨论会议 · 需要带上最近的测试数据', time: const Duration(hours: 17));
    await d.mount(size: const Size(320, 275), scale: 2);
    await d.click(d.key('start'));
    expect(d.key('tile-calendar').hitTestable(), findsOne);
    await d.save('start-small-live');
    await d.click(d.key('start-switch'));
    expect(d.key('app-calculator').hitTestable(), findsOne);
    await d.click(d.key('start-switch'));
    expect(d.key('tile-calendar').hitTestable(), findsOne);
  });

  testWidgets('组名原位全选和提交，Esc 仅取消编辑，右键重排与整组取消不会关闭应用', (t) async {
    await setup(t);
    final first = pins.groups.first;
    await d.click(d.key('tile-group-0'));
    expect(t.state<InputState>(find.byType(WinInput)).selection.textInside(first.name), '高效工作');
    await d.type('  日常工具  ', enter: true);
    expect(first.name, '日常工具');
    expect(s.panel.value, ShellPanel.start);
    await d.click(d.key('tile-group-0'));
    await d.type('不保存');
    await d.press(.escape);
    expect(first.name, '日常工具');
    expect(s.panel.value, ShellPanel.start);
    await command('tile-group-0', '下移');
    expect(pins.groups.last, first);
    await command('tile-group-0', '从“开始”屏幕取消固定组');
    expect(pins.groups.single, first);
    expect(s.prefs.pinnedTasks, contains(DeskApp.explorer));
    expect(d.key('tile-explorer'), findsNothing);
    await d.click(d.key('app-explorer'));
    expect(s.running(.explorer), hasLength(1));
  });

  testWidgets('应用列表拖进磁贴区、跨组移动再建组，不误启动或改变未参与分组的应用', (t) async {
    await setup(t);
    final work = pins.groups.first, more = pins.groups.last;
    await drag('tile-calendar', 'tile-explorer');
    expect(more.items.first, DeskApp.calendar);
    expect(work.items, hasLength(5));
    await drag('app-projects', 'tile-notepad');
    expect(work.items, contains(DeskApp.projects));
    expect(s.prefs.pinnedStart.toSet(), hasLength(10));
    await drag('tile-calendar', 'new-tile-group');
    expect(pins.groups, hasLength(3));
    expect(pins.groups.last.items, [DeskApp.calendar]);
    expect(more.items, [DeskApp.explorer, DeskApp.tasks, DeskApp.terminal]);
    expect(s.instances, isEmpty);
    await d.click(d.key('tile-group-2'));
    await d.type('我的日程', enter: true);
    await d.save('start-groups');
    await d.click(d.key('tile-calendar'));
    expect(s.running(.calendar), hasLength(1));
  });

  testWidgets('大小菜单与动态磁贴：宽日历显示实际安排；关闭、移组、取消固定后正确恢复默认', (t) async {
    await setup(t);
    s.calendar.save(date: s.now(), title: '确认设计', time: const Duration(hours: 17, minutes: 30));
    await command('tile-calendar', '调整大小', '宽');
    expect(t.getSize(d.key('tile-calendar')), const Size(216, 106));
    expect(DeskLabels.text('确认设计'), findsOne);
    await command('tile-photos', '调整大小', '大');
    expect(t.getSize(d.key('tile-photos')), const Size(216, 216));
    await command('tile-calculator', '调整大小', '小');
    expect(t.getSize(d.key('tile-calculator')), const Size(51, 51));
    await d.save('start-live');
    await command('tile-calendar', '更多', '关闭动态磁贴');
    expect(DeskLabels.text('确认设计'), findsNothing);
    await command('tile-calendar', '移动到', '探索');
    expect(pins.groups.last.items.last, DeskApp.calendar);
    expect(pins.sizeOf(.calendar), WinTileSize.wide);
    expect(pins.live(.calendar), false);
    await command('tile-calendar', '从“开始”屏幕取消固定');
    expect(pins.sizeOf(.calendar), WinTileSize.medium);
    expect(pins.live(.calendar), true);
  });

  testWidgets('拖出磁贴固定到任务栏，任务栏重排不会新建实例，Ctrl 单击与 Win+数字在组内切换', (t) async {
    await setup(t);
    await drag('tile-notepad', 'task-explorer');
    expect(s.prefs.pinnedTasks[1], DeskApp.notepad);
    expect(s.panel.value, ShellPanel.start);
    expect(pins.apps, contains(DeskApp.notepad));
    await d.press(.escape);
    await drag('task-notepad', 'task-edge');
    expect(s.taskbarApps.first, DeskApp.notepad);
    expect(s.instances, isEmpty);
    Future<void> meta({bool shift = false}) async {
      await t.sendKeyDownEvent(.metaLeft);
      await d.press(.digit1, shift: shift);
      await t.sendKeyUpEvent(.metaLeft);
      await d.settle();
    }

    await meta();
    final one = d.window;
    expect(one, s.running(.notepad).single.window);
    await meta(shift: true);
    expect(s.running(.notepad), hasLength(2));
    final two = d.window;
    expect(two, isNot(same(one)));
    await t.sendKeyDownEvent(.controlLeft);
    await d.click(d.key('task-notepad'));
    await t.sendKeyUpEvent(.controlLeft);
    await d.settle();
    expect(d.window, one);
    await meta();
    expect(d.window, two);
    s.launch(.calculator);
    await d.settle();
    await drag('task-calculator', 'task-explorer');
    expect(s.prefs.pinnedTasks, isNot(contains(DeskApp.calculator)));
    expect(s.instances, hasLength(3));
  });
}
