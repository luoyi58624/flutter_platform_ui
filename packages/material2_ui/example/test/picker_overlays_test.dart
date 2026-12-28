import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:material2_ui/material2_ui.dart' show M2Button, M2IconButton, M2DatePicker, M2TimePicker;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  Finder action(String name) => find.byWidgetPredicate((w) => w is M2Button && w.child == name);

  Future<GlobalKey> open(WidgetTester tester, String id, Type type) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named(id), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    await tester.tap(find.byType(type));
    await tester.pumpAndSettle();
    expect(action('取消').hitTestable(), findsOneWidget);
    expect(action('确定').hitTestable(), findsOneWidget);
    return key;
  }

  testWidgets('中文月历在窄屏翻年选元旦，确认前后字段值相互隔离', (tester) async {
    final key = await open(tester, 'date_picker', M2DatePicker);
    final field = find.byType(M2DatePicker);
    await Evidence.save(tester, key, 'm2-calendar-large');
    await tester.tap(find.byWidgetPredicate((w) => w is M2IconButton && w.tooltip == '下个月'));
    await tester.pumpAndSettle();
    await tester.tap(GalleryFind.text('1').last);
    await tester.pumpAndSettle();
    expect(tester.widget<M2DatePicker>(field).value, DateTime(2026, 12, 26));
    await Evidence.save(tester, key, 'm2-new-year-large');
    await tester.tap(action('确定'));
    await tester.pumpAndSettle();
    expect(tester.widget<M2DatePicker>(field).value, DateTime(2027, 1, 1));
  });

  testWidgets('切换时分表盘后按中文取消，保留原会议时间', (tester) async {
    final key = await open(tester, 'time_picker', M2TimePicker);
    await Evidence.save(tester, key, 'm2-clock-large');
    await tester.tap(find.byKey(const ValueKey('time-part-1')));
    await tester.pumpAndSettle();
    await Evidence.save(tester, key, 'm2-minutes-large');
    await tester.tap(action('取消'));
    await tester.pumpAndSettle();
    expect(tester.widget<M2TimePicker>(find.byType(M2TimePicker)).value, const Duration(hours: 9, minutes: 30));
  });
}
