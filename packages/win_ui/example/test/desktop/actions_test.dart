import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/registry.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_ui/win_ui.dart';

import '../settings/fixture.dart';
import '../support/desktop.dart';
import '../support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('编辑快速操作从设置直达，拖放不误触开关，键盘调整与完成、取消、重置', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .notifications);
    final s = d.session;
    final p = s.prefs;
    await d.click(d.link('编辑快速操作'));
    expect(d.key('actions-add'), findsOne);
    expect(s.panel.value, ShellPanel.notifications);
    await d.save('actions-edit');
    final from = t.getCenter(d.key('quick-night'));
    final to = t.getCenter(d.key('quick-tablet'));
    final mouse = await t.startGesture(from, kind: PointerDeviceKind.mouse);
    await mouse.moveBy(const Offset(8, 3));
    await t.pump();
    await mouse.moveTo(to);
    await t.pump();
    await mouse.up();
    await d.settle();
    expect(t.getCenter(d.key('quick-night')), to);
    expect(p.nightLight, isFalse);
    expect(p.quickActions, QuickAction.defaults);
    await d.press(.arrowRight, ctrl: true);
    expect(t.getCenter(d.key('quick-tablet')), to);
    await d.click(d.key('unpin-lock'));
    await d.click(d.key('actions-add'));
    await d.save('actions-add');
    // 已移除的“锁定”排第一，首个新增选项为节电模式。
    await d.press(.home);
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(d.key('quick-battery'), findsOne);
    expect(p.saver, isFalse);
    await d.click(d.key('actions-done'));
    expect(p.quickActions.last, QuickAction.battery);
    expect(p.quickActions[1], QuickAction.night);
    expect(p.quickActions, isNot(contains(QuickAction.lock)));
    await d.click(d.key('quick-battery'));
    expect(p.saver, isTrue);
    await d.click(d.key('quick-battery'));
    await d.click(d.key('actions-edit'));
    await d.click(d.key('actions-reset'));
    await d.press(.escape);
    expect(s.panel.value, ShellPanel.notifications);
    expect(d.key('actions-add'), findsNothing);
    expect(p.quickActions.last, QuickAction.battery);
    await d.click(d.key('actions-expand'));
    expect(find.byType(WinQuickAction), findsNWidgets(4));
    await d.press(.escape);
    expect(s.panel.value, ShellPanel.none);
    await d.click(d.key('tray-notifications'));
    expect(find.byType(WinQuickAction), findsNWidgets(4));
    await d.click(d.key('quick-night'));
    expect(p.nightLight, isTrue);
    await d.click(d.key('actions-edit'));
    await d.click(d.key('actions-reset'));
    await d.click(d.key('actions-done'));
    expect(p.quickActions, QuickAction.defaults);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('三态专注助手、飞行模式与网络面板共用开关，快捷入口不依赖设置窗口', (t) async {
    final d = DeskHarness(t, Applications.build);
    await d.mount(size: const Size(880, 618));
    final s = d.session;
    final p = s.prefs;
    await t.sendKeyDownEvent(.metaLeft);
    await t.sendKeyEvent(.keyA);
    await t.sendKeyUpEvent(.metaLeft);
    await d.settle();
    for (final policy in [FocusPolicy.priority, FocusPolicy.alarms, FocusPolicy.off]) {
      await d.click(d.key('quick-focus'));
      expect(p.focusPolicy, policy);
    }
    await d.click(d.key('quick-bluetooth'));
    expect(p.bluetooth, isTrue);
    await d.click(d.key('quick-flight'));
    expect(p.airplane, isTrue);
    expect(p.bluetooth, isFalse);
    expect(p.network, isNull);
    await d.click(d.key('quick-network'));
    expect(s.panel.value, ShellPanel.network);
    await d.click(d.key('quick-wifi'));
    expect(p.airplane, isFalse);
    expect(p.wifi, isTrue);
    await d.click(d.key('quick-bluetooth'));
    s.show(.notifications);
    await d.settle();
    expect(t.widget<WinQuickAction>(d.key('quick-bluetooth')).value, isTrue);
    await d.save('actions-default');
    await d.click(d.key('quick-tasks'));
    expect(s.panel.value, ShellPanel.none);
    expect(s.running(.tasks).length, 1);
  });

  testWidgets('自定义布局在模拟重启后保留；附近共享、位置和剪贴板跳转', (t) async {
    final d = DeskHarness(t, Applications.build);
    final s = d.session;
    final p = s.prefs;
    p.shellDark = false;
    p.setQuickActions([.nearby, .location, .clipboard, .wifi, .nearby]);
    await d.mount(size: const Size(800, 531));
    s.show(.notifications);
    await d.settle();
    expect(p.quickActions.length, 4);
    expect(d.key('actions-expand'), findsNothing);
    await d.click(d.key('quick-nearby'));
    await d.click(d.key('quick-location'));
    expect(s.device.nearbySharing, isTrue);
    expect(s.device.locationServices, isTrue);
    expect(t.widget<WinQuickAction>(d.key('quick-nearby')).value, isTrue);
    await d.click(d.key('quick-clipboard'));
    expect(d.key('enable-clips'), findsOne);
    s.restart();
    await d.settle();
    expect(p.quickActions, [QuickAction.nearby, QuickAction.location, QuickAction.clipboard, QuickAction.wifi]);
  });

  testWidgets('最小竖任务栏下编辑大字网格，滚动到底删除；外部点击不保存草稿', (t) async {
    final d = DeskHarness(t, Applications.build);
    final s = d.session;
    final p = s.prefs;
    p.shellDark = false;
    p.taskbarEdge = .right;
    p.setQuickActions(QuickAction.values);
    await d.mount(size: const Size(320, 275), scale: 1.6);
    s.show(.notifications, editActions: true);
    await d.settle();
    await d.press(.end);
    await d.save('actions-narrow');
    expect(d.key('quick-magnifier').hitTestable(), findsOne);
    await d.press(.delete);
    expect(d.key('quick-magnifier'), findsNothing);
    expect(p.quickActions, QuickAction.values);
    await d.click(d.key('actions-cancel'));
    await d.click(d.key('actions-edit'));
    await d.press(.delete);
    s.dismiss();
    await d.settle();
    expect(p.quickActions, QuickAction.values);
  });
}
