import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/apps/calendar.dart';
import 'package:win_example/src/desktop/agenda.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/ui.dart';

import '../support/desktop.dart';
import '../support/evidence.dart';
import '../support/labels.dart';

void main() {
  setUpAll(Evidence.loadFonts);
  late DeskHarness d;
  late DesktopAgenda book;
  late DateTime today;
  late DesktopSession s;
  Finder button(String caption) => find.byWidgetPredicate((w) => w is WinButton && w.child == caption);
  Future<void> setup(WidgetTester t, {bool narrow = false}) async {
    d = DeskHarness(t, CalendarApp.open, dark: narrow);
    await d.mount(size: narrow ? const Size(320, 359) : const Size(1100, 768), scale: narrow ? 2 : 1);
    s = d.session;
    book = s.calendar;
    today = DesktopAgenda.day(s.localNow);
    s.launch(.calendar);
    await d.settle();
  }

  Future<void> hit(String id) => d.click(d.key(id));

  testWidgets('从月历新建事件，工作筛选、查找、改名、删除和取消均使用原日程身份', (t) async {
    await setup(t);
    await hit('day-2026-12-16');
    await hit('agenda-create');
    await d.type('版本评审');
    await hit('event-place');
    await d.type('会议室一');
    await hit('event-day');
    await hit('event-kind-true');
    await hit('event-alert');
    await d.save('calendar-create');
    await hit('event-save');
    final day = DateTime(2026, 12, 16);
    final event = book.on(day).single;
    expect(event.work, true);
    expect(event.remind, true);
    expect(event.place, '会议室一');
    expect(event.clock, '09:00');
    expect(d.key('agenda-tag-${event.id}'), findsOne);
    await hit('agenda-filter-true');
    expect(d.key('agenda-tag-${event.id}'), findsNothing);
    await hit('agenda-filter-true');
    await d.press(.keyF, ctrl: true);
    await d.type('会议室');
    await hit('agenda-event-${event.id}');
    await d.type('周三评审');
    await hit('event-save');
    expect(book.on(day).single.id, event.id);
    expect(book.on(day).single.title, '周三评审');
    await hit('agenda-tag-${event.id}');
    await hit('event-delete');
    await d.press(.escape);
    expect(book.has(day), true);
    await hit('event-delete');
    await d.click(button('删除').last);
    expect(book.has(day), false);
  });

  testWidgets('跨年翻月、键盘选日、周视图同时段排列，切回月视图保留选中日', (t) async {
    await setup(t);
    final a = book.save(date: today, title: '设计会议', time: const Duration(hours: 9), work: true);
    final b = book.save(date: today, title: '资料整理', time: const Duration(hours: 9, minutes: 30));
    final c = book.save(date: today, title: '收件', time: const Duration(hours: 14));
    final late = book.save(date: today, title: '确认', time: const Duration(hours: 23, minutes: 59));
    final early = book.save(
      date: today,
      title: '签收',
      time: const Duration(hours: 23, minutes: 50),
      length: const Duration(minutes: 5),
    );
    final all = book.save(date: today, title: '全天');
    book.save(date: DateTime(2026, 12, 16), title: '准备发布', work: true);
    book.save(date: DateTime(2026, 12, 18), title: '阅读小组');
    book.save(date: DateTime(2026, 12, 25), title: '家庭聚会');
    book.save(date: DateTime(2026, 12, 28), title: '周报', work: true);
    await d.settle();
    await d.save('calendar-month');
    await hit('agenda-week');
    await d.save('calendar-week');
    Rect bounds(AgendaEvent e) => t.getRect(d.key('appointment-${e.id}'));
    expect(bounds(a).overlaps(bounds(b)), false);
    expect(bounds(c).width, closeTo(2 * bounds(a).width, .01));
    expect(bounds(early).overlaps(bounds(late)), false);
    expect(bounds(late).height, greaterThanOrEqualTo(22));
    expect(d.key('agenda-tag-${all.id}'), findsOne);
    expect(d.key('appointment-${all.id}'), findsNothing);
    await hit('agenda-month');
    await hit('day-2026-12-31');
    await d.press(.arrowRight);
    expect(DeskLabels.text('2027年1月'), findsOne);
    await d.press(.pageUp);
    expect(DeskLabels.text('2026年12月'), findsOne);
    await hit('agenda-today');
    await hit('agenda-selection');
    expect(d.key('agenda-event-${a.id}'), findsOne);
    await d.save('calendar-agenda');
  });

  testWidgets('托盘新增、点击同一日期重复导航、锁屏显示和隐私开关联动', (t) async {
    await setup(t);
    s.show(.clock);
    await d.settle();
    await d.click(d.button('添加事件'));
    await d.type('预约理发', enter: true);
    final item = book.on(today).single;
    expect(item.allDay, true);
    expect(DeskLabels.text('预约理发').hitTestable(), findsAtLeastNWidgets(1));
    await d.save('calendar-tray');
    await d.click(DeskLabels.text('预约理发').hitTestable().last);
    expect(s.panel.value, ShellPanel.none);
    expect(d.key('agenda-event-${item.id}'), findsOne);
    await hit('agenda-next');
    expect(d.key('agenda-event-${item.id}'), findsNothing);
    s.launch(.calendar, page: today.toIso8601String());
    await d.settle();
    expect(d.key('agenda-event-${item.id}'), findsOne);
    s.prefs.update((p) => p.lockAgenda = true);
    s.screen.value = SessionScreen.locked;
    await d.settle();
    expect(DeskLabels.text('预约理发').hitTestable(), findsOne);
    s.prefs.update((p) => p.lockAgenda = false);
    await d.settle();
    expect(DeskLabels.text('预约理发').hitTestable(), findsNothing);
  });

  testWidgets('窄屏高倍率仍能新建、搜索和打开导航，不挤出日程按钮', (t) async {
    await setup(t, narrow: true);
    await d.save('calendar-narrow');
    await hit('agenda-add');
    await d.type('家庭会议', enter: true);
    expect(book.on(today).single.title, '家庭会议');
    await hit('agenda-nav');
    await d.save('calendar-narrow-nav');
    await d.press(.escape);
    await hit('agenda-search');
    await d.type('家庭');
    expect(DeskLabels.text('家庭会议'), findsOne);
    await d.press(.escape);
  });
}
