import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('开始预览使用真实磁贴尺寸和停靠边，不创建额外应用，也不截获命令', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .start);
    final p = d.session.prefs;
    final menu = d.key('preview-menu');
    final bar = d.key('preview-taskbar');
    final calendar = d.key('preview-tile-calendar');
    expect(t.getSize(calendar).width, 106);
    expect(t.getSize(menu), const Size(648, 624));
    expect(t.getBottomLeft(menu), t.getTopLeft(bar));
    await d.save('settings-start');
    await d.click(d.key('start-more'));
    expect(p.moreStartTiles, true);
    expect(t.getSize(calendar).width, 78.5);
    await d.click(d.key('start-apps'));
    expect(t.getSize(menu).width, 402);
    p.update((p) {
      p.taskbarEdge = .right;
      p.taskbarColumns = 2;
      p.start.resize(.calendar, .wide);
      p.startHeight = 378;
    });
    await d.settle();
    expect(t.getTopRight(menu), t.getTopLeft(bar));
    expect(t.getSize(menu).height, 378);
    expect(t.getSize(calendar), const Size(161, 78.5));
    await d.click(d.key('start-full'));
    expect(t.getSize(menu), const Size(1156, 720));
    expect(d.session.instances, hasLength(1));
    await d.save('settings-start-full');
  });

  testWidgets('背景与指针选择、不同锁屏、虚拟图片浏览及文件缩略图一致', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .background);
    final p = d.session.prefs;
    await d.save('settings-background');
    await d.click(d.choice(Wallpaper.dusk));
    expect(p.wallpaper, Wallpaper.dusk);
    await d.save('settings-dusk');
    await d.click(d.key('browse-image'));
    await d.save('settings-wallpaper-list');
    final coast = d.session.files.resolve(r'图片\壁纸\海岸线.jpg')!;
    await d.click(d.key('file-${coast.id}'), twice: true);
    expect(p.wallpaper, Wallpaper.ocean);
    await d.choose('wallpaper-fit', BoxFit.contain);
    expect(p.fit, BoxFit.contain);
    await d.go(.lock);
    await d.click(d.choice(Wallpaper.dusk));
    expect(p.wallpaper, Wallpaper.ocean);
    expect(p.lockWallpaper, Wallpaper.dusk);
    await d.hit(d.key('lock-screen'));
    expect(d.session.screen.value, SessionScreen.locked);
    await d.save('desktop-locked');
    await d.press(.enter);
    expect(d.session.screen.value, SessionScreen.desktop);
    await d.go(.background);
    await d.choose('background-kind', true);
    expect(p.wallpaper, Wallpaper.solid);
  });

  testWidgets('切换明暗、色板、自定义颜色、自动强调色，关闭后再打开不丢预设', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .colors, size: const Size(1440, 940), maximized: true);
    final p = d.session.prefs;
    await d.save('settings-colors');
    await d.choose('color-mode', 'dark');
    expect(p.dark, isTrue);
    expect(p.shellDark, isTrue);
    await d.save('settings-colors-dark');
    final palette = d.key('windows-colors');
    await d.reveal(palette);
    final swatch = find.descendant(of: palette, matching: find.byType(WinTooltip)).at(19);
    await d.click(swatch);
    expect(p.accent, WinColorPalette.accents[19]);
    await d.save('settings-palette');
    await d.hit(d.link('自定义颜色'));
    await d.save('settings-color-picker');
    await d.click(find.descendant(of: find.byType(WinColorPicker), matching: find.byType(WinInput)));
    await d.type('#225599');
    await d.click(d.command('完成'));
    expect(p.accent, const Color(0xff225599));
    expect(p.recentAccents.first, p.accent);
    await d.hit(d.key('window-accent'));
    expect(p.accentOnWindows, isTrue);
    await d.hit(d.key('color-auto'));
    expect(p.accent, p.wallpaper.accent);
    d.settings.close();
    await d.settle();
    await d.go(.colors);
    expect(p.automaticAccent, isTrue);
    await d.choose('color-mode', 'light');
    expect(p.dark, isFalse);
    expect(p.useDarkShell, isFalse);
  });

  testWidgets('主题切换跨 Windows 7 和 10 不重建窗口，图标、开始菜单和托盘与桌面联动', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .themes);
    final p = d.session.prefs;
    await d.save('settings-themes');
    await d.hit(d.choice(WindowsTheme.aero));
    expect(p.win7, isTrue);
    expect(d.window, same(d.settings));
    await d.save('settings-aero');
    await d.hit(d.choice(WindowsTheme.dusk));
    expect(p.dark, isTrue);
    expect(p.win7, isFalse);
    expect(p.wallpaper, Wallpaper.dusk);
    await d.go(.icons);
    final computer = d.key('desktop-${d.session.files.computer.id}');
    expect(computer, findsOne);
    await d.click(d.key('计算机'));
    expect(p.showComputer, isFalse);
    expect(computer, findsNothing);
    await d.go(.start);
    await d.click(d.key('start-full'));
    expect(p.startFullScreen, isTrue);
    await d.go(.taskbar);
    await d.click(d.key('small-bar'));
    expect(t.getSize(d.key('start')).height, 30);
    await d.choose('bar-search', SearchButton.box);
    expect(p.searchButton, SearchButton.box);
    await d.choose('bar-position', WinTaskbarEdge.left);
    expect(t.getSize(d.key('start')), const Size(54, 30));
    expect(d.session.workBounds.left, 54);
    await d.choose('bar-position', WinTaskbarEdge.bottom);
    expect(d.session.workBounds.left, 0);
    await d.go(.tray);
    await d.click(d.key('tray-电源'));
    expect(p.showBattery, isTrue);
    await d.save('settings-tray');
  });

  testWidgets('锁屏盖住完整导航器，唤醒键不提交对话框并恢复输入草稿', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .colors);
    await d.hit(d.link('自定义颜色'));
    final picker = find.byType(WinColorPicker);
    await d.click(find.descendant(of: picker, matching: find.byType(WinInput)));
    await d.type('#335588');
    final old = d.session.prefs.accent;
    final focus = FocusManager.instance.primaryFocus;
    d.session.screen.value = .locked;
    await d.settle();
    expect(picker, findsNothing);
    expect(DeskLabels.text('单击或按任意键继续'), findsOne);
    await d.press(.enter);
    expect(d.session.screen.value, SessionScreen.desktop);
    expect(picker, findsOne);
    expect(d.session.prefs.accent, old);
    expect(FocusManager.instance.primaryFocus, same(focus));
    await d.click(d.command('完成'));
    expect(d.session.prefs.accent, const Color(0xff335588));
  });

  testWidgets('个性化每一页在两倍字号与 320 像素宽度可滚至反馈，颜色对话框可退出', (t) async {
    final d = SettingsDesk(t);
    await d.setup(size: const Size(320, 378), scale: 2, page: .colors);
    for (final page in SettingPage.values.where((p) => p.group == SettingGroup.personal)) {
      await d.go(page);
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
    await d.go(.colors);
    await d.hit(d.link('自定义颜色'));
    expect(find.byType(WinColorPicker), findsOne);
    await d.save('settings-compact-picker');
    await d.press(.escape);
    expect(find.byType(WinDialog), findsNothing);
  });
}
