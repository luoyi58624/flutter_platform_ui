import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_ui/win_ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  WindowContent create(DesktopSession s, AppInstance a) => WindowContent(
    child: Center(
      child: a.app == .notepad ? const SizedBox(width: 200, child: WinInput(autofocus: true)) : Text(a.app.title),
    ),
  );
  DesktopSession fresh() => DesktopSession(buildContent: create);
  test('文件剪贴板历史只记录复制，保留改名、去重、过滤已删除的项目，不与系统共享', () {
    final s = fresh();
    addTearDown(s.dispose);
    final f = s.files;
    final a = f.create(f.documents, name: 'A.txt', kind: .text);
    final b = f.create(f.documents, name: 'B.txt', kind: .text);
    f.copy([a]);
    expect(f.clipboardHistory, isEmpty);
    f.historyEnabled = true;
    f.copy([a, b]);
    f.copy([b]);
    f.copy([b, a]);
    expect(f.clipboardHistory.length, 2);
    f.copy([a], cut: true);
    f.rename(b, 'b2.txt');
    expect(f.clipboardHistory.first.first.name, 'b2.txt');
    f.recycleItems([b]);
    expect(f.clipboardHistory.single, [a]);
    f.historyEnabled = false;
    expect(f.clipboardHistory, isEmpty);
    expect(f.clipboard, [a]);
    f.clearClipboard(includeHistory: true);
    expect(f.clipboard, isEmpty);
  });
  test('删除可选应用后固定项和启动项同步移除，系统应用不允许误删，照片回退到浏览器', () {
    final s = fresh();
    addTearDown(s.dispose);
    final p = s.prefs;
    p.pinTask(.photos, true);
    p.startup.addAll([.photos, .notepad]);
    p.install(.photos, false);
    expect(p.pinnedStart, isNot(contains(DeskApp.photos)));
    expect(p.pinnedTasks, isNot(contains(DeskApp.photos)));
    expect(p.startup, {DeskApp.notepad});
    p.install(.settings, false);
    expect(p.installed(.settings), isTrue);
    final photo = s.files.pictures.descendants.firstWhere((e) => e.kind == .image);
    s.openEntry(photo);
    expect(s.running(.edge).single.route.value, 'file:${photo.id}');
    p.install(.photos, true);
    s.openEntry(photo);
    expect(s.running(.photos).single.file, same(photo));
    s.restart();
    expect(s.instances.single.app, DeskApp.notepad);
    expect(s.screen.value, SessionScreen.locked);
    expect(s.files.available(photo), isTrue);
  });
  test('使用记录、通知、飞行模式、蓝牙和时区并非只在设置窗中更新', () {
    final s = fresh();
    addTearDown(s.dispose);
    final p = s.prefs;
    p.keepSearchHistory = false;
    p.trackUsage = false;
    expect(s.execute('ms-settings:network-wifi'), isTrue);
    expect(s.instances.single.route.value, 'wifi');
    expect(s.execute('ms-settings:unknown'), isFalse);
    expect(s.runHistory, isEmpty);
    expect(s.recentApps, isEmpty);
    expect(s.launches, isEmpty);
    p.focusPolicy = .priority;
    s.notice('工作', '开始', source: .notepad);
    expect(s.toast.value, isNull);
    s.notice('提醒', '会议', source: .calendar);
    expect(s.toast.value!.title, '提醒');
    p.disabledNotifications.add(.calendar);
    s.notice('提醒', '午餐', source: .calendar);
    expect(s.alerts.value.length, 2);
    p.setAirplane(true);
    expect(p.network, isNull);
    expect(p.wifi, isFalse);
    p.setBluetooth(true);
    expect(p.airplane, isFalse);
    p.utcOffset = 330;
    expect(p.localTime(DateTime.utc(2026, 5, 7, 22, 45)), DateTime(2026, 5, 8, 4, 15));
  });

  testWidgets('调整模拟分辨率、缩放、方向不重建输入框，任务栏命中与逻辑屏幕同步', (t) async {
    final d = DeskHarness(t, create);
    await d.mount();
    final w = d.session.launch(.notepad);
    await d.settle();
    await d.type('保持草稿');
    final field = find.byType(WinInput);
    final original = t.state<InputState>(field);
    final p = d.session.prefs;
    p.update((p) => p.display = (resolution: const Size(1440, 900), portrait: false, scale: 1.5));
    await d.settle();
    expect(d.session.workArea, const Size(960, 560));
    expect(d.session.nativeSize, const Size(1280, 768));
    await d.click(d.key('start'));
    expect(d.session.panel.value, ShellPanel.start);
    p.update((p) => p.display = (resolution: const Size(1280, 720), portrait: true, scale: 1.0));
    await d.settle();
    expect(d.session.workArea, const Size(720, 1240));
    expect(t.state<InputState>(field), same(original));
    expect(original.text, '保持草稿');
    p.restoreDisplay();
    await d.settle();
    expect(d.session.workArea, const Size(1280, 728));
    expect(w.closed, isFalse);
  });

  testWidgets('熄屏后按原时限睡眠；唤醒可以要求先回到锁屏，关闭计时后不再自动睡眠', (t) async {
    final d = DeskHarness(t, create);
    final s = d.session;
    s.prefs.screenMinutes = 1;
    s.prefs.sleepMinutes = 3;
    await d.mount(size: const Size(520, 384));
    await t.pump(const Duration(minutes: 1));
    expect(s.screen.value, SessionScreen.blank);
    await t.pump(const Duration(minutes: 2));
    expect(s.screen.value, SessionScreen.asleep);
    await d.press(.enter);
    expect(s.screen.value, SessionScreen.locked);
    await d.press(.space);
    expect(s.screen.value, SessionScreen.desktop);
    s.prefs.update((p) {
      p.screenMinutes = 0;
      p.sleepMinutes = 0;
      p.lockAfterSleep = false;
    });
    await d.settle();
    await t.pump(const Duration(minutes: 4));
    expect(s.screen.value, SessionScreen.desktop);
    s.screen.value = .asleep;
    await d.settle();
    await d.press(.enter);
    expect(s.screen.value, SessionScreen.desktop);
  });
}
