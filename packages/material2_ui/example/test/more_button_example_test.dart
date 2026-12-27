import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';
import 'package:m2_example/src/examples/more_button.dart';
import 'package:material2_ui/material2_ui.dart';
import 'package:material_ui/material_ui.dart' as material;

import 'support/evidence.dart';

void main() {
  Evidence.enableShadows();
  // 常规测试也使用真实字宽，避免 Ahem 把 Material UI 撑成更宽的面板而漏测。
  setUpAll(() => Evidence.loadFonts(measureRoboto: true));
  final preview = find.byType(MoreButtonExample);
  final menu = find.byType(M2Menu);
  Finder check(bool checked) => find.descendant(
    of: menu,
    matching: find.byWidgetPredicate(
      (w) => w is Icon && w.child == (checked ? Icons.check_box : Icons.check_box_outline_blank),
    ),
  );
  Finder count(int n) => find.byWidgetPredicate((w) => w is Div && w.child == '点击次数：$n');

  Future<void> open(WidgetTester t) async {
    await t.tap(find.byType(M2MoreButton));
    await t.pumpAndSettle();
    expect(menu, findsOneWidget);
    expect(check(true), findsOneWidget);
    expect(check(false), findsOneWidget);
    expect(t.takeException(), isNull);
  }

  for (final dark in [false, true]) {
    testWidgets('顶栏更多菜单：切换真实的按钮实现，保留点击次数与选中位置（暗色：$dark）', (t) async {
      final key = await Evidence.mount(
        t,
        GalleryApp(initialPage: Exhibit.named('more_button'), initialDark: dark),
        const .new(1100, 840),
      );
      final rect = t.getRect(preview);
      final region = rect.topLeft & const .new(390, 240);
      final prefix = dark ? 'm2-more-dark' : 'm2-more';
      expect(rect.width, 390);
      expect(count(0), findsOneWidget);
      await open(t);
      final panel = t.getRect(menu);
      expect(panel, (rect.topLeft + const .new(190, 4)) & const .new(196, 112));
      expect(t.getCenter(check(true)), panel.topLeft + const .new(156, 32));
      expect(t.getCenter(check(false)), panel.topLeft + const .new(156, 80));
      await Evidence.save(t, key, prefix, region: region);
      if (!dark) await Evidence.save(t, key, 'm2-more-page');
      await t.tapAt(t.getCenter(check(false)));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(find.descendant(of: preview, matching: find.byType(M2Button)), findsNothing);
      await t.tap(find.widgetWithText(material.ElevatedButton, 'Elevated'));
      await t.pumpAndSettle();
      expect(count(1), findsOneWidget);
      await open(t);
      expect(t.getRect(menu), panel);
      expect(t.getCenter(check(true)), panel.topLeft + const .new(156, 80));
      expect(t.getCenter(check(false)), panel.topLeft + const .new(156, 32));
      if (!dark) await Evidence.save(t, key, 'm2-more-switched', region: region);
      await t.tapAt(t.getCenter(check(false)));
      await t.pumpAndSettle();
      expect(find.byType(material.ElevatedButton), findsNothing);
      expect(count(1), findsOneWidget);
      await t.tap(find.byWidgetPredicate((w) => w is M2Button && w.child == 'Elevated'));
      await t.pumpAndSettle();
      expect(count(2), findsOneWidget);
      expect(t.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(.android));
  }

  testWidgets('窄屏 RTL 1.5 倍字号：末端对齐，框在左侧，面板不越界', (t) async {
    final key = await Evidence.mount(
      t,
      GalleryApp(initialPage: Exhibit.named('more_button'), initialDark: true, initialRtl: true),
      const .new(320, 760),
      scale: 1.5,
    );
    await open(t);
    final box = t.getRect(menu);
    final example = t.getRect(preview);
    expect(box.left, example.left + 4);
    expect(box.right, example.right - 4);
    expect(t.getCenter(check(true)).dx, box.left + 40);
    expect(t.getCenter(check(false)).dx, box.left + 40);
    expect(box.height, greaterThanOrEqualTo(112));
    await Evidence.save(t, key, 'm2-more-large-rtl');
    await t.tapAt(t.getCenter(check(false)));
    await t.pumpAndSettle();
    expect(menu, findsNothing);
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(.android));
}
