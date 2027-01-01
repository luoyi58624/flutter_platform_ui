import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/preferences.dart';
import 'package:win_example/src/settings/catalog.dart';
import 'package:win_example/src/ui.dart';

import '../support/labels.dart';
import 'fixture.dart';

void main() {
  test('手动校时保留经过时长，切换时区仍基于同一瞬间，自动设置可恢复', () {
    final p = DesktopPreferences();
    addTearDown(p.dispose);
    final now = DateTime.utc(2026, 12, 31, 17, 50);
    p.utcOffset = 480;
    expect(p.localTime(now), DateTime(2027, 1, 1, 1, 50));
    p.setClock(DateTime(2024, 2, 28, 23, 59, 59), now);
    expect(p.localTime(now.add(const Duration(seconds: 2))), DateTime(2024, 2, 29, 0, 0, 1));
    p.utcOffset = 345;
    expect(p.localTime(now), DateTime(2024, 2, 28, 21, 44, 59));
    p.setAutomaticTime(true);
    expect(p.localTime(now), DateTime(2026, 12, 31, 23, 35));
  });

  testWidgets('日期时间双层草稿只在外层更改后影响任务栏，恢复自动设置可回到会话时钟', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .date);
    final s = d.session;
    await d.save('settings-time');
    final original = s.localNow;
    expect(t.widget<Button>(d.key('clock-change')).disabled, isTrue);
    await d.click(d.key('clock-auto'));
    await d.click(d.key('clock-change'));
    await d.save('settings-clock-change');
    await d.click(find.byType(DatePicker));
    await d.save('settings-clock-date');
    await d.click(d.key('2026年12月23日'));
    await d.click(d.command('确定'));
    await d.click(find.byType(TimePicker));
    await d.save('settings-clock-time');
    await d.press(.arrowDown);
    await d.click(d.command('确定'));
    expect(s.localNow, original);
    await d.click(find.descendant(of: find.byType(WinDialog), matching: d.command('更改')));
    expect(s.localNow, DateTime(2026, 12, 23, 16, 26, 43));
    expect(DeskLabels.text('16:26'), findsOne);
    await d.hit(d.key('clock-seconds'));
    expect(DeskLabels.text('16:26:43'), findsOne);
    await d.hit(d.key('clock-auto'));
    expect(s.localNow, original);
    await d.hit(d.key('clock-zone'));
    await d.save('settings-zones');
    await d.press(.end);
    await d.press(.enter);
    expect(s.prefs.utcOffset, 840);
    await d.hit(d.key('zone-auto'));
    expect(s.localNow, original);
  });

  testWidgets('格式、每周起始日、任务栏输入法和设置互相同步', (t) async {
    final d = SettingsDesk(t);
    await d.setup(page: .region);
    await d.choose('week-first', false);
    await d.choose('short-date', '-');
    await d.choose('hour-cycle', false);
    await d.save('settings-region');
    expect(DeskLabels.text('2026-12-15'), findsWidgets);
    await d.click(d.key('tray-clock'));
    final calendar = find.byType(WinCalendar);
    final sunday = find.descendant(of: calendar, matching: DeskLabels.text('日'));
    final monday = find.descendant(of: calendar, matching: DeskLabels.text('一'));
    expect(t.getCenter(sunday).dx, lessThan(t.getCenter(monday).dx));
    expect(DeskLabels.text('下午 3:26:43'), findsWidgets);
    await d.press(.escape);
    await d.go(.language);
    await d.click(d.key('input-en'));
    expect(d.session.prefs.englishInput, isTrue);
    await d.hit(d.link('在任务栏切换语言'));
    await d.click(DeskLabels.text('微软拼音').last);
    expect(d.session.prefs.englishInput, isFalse);
  });

  testWidgets('小屏幕与大字号时标题不抢占正文，时间选择可滚到并关闭', (t) async {
    final d = SettingsDesk(t, dark: true);
    await d.setup(page: .date, size: const Size(320, 350), scale: 2);
    for (final page in SettingPage.values.where((p) => p.group == .time)) {
      await d.go(page);
      if (page == .date) {
        await d.hit(d.key('clock-auto'));
        await d.hit(d.key('clock-change'));
        await d.hit(find.byType(TimePicker));
        await d.save('settings-time-small');
        await d.click(find.descendant(of: find.byType(WinDialog).last, matching: d.command('取消')));
        await d.press(.escape);
        expect(find.byType(WinDialog), findsNothing);
      }
      await d.reveal(d.link('提供反馈'));
      expect(d.link('提供反馈').hitTestable(), findsOne, reason: page.name);
    }
  });
}
