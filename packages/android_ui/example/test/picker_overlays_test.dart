import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show AndroidButton, AndroidIconButton, AndroidDatePicker, AndroidTimePicker;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  Finder action(String name) => find.byWidgetPredicate((w) => w is AndroidButton && w.child == name);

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

  testWidgets('M3 中文弹层：默认色阶与暗色 RTL 大字下都能点到取消和确定', (tester) async {
    for (final (id, type) in [('date_picker', AndroidDatePicker), ('time_picker', AndroidTimePicker)]) {
      for (final compact in [false, true]) {
        final key = await Evidence.mount(
          tester,
          GalleryApp(initialPage: Exhibit.named(id), initialVersion: .m3, initialDark: compact, initialRtl: compact),
          compact ? const .new(320, 760) : const .new(390, 844),
          scale: compact ? 1.5 : 1,
        );
        await tester.tap(find.byType(type));
        await tester.pumpAndSettle();
        expect(action('确定').hitTestable(), findsOneWidget);
        await Evidence.save(tester, key, 'm3-$id-${compact ? 'large' : 'phone'}');
        await tester.tap(action('取消'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });

  testWidgets('中文月历在窄屏翻年选元旦，确认前后字段值相互隔离', (tester) async {
    final key = await open(tester, 'date_picker', AndroidDatePicker);
    final field = find.byType(AndroidDatePicker);
    await Evidence.save(tester, key, 'm2-calendar-large');
    await tester.tap(find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '下个月'));
    await tester.pumpAndSettle();
    await tester.tap(GalleryFind.text('1').last);
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidDatePicker>(field).value, DateTime(2026, 12, 26));
    await Evidence.save(tester, key, 'm2-new-year-large');
    await tester.tap(action('确定'));
    await tester.pumpAndSettle();
    expect(tester.widget<AndroidDatePicker>(field).value, DateTime(2027, 1, 1));
  });

  testWidgets('切换时分表盘后按中文取消，保留原会议时间', (tester) async {
    final key = await open(tester, 'time_picker', AndroidTimePicker);
    await Evidence.save(tester, key, 'm2-clock-large');
    await tester.tap(find.byKey(const ValueKey('time-part-1')));
    await tester.pumpAndSettle();
    await Evidence.save(tester, key, 'm2-minutes-large');
    await tester.tap(action('取消'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AndroidTimePicker>(find.byType(AndroidTimePicker)).value,
      const Duration(hours: 9, minutes: 30),
    );
  });
}
