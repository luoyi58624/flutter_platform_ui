import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/game_bar.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/tasks/catalog.dart';
import 'package:win_example/src/tasks/model.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  (int, int) pngSize(Entry item) {
    final data = ByteData.sublistView(item.png!);
    expect(data.getUint32(0), 0x89504e47);
    expect(data.getUint32(4), 0x0d0a1a0a);
    return (data.getUint32(16), data.getUint32(20));
  }

  testWidgets('游戏栏快捷键、窗口身份、音频与性能组件的采样可独立开关', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .gamebar);
    final s = d.session;
    await d.click(d.key('game-bar'));
    await d.press(.keyG, ctrl: true, shift: true);
    expect(s.panel.value, ShellPanel.none);
    await d.click(d.key('game-bar'));
    await d.press(.keyG, ctrl: true, shift: true);
    expect(s.panel.value, ShellPanel.game);
    expect(s.windows.active, d.settings);
    await d.save('game-bar');
    final chart = find.byType(WinHistoryChart);
    expect(chart, findsOne);
    expect(t.getSize(chart).width, greaterThan(290));
    final tick = t.widget<WinHistoryChart>(chart).phase;
    await t.pump(const Duration(milliseconds: 1080));
    expect(t.widget<WinHistoryChart>(chart).phase, greaterThan(tick));
    await d.click(d.key('game-memory'));
    expect(t.widget<WinHistoryChart>(chart).maximum, TaskMonitor.usable);
    await d.click(d.key('bar-graph'));
    expect(chart, findsNothing);
    await d.click(d.key('game-mute'));
    expect(s.prefs.muted, true);
    await d.click(d.key('game-volume'));
    expect(s.prefs.muted, false);
    expect(s.prefs.volume, closeTo(50, 1));
    await d.press(.escape);
    expect(s.panel.value, ShellPanel.none);
    await d.click(d.key('open-game-bar'));
    expect(chart, findsOne);
    await t.tapAt(const Offset(660, 402));
    await d.settle();
    expect(s.panel.value, ShellPanel.none);
    expect(s.windows.active, d.settings);
  });

  testWidgets('捕获活动窗口、整个虚拟桌面，PNG 字节与撤销重做及文件复制一致', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .captures);
    final s = d.session;
    await d.hit(d.key('open-game-bar'));
    final cap = t.widget<GameBar>(find.byType(GameBar)).capture;
    cap.pointer = const Offset(700, 410);
    final active = await t.runAsync(() => cap.save(s));
    await d.settle();
    expect(active, isNotNull);
    final bounds = d.settings.boundsFor(s.workArea);
    expect(pngSize(active!), (bounds.width.toInt(), bounds.height.toInt()));
    expect(active.parent, s.files.captures);
    expect(active.type, 'PNG 文件');
    expect(active.bytes, active.png!.length);
    expect(() => active.png![0] = 5, throwsUnsupportedError);
    final clone = s.files.transfer([active], s.files.pictures, move: false).single;
    expect(clone.png, same(active.png));
    s.files.undo();
    expect(s.files.available(clone), false);
    s.files.redo();
    expect(s.files.available(clone), true);
    await d.click(d.key('capture-active'));
    expect(s.device.captureWindow, false);
    final desktop = await t.runAsync(() => cap.save(s));
    expect(pngSize(desktop!), (1280, 768));
    expect(desktop.name, isNot(active.name));
    expect(s.files.captures.children, hasLength(2));
    await d.settle();
    await d.save('game-captured');
    await d.click(d.key('capture-latest'));
    expect(s.running(.photos).single.file, desktop);
    expect(s.panel.value, ShellPanel.none);
    s.prefs.usePicture(clone);
    s.prefs.usePicture(desktop, locked: true);
    expect(s.prefs.wallpaper, Wallpaper.custom);
    expect(s.prefs.desktopPng, same(clone.png));
    s.files.recycleItems([clone]);
    expect(s.prefs.desktopPng, same(active.png));
    expect(s.prefs.lockPng, same(desktop.png));
    s.prefs.update((p) => p.wallpaper = Wallpaper.dusk);
    expect(s.prefs.desktopPng, isNull);
    expect(s.prefs.lockPng, same(desktop.png));
    await d.settle();
  });

  testWidgets('更换捕获路径，路径回收、没有活动窗口和锁屏都不会写错目录', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .captures);
    final s = d.session;
    final temp = s.files.create(s.files.desktop, name: '临时截图');
    await d.hit(d.link('更改捕获位置'));
    await d.type(temp.path, enter: true);
    expect(s.device.captureLocation(s.files), temp);
    await d.hit(d.key('capture-pointer'));
    expect(s.device.capturePointer, false);
    await d.hit(d.key('open-game-bar'));
    final cap = t.widget<GameBar>(find.byType(GameBar)).capture;
    s.files.recycleItems([temp]);
    await d.settle();
    expect(await cap.save(s), isNull);
    expect(temp.children, isEmpty);
    expect(s.files.captures.children, isEmpty);
    expect(cap.error, contains('捕获位置'));
    s.files.undo();
    d.settings.minimize();
    await d.settle();
    expect(() => cap.frame(s), throwsA(isA<FileProblem>()));
    s.device.captureWindow = false;
    s.screen.value = SessionScreen.locked;
    await d.settle();
    expect(() => cap.frame(s), throwsA(isA<FileProblem>()));
    expect(temp.children, isEmpty);
  });

  testWidgets('游戏模式压低虚拟后台负载、收起横幅但保留通知', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .game);
    final s = d.session;
    final monitor = TaskMonitor(s);
    addTearDown(monitor.dispose);
    double background() =>
        monitor.processes.where((p) => p.group == TaskGroup.background).fold(0.0, (n, p) => n + p.usage.cpu);
    final before = background();
    expect(before, greaterThan(0));
    await d.click(d.key('game-mode'));
    expect(background(), lessThan(before));
    s.notice('完成', '文件已保存');
    expect(s.alerts.value.first.title, '完成');
    expect(s.toast.value, isNull);
    await d.click(d.key('game-mode'));
    s.notice('恢复', '显示横幅');
    expect(s.toast.value?.title, '恢复');
    await d.settle();
  });

  testWidgets('游戏栏在 320 宽两倍文字下能滚到最后一个面板并关闭', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .gamebar, scale: 2, size: const Size(320, 350));
    await d.hit(d.key('open-game-bar'));
    await d.save('game-narrow');
    await d.hit(d.key('game-memory'));
    await d.reveal(d.link('打开任务管理器'));
    expect(d.link('打开任务管理器').hitTestable(), findsOne);
    await d.press(.escape);
    await d.go(.captures);
    await d.reveal(d.link('提供反馈'));
    await d.go(.game);
    await d.reveal(d.link('提供反馈'));
  });
}
