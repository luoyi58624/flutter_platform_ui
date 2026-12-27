import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/catalog.dart';
import 'package:win_example/src/desktop/device.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/desktop/wallpaper.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/evidence.dart';
import '../support/labels.dart';
import 'fixture.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  test('索引排除整个子树、跟随移位；最近文件服从相同的隐藏与经典范围规则', () {
    final s = DesktopSession(buildContent: (_, _) => const WindowContent(child: SizedBox()));
    addTearDown(s.dispose);
    final fs = s.files;
    final dir = fs.create(fs.documents, name: '会议文件夹');
    final folder = fs.create(dir, name: '第一季度');
    final file = fs.create(folder, name: '组会摘要.txt', kind: .text);
    fs.visit(file);
    expect(s.recentFiles, contains(file));
    expect(s.indexedFiles('组会'), [file]);
    s.prefs.ignoredFolders.add(dir.id);
    expect(s.indexedFiles('组会'), isEmpty);
    expect(s.recentFiles, isNot(contains(file)));
    expect(fs.search(dir, '组会'), [file]);
    fs.rename(dir, '迁移目录');
    fs.transfer([dir], fs.data, move: true);
    expect(s.indexedFiles('摘要'), isEmpty);
    s.prefs.ignoredFolders.clear();
    expect(s.indexedFiles('摘要'), [file]);
    s.prefs.searchAll = false;
    expect(s.indexedFiles('摘要'), isEmpty);
    expect(s.recentFiles, isNot(contains(file)));
    fs.transfer([dir], fs.desktop, move: true);
    fs.setAttributes(dir, hidden: true);
    expect(s.recentFiles, isNot(contains(file)));
    expect(s.indexedFiles('组会'), isEmpty);
    s.prefs.showHidden = true;
    expect(s.recentFiles, contains(file));
    expect(s.indexedFiles('组会'), [file]);
    expect(s.indexedFiles(''), orderedEquals(fs.profile.descendants));
  });

  test('停止跟踪会同时清流量和程序历史，重新开启不补记暂停时间', () {
    var time = DateTime(2026, 3, 7, 10);
    final s = DesktopSession(
      clock: () => time,
      buildContent: (_, _) => const WindowContent(child: SizedBox()),
    );
    addTearDown(s.dispose);
    s.launch(.edge);
    time = time.add(const Duration(seconds: 3));
    expect(s.appDuration(.edge), const Duration(seconds: 3));
    expect(s.device.wlan.total, greaterThan(0));
    s.setUsageTracking(false);
    time = time.add(const Duration(minutes: 5));
    s.launch(.explorer);
    expect(s.appDuration(.edge), Duration.zero);
    expect(s.device.wlan.total, 0);
    expect(s.launches, isEmpty);
    s.setUsageTracking(true);
    time = time.add(const Duration(seconds: 2));
    expect(s.appDuration(.edge), const Duration(seconds: 2));
    expect(s.appDuration(.explorer), const Duration(seconds: 2));
    expect(s.device.wlan.total, 45056 * 2);
  });

  testWidgets('从设置排除文档后，开始搜索和空查询同时不再显示，移除排除后立即恢复', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .indexing);
    final s = d.session;
    final fs = s.files;
    final file = fs.resolve(r'文档\待办事项.txt')!;
    s.files.visit(file);
    await d.settle();
    await d.click(d.key('经典'));
    expect(s.prefs.searchAll, false);
    await d.click(d.key('增强'));
    await d.hit(d.key('exclude-folder'));
    await d.press(.keyL, ctrl: true);
    await d.type('文档', enter: true);
    await d.click(d.key('picker-submit'));
    expect(s.prefs.ignoredFolders, {fs.documents.id});
    expect(s.recentFiles, isNot(contains(file)));
    await d.save('settings-indexing');
    s.show(.search, query: '待办事项');
    await d.settle();
    expect(DeskLabels.text(file.name), findsNothing);
    await d.press(.escape);
    await d.hit(d.key('excluded-${fs.documents.id}'));
    await d.hit(d.command('删除'));
    expect(s.prefs.ignoredFolders, isEmpty);
    s.show(.search, query: '待办事项');
    await d.settle();
    expect(DeskLabels.text(file.name), findsWidgets);
  });

  testWidgets('可独立删除搜索和文件历史，应用跟踪与搜索记录不会相互覆盖', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .permissions);
    final s = d.session;
    final file = s.files.recent.first;
    s.execute('calc');
    await d.go(.permissions);
    expect(s.runHistory, isNotEmpty);
    await d.click(d.key('search-history'));
    expect(s.runHistory, isEmpty);
    expect(s.recentApps, isEmpty);
    expect(s.launches, isNotEmpty);
    await d.hit(d.key('record-files'));
    s.files.visit(file);
    expect(s.files.recent, isEmpty);
    await d.save('settings-permissions');
    await d.go(.privacy);
    await d.click(d.key('track-usage'));
    expect(s.launches, isEmpty);
    expect(s.prefs.trackUsage, isFalse);
    await d.go(.permissions);
    await d.hit(d.key('record-files'));
    s.files.visit(file);
    await d.settle();
    expect(s.files.recent, [file]);
    await d.hit(d.key('clear-files'));
    expect(s.files.recent, isEmpty);
    expect(s.files.available(file), isTrue);
  });

  testWidgets('定位总开关、各应用权限、默认位置与清理记录互相独立', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .location);
    final device = d.session.device;
    expect(t.widget<WinSwitch>(d.key('allow-location')).disabled, true);
    await d.click(d.key('device-location'));
    await d.click(d.key('allow-location'));
    await d.choose('default-location', '杭州');
    await d.hit(d.key('location-calendar'));
    expect(device.requestSample(.location, .calendar), false);
    expect(device.lastAccess, isEmpty);
    await d.hit(d.key('locate'));
    expect(DeskLabels.text('默认位置：杭州'), findsOne);
    expect(device.lastAccess.containsKey((DeviceAccess.location, DeskApp.settings)), isTrue);
    await d.save('settings-location');
    await d.hit(d.key('clear-access'));
    expect(device.lastAccess, isEmpty);
    await d.hit(d.key('device-location'));
    expect(device.accepts(.location, .settings), isFalse);
    await d.hit(d.key('device-location'));
    expect(device.accepts(.location, .calendar), isFalse);
    expect(device.accepts(.location, .settings), isTrue);
  });

  testWidgets('关闭相机立即收起预览，麦克风的每应用权限也适用于声音页', (t) async {
    final d = SettingsDesk(t, dark: true);
    await d.setup(page: .camera);
    final device = d.session.device;
    final sample = find.byWidgetPredicate((w) => w is WallpaperPicture && w.image?.name == 'ocean');
    await d.hit(d.key('camera-preview'));
    expect(sample, findsOne);
    await d.reveal(sample);
    await d.save('settings-camera');
    await d.hit(d.key('camera-settings'));
    expect(sample, findsNothing);
    await d.hit(d.key('camera-settings'));
    expect(sample, findsNothing);
    await d.go(.microphone);
    await d.hit(d.command('测试示例信号'));
    expect(device.lastAccess.containsKey((DeviceAccess.microphone, DeskApp.settings)), isTrue);
    await d.hit(d.key('microphone-settings'));
    expect(device.accepts(.microphone, .settings), false);
    expect(device.accepts(.microphone, .edge), true);
    await d.go(.sound);
    expect(t.widget<WinButton>(d.command('测试示例信号')).disabled, true);
    await d.go(.microphone);
    await d.click(d.key('allow-microphone'));
    expect(device.accepts(.microphone, .edge), false);
  });

  testWidgets('搜索及隐私所有页面在 320 宽度、两倍字号下可访问底部操作', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .privacy, size: const Size(320, 350), scale: 2);
    for (final page in SettingPage.values.where((p) => p.group == .search || p.group == .privacy)) {
      await d.go(page);
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
