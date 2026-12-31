import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:android_ui/android_ui.dart' show ComponentVariant, Div, AndroidButton;

import 'support/gallery_find.dart';
import 'support/evidence.dart';

void main() {
  final primary = find.byKey(const Key('book'));
  final favorite = find.byKey(const Key('favorite'));

  testWidgets('报名、取消、重复点按与再次确认不串状态；收藏和外观独立', (tester) async {
    final key = await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('button')), const Size(1240, 920));
    final initial = tester.getSize(primary);
    expect(GalleryFind.text('可报名 · 余 4 席'), findsOneWidget);
    await tester.tap(favorite);
    await tester.pump();
    await tester.tap(primary);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<AndroidButton>(primary).loading, isTrue);
    expect(tester.getSize(primary), initial);
    await Evidence.save(tester, key, 'm2-button-wait');
    await tester.tap(primary);
    await tester.pump();
    await tester.tap(find.byKey(const Key('stop-booking')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(GalleryFind.text('可报名 · 余 4 席'), findsOneWidget);
    expect(tester.widget<Div>(find.byKey(const Key('favorite-label'))).child, '已收藏');
    await tester.tap(primary);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(GalleryFind.text('已报名 · 余 3 席'), findsOneWidget);
    await tester.tap(find.byKey(const Key('text-option')));
    await tester.pumpAndSettle();
    final colors = tester.widgetList<AndroidButton>(find.byType(AndroidButton)).where((v) => v.child == '错误');
    expect(colors.single.variant, ComponentVariant.text);
    expect(tester.widget<AndroidButton>(primary).variant, ComponentVariant.outline);
    await tester.tap(primary);
    await tester.pumpAndSettle();
    expect(GalleryFind.text('可报名 · 余 4 席'), findsOneWidget);
  });

  testWidgets('波纹对照：两颗固定版本，第三颗跟随顶栏，点击展示对应的扩展写法', (tester) async {
    await Evidence.mount(tester, GalleryApp(initialPage: Exhibit.named('button')), const .new(1280, 960));
    Finder button(String label) => find.byWidgetPredicate((w) => w is Div && w.child == label);
    expect(button('跟随 · M2'), findsOneWidget);
    await tester.tap(find.byKey(const .new('version')));
    await tester.pumpAndSettle();
    for (final (label, usage) in [
      ('M2 · 纯色', '.withRipple(version: .m2)'),
      ('M3 · 颗粒', '.withRipple(version: .m3)'),
      ('跟随 · M3', '.withRipple()'),
    ]) {
      final option = button(label);
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      expect(GalleryFind.text(usage), findsOneWidget);
    }
  });

  testWidgets('RTL 大字窄屏：确认途中离开不残留计时器', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('button'), initialDark: true, initialRtl: true),
      const Size(320, 760),
      scale: 1.5,
    );
    await tester.tap(primary);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(GalleryFind.text('正在确认名额…'), findsOneWidget);
    expect(find.byKey(const Key('stop-booking')).hitTestable(), findsOneWidget);
    await Evidence.save(tester, key, 'm2-button-wait-large');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });
}
