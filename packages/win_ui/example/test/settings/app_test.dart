import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_ui/win_ui.dart';

import '../support/evidence.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  testWidgets('设置主页的标题与五列布局，点击进入屏幕、后退、前进、侧栏返回主页', (t) async {
    final d = SettingsDesk(t);
    await d.setup(size: const Size(1463, 914), maximized: true);
    expect(t.getRect(d.field), const Rect.fromLTWH(563.5, 121, 336, 32));
    expect(find.byType(WinNavigationTile), findsNWidgets(13));
    expect(t.getTopLeft(d.group(.system)), const Offset(56.5, 198));
    expect(t.getTopLeft(d.group(.software)), const Offset(56.5, 302));
    expect(d.key('settings-back'), findsNothing);
    expect(t.testTextInput.hasAnyClients, isTrue);
    await d.save('settings-home');
    await d.click(d.group(.system));
    expect(d.model.page, SettingPage.display);
    expect(t.getRect(d.key('settings-back')), const Rect.fromLTWH(0, 0, 40, 32));
    expect(t.getRect(d.field), const Rect.fromLTWH(16, 103, 288, 32));
    expect(t.getTopLeft(d.header).dx, 344);
    expect(t.getTopLeft(d.navItem(.display)).dx, 48);
    expect(t.getSize(d.key('display-scale')), const Size(280, 32));
    await d.save('settings-display');
    await d.click(d.navItem(.power));
    expect(d.model.page, SettingPage.power);
    await d.save('settings-power');
    await d.click(d.key('screen-timeout'));
    await d.save('settings-power-open');
    await d.click(d.choice(20).hitTestable());
    expect(d.session.prefs.screenMinutes, 20);
    await d.click(d.key('settings-back'));
    expect(d.model.page, SettingPage.display);
    await d.press(.arrowRight, alt: true);
    expect(d.model.page, SettingPage.power);
    await d.press(.arrowLeft, alt: true);
    expect(d.model.page, SettingPage.display);
    await d.click(d.key('settings-home-link'));
    expect(d.group(.system), findsOne);
    expect(t.testTextInput.hasAnyClients, isTrue);
  });

  testWidgets('窗口内搜索建议、完整结果、无结果、返回以及建议直达', (t) async {
    final d = SettingsDesk(t);
    await d.setup();
    await d.save('settings-window');
    await d.type('音量');
    await d.save('settings-suggestions');
    expect(d.item(.sound), findsOne);
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(d.model.page, SettingPage.sound);
    await d.press(.keyF, ctrl: true);
    await d.type('时间', enter: true);
    expect(d.model.location, (page: null, query: '时间'));
    expect(d.item(.date), findsOne);
    await d.save('settings-search');
    await d.click(d.item(.date));
    expect(d.model.page, SettingPage.date);
    await d.click(d.key('settings-back'));
    expect(d.model.location.query, '时间');
    await d.type('找不到的选项', enter: true);
    await d.click(d.link('返回设置主页'));
    await d.type('分辨率');
    await d.click(d.item(.display));
    expect(d.model.page, SettingPage.display);
  });

  testWidgets('窄窗深色导航可收合、Ctrl+F 打开并定位搜索，窄窗键盘确认关闭侧栏', (t) async {
    final d = SettingsDesk(t, dark: true);
    await d.setup(size: const Size(518, 723), page: .power);
    expect(d.field, findsNothing);
    await d.click(d.button('打开导航'));
    expect(d.field, findsOne);
    await d.save('settings-compact-nav');
    await d.click(d.navItem(.sound));
    expect(d.field, findsNothing);
    expect(d.model.page, SettingPage.sound);
    await d.save('settings-compact-dark');
    await d.press(.keyF, ctrl: true);
    await d.type('亮度');
    await d.press(.arrowDown);
    await d.press(.enter);
    expect(d.model.page, SettingPage.display);
    expect(d.field, findsNothing);
    await d.press(.arrowLeft, alt: true);
    expect(d.model.page, SettingPage.sound);
  });
}
