import 'package:flutter_test/flutter_test.dart';
import 'package:win_example/src/desktop/agenda.dart';
import 'package:win_example/src/desktop/session.dart';
import 'package:win_example/src/ui.dart';

void main() {
  late DesktopSession s;
  late DesktopAgenda book;
  late DateTime now;
  setUp(() {
    now = DateTime(2028, 2, 29, 12, 38, 30);
    s = DesktopSession(
      clock: () => now,
      buildContent: (s, i) => const WindowContent(child: SizedBox.shrink()),
    );
    book = s.calendar;
  });
  tearDown(() => s.dispose());

  test('全天优先，按时间排序，跨月移动保持身份且旧编辑命令无法覆盖', () {
    final a = book.save(date: now, title: '周会', time: const Duration(hours: 14), work: true);
    final b = book.save(date: now, title: '吃饭', time: const Duration(hours: 13), place: '滨江');
    final c = book.save(date: now, title: '节日');
    expect(book.on(now), [c, b, a]);
    expect(() => book.on(now).clear(), throwsUnsupportedError);
    final next = DateTime(2028, 3, 1);
    final d = book.save(
      previous: b,
      date: next,
      title: '午餐',
      place: '滨江',
      time: const Duration(hours: 12, minutes: 30),
    );
    expect(d.id, b.id);
    expect(d.summary, '12:30  午餐');
    expect(book.on(now), [c, a]);
    expect(book.remove(b), false);
    expect(() => book.save(previous: b, date: next, title: '过时更改'), throwsStateError);
    expect(() => book.save(previous: d, date: next, title: '  '), throwsArgumentError);
    expect(book.between(now, next, query: '滨江'), [d]);
    expect(book.between(now, next), [c, a, d]);
    expect(book.remove(d), true);
    expect(book.has(next), false);
  });

  testWidgets('按示例时间到点提醒，回拨不重发，改期或删除取消旧提醒', (t) async {
    const time = Duration(hours: 12, minutes: 39);
    book.save(date: now, title: '设计会', time: time, remind: true);
    final cancelled = book.save(date: now, title: '临时', time: time, remind: true);
    final moved = book.save(date: now, title: '饭', time: time, remind: true);
    book.remove(cancelled);
    book.save(previous: moved, date: now, title: '午饭', time: const Duration(hours: 13), remind: true);
    expect(s.alerts.value, isEmpty);
    now = now.add(const Duration(seconds: 30));
    await t.pump(const Duration(seconds: 30));
    expect(s.alerts.value.single.text, '设计会');
    s.prefs.setClock(DateTime(2028, 2, 29, 12, 0), now);
    s.prefs.setClock(DateTime(2028, 2, 29, 13, 0), now);
    expect(s.alerts.value.map((x) => x.text), ['午饭', '设计会']);
    s.prefs.setClock(DateTime(2028, 2, 29, 15), now);
    expect(s.alerts.value, hasLength(2));
  });
}
