import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/browser.dart';
import 'package:win_example/src/apps/edge.dart';
import 'package:win_example/src/desktop/device.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/desktop/wallpaper.dart';
import 'package:win_example/src/settings/app.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DesktopSession s;
  late DeskHarness d;
  late LocalBrowser browser;
  Future<void> setup(WidgetTester t, {String? page, bool narrow = false}) async {
    d = DeskHarness(t, (s, i) => i.app == .settings ? SettingsApp.open(s, i) : EdgeApp.open(s, i), dark: narrow);
    await d.mount(size: narrow ? const Size(320, 352) : const Size(1170, 757), scale: narrow ? 2 : 1);
    s = d.session;
    final window = s.launch(.edge, page: page);
    browser = (window.child as EdgeApp).browser;
    await d.settle();
  }

  Future<void> hit(String key) => d.click(d.key(key));
  Future<void> goto(String query) async {
    await d.press(.keyL, ctrl: true);
    await d.type(query, enter: true);
  }

  testWidgets('新标签页点击指南，搜索设置条目，后退前进、收藏和实际设置深链', (t) async {
    await setup(t);
    await d.save('edge-start');
    await hit('help-explorer');
    expect(browser.route, browser.app(.explorer));
    await d.save('edge-explorer');
    await goto('设置');
    expect(browser.query(browser.route), '设置');
    await goto('任务栏');
    expect(browser.query(browser.route), '任务栏');
    await d.save('edge-search');
    await hit('page-setting-taskbar');
    expect(browser.setting(browser.route), SettingPage.taskbar);
    await d.press(.keyD, ctrl: true);
    expect(s.favoritePages.single, browser.route);
    await hit('edge-back');
    expect(browser.query(browser.route), '任务栏');
    await hit('edge-forward');
    await hit('guide-open-taskbar');
    expect(t.widget<SettingsApp>(find.byType(SettingsApp)).model.page, SettingPage.taskbar);
  });

  testWidgets('起始页搜索框按回车跳转后仍能重复使用地址栏，不把文件名解释为域名', (t) async {
    await setup(t);
    await hit('edge-search');
    await d.type('待办事项.txt', enter: true);
    expect(browser.query(browser.route), '待办事项.txt');
    final file = s.files.resolve(r'文档\待办事项.txt')!;
    await hit('page-file-${file.id}');
    expect(browser.entry(browser.route), file);
    await goto('帮助');
    await goto('待办事项.txt');
    expect(browser.query(browser.route), '待办事项.txt');
  });

  testWidgets('标题栏页签与快捷键：关闭撤销后独立历史仍有效，关闭最后一个退出', (t) async {
    await setup(t, page: 'app:notepad');
    final first = browser.current;
    await d.press(.keyT, ctrl: true);
    expect(browser.tabs.length, 2);
    expect(browser.route, LocalBrowser.home);
    await d.type('计算器', enter: true);
    final second = browser.current;
    await d.press(.equal, ctrl: true);
    expect(second.zoom, 1.1);
    await d.press(.tab, ctrl: true);
    expect(browser.current, same(first));
    expect(first.zoom, 1);
    await d.press(.keyW, ctrl: true);
    expect(browser.current, second);
    await d.press(.keyT, ctrl: true, shift: true);
    expect(browser.current, first);
    await d.save('edge-tabs');
    await hit('edge-tab-${second.id}');
    expect(browser.current, second);
    await d.press(.arrowLeft, alt: true);
    expect(browser.route, LocalBrowser.home);
    await goto('屏幕');
    expect(second.canForward, false);
    await d.press(.keyW, ctrl: true);
    await d.press(.keyW, ctrl: true);
    expect(s.running(.edge), isEmpty);
  });

  testWidgets('外部重复帮助请求重用同一标签，文档和照片关联追踪移动、改名及还原', (t) async {
    await setup(t, page: 'help:night');
    final first = browser.current;
    expect(browser.setting(browser.route), SettingPage.night);
    final fs = s.files;
    final doc = fs.resolve(r'文档\阅读笔记.md')!;
    final image = fs.resolve(r'图片\壁纸\海岸线.jpg')!;
    s.prefs.update((p) {
      p.textInBrowser = true;
      p.imageInBrowser = true;
    });
    s.openEntry(doc);
    await d.settle();
    expect(find.byType(WinTextEditor), findsOne);
    fs.rename(doc, '摘录.md');
    await d.settle();
    expect(d.window.title, contains('摘录.md'));
    s.openEntry(image);
    await d.settle();
    expect(find.byType(WinZoomView), findsOne);
    await d.save('edge-picture');
    s.launch(.edge, page: 'help:night');
    await d.settle();
    expect(browser.current, first);
    s.launch(.edge, page: 'help:night');
    await d.settle();
    expect(browser.tabs, hasLength(3));
    s.openEntry(doc);
    await d.settle();
    fs.recycleItems([doc]);
    await d.settle();
    expect(DeskLabels.text('找不到文件'), findsOne);
    fs.restore([doc]);
    await d.settle();
    expect(find.byType(WinTextEditor), findsOne);
  });

  testWidgets('断网仍能搜索虚拟磁盘，错误 URL 不发网请求，历史可删除并独立于收藏夹', (t) async {
    await setup(t);
    s.device.wlan.connect(null);
    await goto('https://example.invalid/');
    expect(DeskLabels.text('网络连接已断开'), findsOne);
    expect(s.pageHistory, isEmpty);
    await goto('edge://search?q=%ff');
    expect(t.takeException(), isNull);
    await goto('*.txt');
    expect(browser.query(browser.route), '*.txt');
    await hit('edge-star');
    await d.press(.keyH, ctrl: true);
    await d.save('edge-history');
    expect(s.pageHistory, isNotEmpty);
    await hit('edge-remove-0');
    expect(s.favoritePages, hasLength(1));
    s.prefs.update((p) => p.keepSearchHistory = false);
    s.clearSearchHistory();
    await d.press(.keyO, ctrl: true, shift: true);
    await hit('page-visit-0');
    expect(browser.query(browser.route), '*.txt');
    expect(s.pageHistory, isEmpty);
  });

  testWidgets('站点仅访问虚拟设备，撤回许可即时停止，重新允许时不自动启动', (t) async {
    await setup(t);
    await hit('edge-permission');
    await hit('sample-camera');
    expect(s.device.lastAccess.values.single, s.now());
    await d.save('edge-permissions');
    final preview = find.descendant(of: find.byType(EdgeApp), matching: find.byType(WallpaperPicture));
    expect(preview, findsOne);
    s.device.change(() => s.device.denied[DeviceAccess.camera]!.add(.edge));
    await d.settle();
    expect(d.key('sample-camera'), findsNothing);
    s.device.change(() => s.device.denied[DeviceAccess.camera]!.clear());
    await d.settle();
    expect(d.key('sample-camera'), findsOne);
    expect(preview, findsNothing);
  });

  testWidgets('窄屏深色高倍率，新建标签页与帮助和地址栏不挤出客户区', (t) async {
    await setup(t, narrow: true);
    await d.save('edge-narrow');
    await d.press(.keyT, ctrl: true);
    await goto('蓝牙');
    await d.save('edge-narrow-search');
    await d.press(.keyW, ctrl: true);
    s.launch(.edge, page: 'explorer');
    await d.settle();
    await d.save('edge-narrow-guide');
    expect(browser.route, browser.app(.explorer));
  });
}
