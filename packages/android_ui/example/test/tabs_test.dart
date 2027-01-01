import 'package:android_ui/android_ui.dart';
import 'package:core_widgets/widgets.dart' show PageView;
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';
import 'package:m2_example/src/catalog.dart';

import 'support/evidence.dart';
import 'support/gallery_find.dart';

void main() {
  Evidence.enableShadows();
  final strip = find.byType(Tabs<String>);
  final body = find.byType(PageView);
  Finder tab(String name) => find.byWidgetPredicate((w) => w is Div && w.child == name);

  testWidgets('鼠标点击换台但不拖页，手指滑动时标题跟手，切换外观保留频道与开关', (tester) async {
    final key = await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('tabs'), initialVersion: .m3),
      const .new(480, 900),
    );
    await tester.pumpAndSettle();
    Tabs<String> station() => tester.widget(strip);
    final controller = tester.widget<PageView>(body).controller!;
    expect(station().controller, same(controller));
    expect(controller.page, 2);
    final center = tester.getCenter(strip).dx;
    final forest = tab('自然之声');
    final cafe = tab('午后咖啡馆');
    expect(tester.getCenter(forest).dx, closeTo(center, .1));
    final mouse = await tester.startGesture(tester.getCenter(body), kind: .mouse);
    await mouse.moveBy(const .new(-30, 0));
    await mouse.moveBy(const .new(-140, 0));
    await tester.pump();
    expect(controller.page, 2);
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(body));
    await drag.moveBy(const .new(-30, 0));
    await tester.pump();
    await drag.moveBy(const .new(-140, 0));
    await tester.pump();
    expect(controller.page, inExclusiveRange(2, 2.5));
    expect(tester.getCenter(forest).dx, lessThan(center));
    expect(tester.getCenter(cafe).dx, greaterThan(center));
    await drag.moveBy(const .new(-120, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getCenter(cafe).dx, closeTo(center, .1));
    expect(GalleryFind.text('靠窗的位置'), findsOneWidget);
    await tester.tap(tab('海边'), kind: .mouse);
    await tester.pumpAndSettle();
    expect(controller.page, 4);
    expect(GalleryFind.text('潮起灯塔'), findsOneWidget);
    await Evidence.save(tester, key, 'm3-tabs');

    final switches = find.byType(Switch);
    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    await tester.tap(switches.last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const .new('version')));
    await tester.pumpAndSettle();
    expect(station().centerActive, isFalse);
    expect((station().style!.vars![Tokens.tabs] as AndroidTabsThemeData).showArrows, isFalse);
    expect(station().controller, same(controller));
    expect(controller.page, 4);
    expect(tester.widget<Div>(tab('海边')).selected, isTrue);
    await Evidence.save(tester, key, 'm2-tabs');
    final before = tester.getCenter(tab('海边')).dx;
    await tester.drag(strip, const .new(-126, 0), kind: .mouse);
    await tester.pumpAndSettle();
    expect(tester.getCenter(tab('海边')).dx, closeTo(before, .1));
    expect(controller.page, 4);
    await tester.sendEventToBinding(
      PointerScrollEvent(position: tester.getCenter(strip), scrollDelta: const .new(60, 0)),
    );
    await tester.pumpAndSettle();
    final wheeled = tester.getCenter(tab('海边')).dx;
    expect(wheeled, lessThan(before));
    await tester.trackpadFling(strip, const .new(90, 0), 800);
    await tester.pumpAndSettle();
    final trackpad = tester.getCenter(tab('海边')).dx;
    expect(trackpad, greaterThan(wheeled));
    await tester.drag(strip, const .new(-126, 0));
    await tester.pumpAndSettle();
    expect(tester.getCenter(tab('海边')).dx, lessThan(trackpad));
    expect(controller.page, 4);
  });

  testWidgets('窄屏大字号 RTL 反向拖动页面，箭头翻动标题时保留频道', (tester) async {
    await Evidence.mount(
      tester,
      GalleryApp(initialPage: Exhibit.named('tabs'), initialDark: true, initialRtl: true),
      const .new(320, 760),
      scale: 1.5,
    );
    await tester.pumpAndSettle();
    final controller = tester.widget<PageView>(body).controller!;
    await tester.drag(body, const .new(200, 0));
    await tester.pumpAndSettle();
    expect(controller.page, 3);
    final cafe = tab('午后咖啡馆');
    expect(tester.getCenter(cafe).dx, closeTo(tester.getCenter(strip).dx, .1));
    await tester.tap(
      find.descendant(of: strip, matching: find.byType(IconButton)).last,
      kind: .mouse,
    );
    await tester.pumpAndSettle();
    expect(tester.getCenter(cafe).dx, greaterThan(tester.getCenter(strip).dx));
    expect(controller.page, 3);
    expect(tester.takeException(), isNull);
  });
}
