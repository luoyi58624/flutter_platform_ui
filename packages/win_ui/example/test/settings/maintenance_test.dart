import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/device.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  DesktopSession fresh({DateTime Function()? clock}) {
    final session = DesktopSession(
      buildContent: (_, _) => const WindowContent(child: SizedBox()),
      clock: clock,
    );
    addTearDown(session.dispose);
    return session;
  }

  test('文档快照是单个撤销单元，不会出现空备份、循环复制或覆盖原件', () {
    final s = fresh();
    final f = s.files, device = s.device;
    final original = f.resolve(r'文档\待办事项.txt')!;
    final target = device.backupLocation(f);
    final before = target.children.length;
    final snap = device.backup(f);
    final copy = f.resolve('待办事项.txt', from: snap)!;
    expect(copy, isNot(same(original)));
    expect(copy.text, original.text);
    expect(target.children.length, before + 1);
    f.undo();
    expect(target.children.length, before);
    expect(f.available(snap), isFalse);
    expect(() => device.restore(f), throwsA(isA<FileProblem>()));
    f.redo();
    expect(f.available(copy), true);
    f.save(original, '新的计划');
    final restored = device.restore(f);
    expect(f.resolve('待办事项.txt', from: restored)!.text, copy.text);
    expect(original.text, '新的计划');
    expect(restored, isNot(same(snap)));
    device.backupDestination = f.resolve(r'文档\会议纪要');
    final length = device.backupDestination!.children.length;
    expect(() => device.backup(f), throwsA(isA<FileProblem>()));
    expect(device.backupDestination!.children.length, length);
    device.backupDestination = target;
    f.transfer([snap], f.documents, move: true);
    expect(() => device.backup(f), throwsA(isA<FileProblem>()));
    expect(target.children.length, before);
  });

  test('暂停期跨七天自动失效，重复点击检查不会重置正在进行的更新', () {
    var now = DateTime(2026, 9, 1);
    final device = fresh(clock: () => now).device;
    device.pauseUpdates(true);
    device.checkUpdates();
    expect(device.phase, UpdatePhase.paused);
    now = now.add(const Duration(days: 7));
    expect(device.phase, UpdatePhase.idle);
    device.checkUpdates();
    device.checkUpdates();
    device.pauseUpdates(true);
    expect(device.phase, UpdatePhase.checking);
    device.applyRestart();
    expect(device.phase, UpdatePhase.idle);
    expect(device.pausedUntil, isNull);
  });

  testWidgets('检查、断网重试、安装、取消重启、重启生效与卸载组成完整闭环', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .update);
    final s = d.session, device = s.device;
    final before = device.revision;
    await d.save('settings-update');
    await d.hit(d.key('pause-updates'));
    expect(device.phase, UpdatePhase.paused);
    device.wlan.connect(null);
    await d.hit(d.key('resume-update'));
    expect(device.phase, UpdatePhase.offline);
    await d.save('settings-update-offline');
    device.wlan.connect('家庭网络');
    await d.hit(d.key('check-updates'));
    expect(device.phase, UpdatePhase.available);
    final bytes = device.wlan.total;
    await d.hit(d.key('install-update'));
    expect(device.phase, UpdatePhase.ready);
    expect(device.wlan.total - bytes, 62 * 1024 * 1024);
    expect(s.alerts.value.first.title, '需要重启');
    expect(device.revision, before);
    await d.save('settings-update-ready');
    await d.hit(d.key('restart-update'));
    await d.press(.escape);
    expect(device.phase, UpdatePhase.ready);
    await d.click(d.key('restart-update'));
    await d.hit(d.command('重启'));
    expect(device.phase, UpdatePhase.current);
    expect(device.revision, before + 1);
    expect(s.screen.value, SessionScreen.locked);
    await d.press(.enter);
    await d.go(.recovery);
    await d.hit(d.key('remove-update'));
    await d.click(d.command('卸载'));
    expect(device.revision, before);
    expect(device.installed, isNull);
    expect(device.phase, UpdatePhase.idle);
  });

  testWidgets('扫描可取消且只识别虚拟快捷方式，问题行可在资源管理器中定位', (t) async {
    final d = SettingsDesk(t, dark: true);
    await d.setup(page: .security);
    final s = d.session, device = s.device;
    final broken = s.files.create(s.files.desktop, kind: .shortcut, name: '旧版.lnk', target: r'Z:\已删除.txt');
    await d.settle();
    device.scan(s.files);
    await t.pump();
    expect(d.key('stop-scan'), findsOne);
    await d.click(d.key('stop-scan'));
    await t.pump(const Duration(seconds: 1));
    expect(device.scanned, isNull);
    await d.hit(d.key('quick-scan'));
    expect(device.scannedCount, greaterThan(5));
    expect(device.findings, [broken]);
    await d.save('settings-security');
    await d.hit(d.key('finding-${broken.id}'));
    expect(s.running(.explorer).single.file, broken);
    s.files.recycleItems([broken]);
    await d.go(.security);
    await d.hit(d.key('quick-scan'));
    expect(device.findings, isEmpty);
    expect(t.widget<WinInfoBar>(find.byType(WinInfoBar)).severity, WinSeverity.success);
  });

  testWidgets('选择备份位置、连续两份文档快照和还原指定旧版本都不覆盖现有数据', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .backup);
    final s = d.session, f = s.files;
    final original = f.resolve(r'文档\待办事项.txt')!;
    final text = original.text;
    await d.hit(d.link('更改备份位置'));
    await d.press(.keyL, ctrl: true);
    await d.type('下载', enter: true);
    await d.click(d.key('picker-submit'));
    expect(s.device.backupDestination, f.downloads);
    await d.click(d.key('backup-now'));
    final first = s.device.backupFolder!;
    expect(first.parent, f.downloads);
    f.save(original, '新清单');
    await d.settle();
    await d.hit(d.key('backup-now'));
    expect(s.device.snapshots, hasLength(2));
    expect(first.name, isNot(s.device.backupFolder!.name));
    await d.hit(d.key('snapshot-${first.id}'));
    await d.reveal(d.command('还原文件'));
    await d.save('settings-backup');
    await d.click(d.command('还原文件'));
    await d.press(.escape);
    expect(s.running(.explorer), isEmpty);
    await d.hit(d.command('还原文件'));
    await d.click(d.command('还原'));
    final restored = s.running(.explorer).single.file!;
    expect(f.resolve('待办事项.txt', from: restored)!.text, text);
    expect(original.text, '新清单');
  });

  testWidgets('显示重置不动个人文件，关闭桌面前任一窗口拒绝，都不能提前关闭其他程序', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .recovery);
    final s = d.session;
    s.prefs.update((p) => p.brightness = 55);
    final original = s.files.documents.children.length;
    await d.settle();
    await d.hit(d.key('reset-display'));
    await d.press(.escape);
    expect(s.prefs.brightness, 55);
    await d.click(d.key('reset-display'));
    await d.click(d.command('重置'));
    expect(s.prefs.brightness, 100);
    expect(s.files.documents.children.length, original);
    s.launch(.notepad);
    final task = s.running(.notepad).first;
    task.preparePower = () async => false;
    await d.go(.recovery);
    await d.hit(d.key('restart'));
    await d.hit(d.command('重启'));
    expect(s.instances, hasLength(2));
    expect(s.screen.value, SessionScreen.desktop);
    task.preparePower = () async => true;
    s.prefs.startup.add(.calculator);
    final result = s.requestPower(t.element(d.header), shutdown: true);
    await d.settle();
    await d.click(d.command('关机'));
    expect(await result, true);
    expect(s.screen.value, SessionScreen.off);
    expect(s.instances, isEmpty);
    await d.press(.enter);
    expect(s.screen.value, SessionScreen.locked);
    expect(s.running(.calculator), hasLength(1));
    await d.press(.enter);
    expect(s.screen.value, SessionScreen.desktop);
  });

  testWidgets('更新、安全、备份、恢复在窄屏大字下仍能操作到最后一项', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .update, size: const Size(320, 350), scale: 2);
    d.session.device.backup(d.session.files);
    for (final page in SettingPage.values.where((p) => p.group == .maintenance)) {
      await d.go(page);
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
