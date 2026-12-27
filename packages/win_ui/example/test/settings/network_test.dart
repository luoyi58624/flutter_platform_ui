import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/device.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/tasks/model.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  test('流量按连接和计费切换点分段统计，断开期间不增长，清除历史不重计之前的数据', () {
    var now = DateTime(2026, 12, 12, 12);
    void advance() => now = now.add(const Duration(seconds: 10));
    final s = DesktopSession(
      clock: () => now,
      buildContent: (_, _) => const WindowContent(child: SizedBox.shrink()),
    );
    addTearDown(s.dispose);
    final wlan = s.device.wlan;
    final monitor = TaskMonitor(s);
    addTearDown(monitor.dispose);
    final browser = s.launch(.edge);
    final initial = wlan.total;
    expect(initial, greaterThan(0));
    advance();
    final increment = wlan.total - initial;
    expect(increment, greaterThan(0));
    wlan.configure(metered: true);
    expect(wlan.usage(.edge).metered, 0);
    advance();
    expect(wlan.usage(.edge).metered, increment);
    expect(wlan.total, initial + increment * 2);
    s.prefs.setAirplane(true);
    advance();
    expect(wlan.total, initial + increment * 2);
    expect(monitor.latest.received, 0);
    expect(wlan.connect(DesktopPreferences.networks.first), isFalse);
    s.prefs.setWifi(true);
    expect(wlan.connect('工作室'), isTrue);
    expect(wlan.profile!.metered, isFalse);
    expect(wlan.profile!.private, isFalse);
    advance();
    expect(wlan.total, initial + increment * 3);
    expect(wlan.usage(.edge).metered, increment);
    expect(wlan.connect('家庭网络'), isTrue);
    expect(wlan.profile!.metered, isTrue);
    expect(wlan.profile!.private, isTrue);
    s.clearUsage();
    expect(wlan.total, 0);
    expect(wlan.resetAt, now);
    advance();
    expect(wlan.usage(.edge), (bytes: increment, metered: increment));
    browser.close();
    advance();
    expect(wlan.total, increment);
    s.prefs.update((p) => p.trackUsage = false);
    s.launch(.edge);
    advance();
    expect(wlan.total, increment);
  });

  testWidgets('切换无线属性、托盘与飞行模式同步；WLAN 断开丢弃活动连接而不忘记配置', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .network, size: const Size(1463, 914), maximized: true);
    final wlan = d.session.device.wlan;
    await d.save('settings-network');
    await d.hit(d.command('属性'));
    expect(d.model.page, SettingPage.wifiDetails);
    await d.hit(d.key('公用'));
    await d.hit(d.key('metered'));
    expect(wlan.profile!.private, isFalse);
    expect(wlan.profile!.metered, isTrue);
    expect(DeskLabels.text(VirtualDevice.ip), findsOne);
    await d.save('settings-wifi-properties');
    await d.go(.flight);
    await d.hit(d.key('airplane'));
    expect(wlan.name, isNull);
    await d.go(.network);
    await d.save('settings-offline');
    await d.hit(d.command('打开 WLAN'));
    await d.hit(d.link('显示可用网络'));
    await d.click(DeskLabels.text('工作室'));
    await d.click(d.command('连接'));
    expect(wlan.name, '工作室');
    expect(d.session.prefs.airplane, isFalse);
    await d.press(.escape);
    await d.go(.wifi);
    await d.hit(d.key('ssid-家庭网络'));
    await d.save('settings-wifi');
    await d.hit(d.command('连接'));
    expect(wlan.profile!.metered, isTrue);
    expect(wlan.profile!.private, isFalse);
  });

  testWidgets('VPN 名称不区分大小写，删除确认可取消，断网不能手动连接', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .vpn);
    final wlan = d.session.device.wlan;
    await d.hit(d.key('add-vpn'));
    await d.type('Studio', enter: true);
    await d.hit(d.command('连接'));
    expect(wlan.tunnel, 'Studio');
    await d.hit(d.key('add-vpn'));
    await d.type('studio', enter: true);
    expect(DeskLabels.text('已存在同名连接。'), findsOne);
    await d.press(.escape);
    d.session.prefs.setAirplane(true);
    await d.settle();
    expect(wlan.tunnel, isNull);
    expect(wlan.switchTunnel('Studio'), isFalse);
    expect(t.widget<WinButton>(d.command('连接')).disabled, isTrue);
    await d.hit(d.command('删除'));
    await d.press(.escape);
    expect(wlan.connections, ['Studio']);
    await d.hit(d.command('删除'));
    await d.click(find.descendant(of: find.byType(WinDialog), matching: d.command('删除')));
    expect(wlan.connections, isEmpty);
  });

  testWidgets('设置展示并可重置流量，任务管理器入口使用同一网络资源标识', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .networkUsage);
    d.session.launch(.edge);
    d.settings.activate();
    await d.settle();
    expect(d.session.device.wlan.total, greaterThan(0));
    await d.save('settings-data');
    await d.hit(d.command('重置使用情况统计信息'));
    await d.click(d.command('重置'));
    expect(d.session.device.wlan.total, 0);
    await d.go(.network);
    await d.hit(d.link('查看网络性能'));
    expect(d.session.running(.tasks).single.route.value, 'network');
  });

  testWidgets('网络所有页面在窄窗口双倍字号可滚动，VPN 长配置可以展开', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .network, scale: 2, size: const Size(320, 350));
    final name = '1234567890' * 4;
    d.session.device.wlan.add(name);
    for (final page in SettingPage.values.where((p) => p.group == .internet)) {
      await d.go(page);
      if (page == .vpn) {
        await d.hit(DeskLabels.text(name));
        await d.reveal(d.command('删除'));
      }
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
