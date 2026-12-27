import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/settings/model.dart';

void main() {
  late AppInstance instance;
  late SettingsModel model;
  setUp(() {
    instance = AppInstance(.settings, 4, DateTime(2026), page: 'display');
    model = SettingsModel(instance);
  });
  tearDown(() {
    model.dispose();
    instance.route.dispose();
  });
  test('十三个分组的导航和详情完整，设备、分辨率和大小写关键字可以检索', () {
    expect(SettingGroup.values.length, 13);
    expect(SettingGroup.system.pages.length, 14);
    for (final page in SettingPage.values) {
      expect(SettingPage.byId(page.name), page);
      expect(page.group.pages.contains(page.parent ?? page), isTrue, reason: page.title);
      expect(SettingPage.search(page.title), contains(page));
    }
    expect(SettingPage.search('分辨率').first, SettingPage.display);
    expect(SettingPage.search('音量').first, SettingPage.sound);
    expect(SettingPage.search('应用音量').first, SettingPage.mixer);
    expect(SettingPage.search('  BlUETOOTh  ').first, SettingPage.bluetooth);
    expect(SettingPage.search(''), isEmpty);
    expect(SettingPage.search('不存在的功能'), isEmpty);
    expect(SettingPage.byId('personalization'), SettingPage.background);
  });
  test('同一快捷方式可反复打开，返回/前进还原搜索而不把当前页再压入栈', () {
    expect(model.page, SettingPage.display);
    expect(instance.route.value, isNull);
    model.back();
    expect(model.location, SettingsModel.home);
    model.forward();
    model.open(.display);
    model.search('   时间   ');
    model.open(.date);
    instance.route.value = 'display';
    instance.route.value = 'display';
    model.back();
    expect(model.page, SettingPage.date);
    model.back();
    expect(model.location, (page: null, query: '时间'));
    model.forward();
    expect(model.page, SettingPage.date);
    model.back();
    model.open(.language);
    expect(model.canGoForward, isFalse);
    instance.route.value = '其他设备';
    expect(model.location, (page: null, query: '其他设备'));
    instance.route.value = 'home';
    expect(model.location, SettingsModel.home);
    expect(instance.route.value, isNull);
  });
}
