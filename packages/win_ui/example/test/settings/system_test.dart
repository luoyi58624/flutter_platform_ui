import 'package:core_widgets/cores.dart' show Popup;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  testWidgets('显示器亮度、夜间模式、详情页和有时限的分辨率还原共用桌面状态', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .display);
    final p = d.session.prefs;
    final rect = t.getRect(d.key('settings-brightness'));
    await t.tapAt(rect.center);
    await d.settle();
    expect(p.brightness, closeTo(60, 1));
    await d.click(d.key('settings-night'));
    expect(p.nightLight, isTrue);
    await d.click(d.link('夜间模式设置').first);
    expect(d.model.page, SettingPage.night);
    expect(t.widget<WinNavigationView<SettingPage>>(d.nav).value, SettingPage.display);
    await d.click(d.command('立即关闭'));
    expect(p.nightLight, isFalse);
    await d.click(d.key('settings-back'));
    // 当前分辨率是首项，触发框靠近任务栏。滚动候选而不是向上平移整张菜单。
    Future<void> chooseResolution(int index) async {
      final field = d.key('display-resolution');
      await d.hit(field);
      final selected = d.choice(0);
      final rect = t.getRect(field);
      expect(t.getRect(selected), rect);
      final popup = Popup.of(t.element(selected));
      final panel = popup.geometry!.panelRect;
      expect(panel.bottom, d.session.workArea.height);
      final option = d.choice(index).hitTestable();
      expect(option, findsNothing);
      await t.sendEventToBinding(PointerScrollEvent(position: rect.center, scrollDelta: .new(0, rect.height * index)));
      await d.settle();
      expect(popup.geometry!.panelRect, panel);
      expect(option, findsOne);
      await d.click(option);
    }

    await chooseResolution(5);
    expect(p.display.resolution, const Size(1366, 768));
    expect(d.key('display-keep'), findsOne);
    await d.save('settings-resolution');
    await t.pump(const Duration(seconds: 16));
    await d.settle();
    expect(p.display.resolution, isNull);
    expect(d.key('display-revert'), findsNothing);
    await chooseResolution(7);
    await d.click(d.key('display-keep'));
    expect(p.display.resolution, const Size(1024, 768));
    expect(d.session.workArea, const Size(1024, 728));
    await d.choose('display-scale', 1.25);
    expect(p.display.scale, 1.25);
    await d.hit(d.link('还原显示设置'));
    expect(p.brightness, 100);
    expect(p.display.resolution, isNull);
    expect(p.display.scale, 1);
  });

  testWidgets('设置与托盘的主音量双向同步，优先级列表只放行指定来源', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .sound);
    final s = d.session, p = s.prefs;
    await d.save('settings-sound');
    await d.click(d.key('master-mute'));
    expect(p.muted, isTrue);
    s.show(.volume);
    await d.settle();
    await t.tapAt(t.getCenter(d.key('volume')));
    await d.settle();
    expect(p.muted, isFalse);
    expect(p.volume, closeTo(50, 1));
    s.dismiss();
    await d.settle();
    expect(t.widget<WinSlider>(d.key('master-volume')).value, p.volume);
    await d.go(.focus);
    await d.click(d.key('仅优先通知'));
    expect(p.focusPolicy, FocusPolicy.priority);
    await d.click(d.link('自定义优先级列表'));
    await d.hit(d.key('设置'));
    expect(p.priorityApps, contains(DeskApp.settings));
    await d.go(.notifications);
    await d.save('settings-notifications');
    await d.hit(d.key('test-notification'));
    expect(s.toast.value?.source, DeskApp.settings);
    await d.hit(d.key('all-notifications'));
    expect(s.toast.value, isNull);
    final count = s.alerts.value.length;
    s.notice('不显示', '关闭了通知', source: .settings);
    expect(s.alerts.value.length, count);
  });

  testWidgets('虚拟设备重命名保留错误草稿，重开可读；设置入口重复使用窗口，更新标题栏', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .about);
    final s = d.session;
    await d.save('settings-about');
    await d.click(d.key('rename-device'));
    await d.type('1-2-3', enter: true);
    expect(DeskLabels.text('请输入有效的电脑名称。'), findsOne);
    expect(s.device.name, 'DESKTOP-WIN10');
    await d.click(find.descendant(of: find.byType(WinDialog), matching: find.byType(WinInput)));
    await d.type('Studio-07', enter: true);
    expect(s.device.name, 'STUDIO-07');
    expect(find.byType(WinDialog), findsNothing);
    expect(s.execute('ms-settings:powersleep'), isTrue);
    await d.settle();
    expect(d.model.page, SettingPage.power);
    expect(s.instances.length, 1);
    await d.go(.about);
    expect(DeskLabels.text('STUDIO-07'), findsOne);
    d.settings.close();
    await d.settle();
    await d.go(.about);
    expect(DeskLabels.text('STUDIO-07'), findsOne);
  });

  testWidgets('显示设置的 175% 选项原位展开，虚拟桌面缩放也计入物理留白', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .display, size: const .new(2240, 1526), maximized: true);
    d.session.prefs.update((p) => p.display = (resolution: null, portrait: false, scale: 1.75));
    await d.settle();
    final field = d.key('display-scale');
    final rect = t.getRect(field);
    expect(rect.size, const Size(490, 56));
    await d.click(field);
    final row = d.choice(1.75);
    expect(t.getRect(row), rect);
    final ratio = MediaQuery.devicePixelRatioOf(t.element(row));
    expect(ratio, 1.75);
    final margin = t.widget<Div>(row).style!.margin!.resolve(.ltr);
    expect(margin * ratio, const EdgeInsets.symmetric(horizontal: 4, vertical: 2));
    expect(t.getCenter(d.choice(1.0)).dy, rect.center.dy - 3 * rect.height);
    expect(t.getCenter(d.choice(2.5)).dy, rect.center.dy + 3 * rect.height);
    await d.press(.escape);
  });

  testWidgets('体验共享在 175% 缩放下对齐第 5 项「下载」，任务栏改变或重选目录都不偏移', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .share, size: const .new(1160, 744));
    t.view.physicalSize = t.view.physicalSize * 1.75;
    t.view.devicePixelRatio = 1.75;
    await d.settle();
    final files = d.session.files;
    final field = d.key('receive-folder');
    final rect = t.getRect(field);
    final caption = find.byWidgetPredicate((w) => w is Div && w.child == '下载');
    final label = t.getTopLeft(find.descendant(of: field, matching: caption));
    await d.click(field);
    expect(t.getRect(d.choice(files.downloads)), rect);
    expect(t.getTopLeft(find.descendant(of: d.choice(files.downloads), matching: caption)), label);
    expect(t.getTopLeft(d.choice(files.objects)).dy, rect.top - 4 * rect.height);
    expect(t.getBottomRight(d.choice(files.desktop)).dy, rect.bottom + 2 * rect.height);
    expect(d.choice(files.downloads).hitTestable(), findsOne);
    await d.save('settings-receive-folder');
    d.session.prefs.update((p) => p.taskbarLanes = 2);
    await d.settle();
    expect(t.getRect(d.choice(files.downloads)), t.getRect(field));
    await d.click(d.choice(files.pictures));
    expect(d.session.device.receiveFolder, same(files.pictures));
    expect(d.choice(files.downloads), findsNothing);
    await d.click(field);
    expect(t.getRect(d.choice(files.pictures)), t.getRect(field));
    await d.press(.escape);
  });

  testWidgets('开启文件剪贴板历史、清理和存储感知，回收站数据与新窗口都即时响应', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .clipboard);
    final f = d.session.files;
    await d.click(d.key('clipboard-history'));
    final a = f.create(f.desktop, kind: .text, name: '剪贴板测试内容.txt');
    f.copy([a]);
    await d.settle();
    expect(DeskLabels.text(a.name), findsWidgets);
    final id = f.clips.visible.single.id;
    f.clips.togglePin(id);
    await d.hit(d.command('打开剪贴板'));
    expect(d.key('panel-clipboard'), findsOne);
    await d.press(.escape);
    await d.hit(d.command('清除'));
    expect(f.clipboard, isEmpty);
    expect(f.clips.visible.single.id, id);
    f.clips.togglePin(id);
    await d.settle();
    await d.hit(d.command('清除'));
    expect(f.clipboardHistory, isEmpty);
    await d.go(.storage);
    await d.save('settings-storage');
    await d.click(d.key('storage-sense'));
    expect(d.session.device.savingStorage, isTrue);
    await d.click(d.link('配置存储感知或立即运行'));
    await d.click(d.command('立即清理'));
    expect(DeskLabels.text('没有可清理的旧文件。'), findsOne);
  });

  for (final compact in [false, true]) {
    testWidgets('系统设置全部十八个页面布局、深链接和末项可访问，极窄布局=$compact', (t) async {
      final d = SettingsDesk(t, dark: compact);
      await d.setup(
        size: compact ? const Size(320, 350) : const Size(1280, 800),
        scale: compact ? 2 : 1,
        page: .display,
        maximized: !compact,
      );
      final pages = SettingPage.values.where((p) => p.group == SettingGroup.system);
      for (final page in pages) {
        await d.go(page);
        final last = d.link('提供反馈');
        expect(last, findsOne, reason: page.name);
        await d.reveal(last);
        expect(last.hitTestable(), findsOne, reason: page.name);
      }
      expect(d.session.panel.value, ShellPanel.none);
    });
  }
}
