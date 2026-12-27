import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/files/store.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  test('卸载前保护活动窗口和文档，重新安装遇重名不覆盖误放的文件', () {
    final s = DesktopSession(buildContent: (_, _) => const WindowContent(child: SizedBox.shrink()));
    addTearDown(s.dispose);
    final fs = s.files;
    final exe = s.applicationFile(.calculator)!;
    final parent = exe.parent!;
    final running = s.launch(.calculator);
    expect(() => s.setInstalled(.calculator, false), throwsA(isA<FileProblem>()));
    expect(fs.available(exe), isTrue);
    running.close();
    s.setInstalled(.calculator, false);
    expect(fs.available(exe), isFalse);
    final conflict = fs.create(parent, kind: .text, name: exe.name, text: '文档');
    expect(() => s.setInstalled(.calculator, true), throwsA(isA<FileProblem>()));
    expect(s.prefs.installed(.calculator), isFalse);
    expect(conflict.text, '文档');
    fs.rename(conflict, '文档.txt');
    s.setInstalled(.calculator, true);
    expect(fs.available(exe), isTrue);
    expect(fs.available(conflict), isTrue);
    expect(fs.resolve(exe.path), same(exe));
  });

  testWidgets('搜索应用后卸载可以撤回；确认才同步文件、开始磁贴、固定按钮与启动项', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .apps, size: const Size(1463, 914), maximized: true);
    final s = d.session;
    s.prefs.pinTask(.calculator, true);
    s.prefs.startup.add(DeskApp.calculator);
    await d.settle();
    await d.save('settings-apps');
    await d.choose('apps-order', 1);
    await d.click(d.key('filter-apps'));
    await d.type('calc');
    expect(find.byType(WinExpander), findsOne);
    await d.click(DeskLabels.text('计算器'));
    await d.save('settings-app-filter');
    final uninstall = d.command('卸载');
    await d.hit(uninstall);
    await d.press(.escape);
    expect(s.prefs.installed(.calculator), isTrue);
    await d.hit(uninstall);
    await d.click(find.descendant(of: find.byType(WinDialog), matching: uninstall));
    expect(s.prefs.installed(.calculator), isFalse);
    expect(s.prefs.pinnedTasks, isNot(contains(DeskApp.calculator)));
    expect(s.prefs.pinnedStart, isNot(contains(DeskApp.calculator)));
    expect(s.prefs.startup, isNot(contains(DeskApp.calculator)));
    expect(s.files.available(s.applicationFile(.calculator)!), isFalse);
    expect(s.launch(.calculator), d.settings);
    await d.settle();
    expect(d.model.page, SettingPage.features);
    await d.hit(DeskLabels.text('计算器'));
    await d.hit(d.command('安装'));
    expect(s.prefs.installed(.calculator), isTrue);
    expect(s.files.available(s.applicationFile(.calculator)!), isTrue);
    expect(s.prefs.startup, isEmpty);
  });

  testWidgets('默认应用对文件关联生效，改回默认后文本可交给记事本', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .defaults);
    final s = d.session;
    final file = s.files.desktop.children.firstWhere((i) => i.kind == .text);
    await d.click(d.key('choose-text'));
    await d.save('settings-defaults');
    await d.click(d.key('default-edge'));
    s.openEntry(file);
    await d.settle();
    expect(s.running(.edge).single.route.value, 'file:${file.id}');
    d.window.close();
    await d.settle();
    await d.hit(d.command('重置'));
    s.openEntry(file);
    await d.settle();
    expect(s.running(.notepad).single.file, same(file));
  });

  testWidgets('帐户头像、名称、睡眠唤醒选项与启动项立即联动，模拟重启只启动选中应用', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .account);
    final s = d.session;
    await d.hit(d.link('更改帐户名称'));
    await d.type('Alice Chang', enter: true);
    await d.click(d.choice(AccountPicture.letters));
    expect(s.prefs.user, 'Alice Chang');
    expect(DeskLabels.text('AC'), findsNWidgets(2));
    await d.save('settings-account');
    await d.go(.signin);
    await d.choose('signin-after-sleep', false);
    expect(s.prefs.lockAfterSleep, isFalse);
    await d.hit(d.link('管理启动应用'));
    await d.hit(d.key('startup-notepad'));
    await d.hit(d.key('startup-photos'));
    await d.choose('startup-order', 1);
    expect(s.prefs.startup, {DeskApp.photos, DeskApp.notepad});
    await d.save('settings-startup');
    s.restart();
    await d.settle();
    expect(s.screen.value, SessionScreen.locked);
    expect(s.instances.map((e) => e.app).toSet(), s.prefs.startup);
    await d.press(.enter);
    await d.click(d.key('start'));
    expect(DeskLabels.text('AC'), findsOne);
  });

  testWidgets('应用与帐户的窄窗、双倍文本、长用户名仍能使用，默认应用对话框可取消', (t) async {
    final d = SettingsDesk(t, dark: true);
    await d.setup(page: .account, scale: 2, size: const Size(320, 350));
    d.session.prefs.update((p) => p.user = '长用户名' * 8);
    await d.settle();
    for (final page in SettingPage.values.where((p) => p.group == .software || p.group == .user)) {
      await d.go(page);
      if (page == .features) {
        await d.hit(DeskLabels.text('照片'));
        await d.reveal(d.command('卸载'));
      }
      if (page == .defaults) {
        await d.hit(d.key('choose-picture'));
        await d.press(.escape);
        expect(d.session.prefs.imageInBrowser, isFalse);
      }
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
