import 'package:core_widgets/cores.dart' show Div, TouchActionScope;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  Widget host(Widget child, {bool rtl = false, bool reduce = false, CupertinoVersion version = .ios26}) {
    Components.instance = CupertinoComponents(version: version);
    return MediaQuery(
      data: .new(disableAnimations: reduce),
      child: Directionality(
        textDirection: rtl ? .rtl : .ltr,
        child: App(
          child: Center(child: SizedBox(width: 300, height: 240, child: child)),
        ),
      ),
    );
  }

  final strip = find.byType(TouchActionScope);
  final lens = find.byWidgetPredicate((w) => w is Div && w.style?.gradient != null && w.style?.backdropFilter != null);
  final control = find.byType(CupertinoPageControl);
  Finder label(String s) => find.byWidgetPredicate((w) => w is Div && w.child == s);

  testWidgets('长列表连续翻过半页时圆点窗口平移，不能在中线跳过一个点', (tester) async {
    final dot = find.descendant(of: control, matching: find.byKey(const ValueKey(20)));
    for (final rtl in [false, true]) {
      Widget app(double progress) => host(
        CupertinoPageControl(numberOfPages: 70, currentPage: progress.round(), progress: progress),
        rtl: rtl,
      );
      await tester.pumpWidget(app(20.49));
      final x = tester.getCenter(dot).dx;
      await tester.pumpWidget(app(20.51));
      expect((tester.getCenter(dot).dx - x) * (rtl ? 1 : -1), closeTo(.38, .01));
    }
  });

  testWidgets('按 PageStorage 恢复的实际页面和指示器首帧一致', (tester) async {
    final bucket = PageStorageBucket();
    Widget app(bool show) => host(
      PageStorage(
        bucket: bucket,
        child: show
            ? const CupertinoPageView(
                key: PageStorageKey('posters'),
                children: [
                  Div(child: 'One'),
                  Div(child: 'Two'),
                  Div(child: 'Three'),
                ],
              )
            : const SizedBox.shrink(),
      ),
      reduce: true,
    );
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(strip).translate(19, 0));
    await tester.pumpAndSettle();
    expect(label('Three'), findsOneWidget);
    await tester.pumpWidget(app(false));
    await tester.pumpWidget(app(true));
    await tester.pumpAndSettle();
    expect(label('Three'), findsOneWidget);
    expect(tester.widget<CupertinoPageControl>(control).currentPage, 2);
  });

  testWidgets('圆点从栏外滑选，长列表只布局一小段，取消与重复选择不通知', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      host(CupertinoPageControl(numberOfPages: 1000, currentPage: 500, onPageChanged: changes.add)),
    );
    await tester.pumpAndSettle();
    final center = tester.getCenter(strip);
    expect(tester.getSize(strip).width, 133);
    expect(find.descendant(of: control, matching: find.byType(Div)).evaluate().length, lessThan(16));
    await tester.tapAt(center);
    expect(changes, isEmpty);
    for (final dx in [14.0, 50.0]) {
      await tester.dragFrom(center, .new(dx, 0), kind: .mouse);
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
    }
    // 相邻圆点共用同一个点击区，手指短移仍能选到下一页。
    final finger = await tester.startGesture(center);
    await finger.moveBy(const .new(14, 0));
    await finger.up();
    await tester.pumpAndSettle();
    expect(changes, [501]);
    changes.clear();
    for (final cancel in [true, false]) {
      final drag = await tester.startGesture(center);
      await drag.moveTo(center.translate(114, -85));
      await tester.pumpAndSettle();
      expect(lens, findsOneWidget);
      expect(changes, isEmpty);
      if (cancel) {
        await drag.cancel();
      } else {
        await drag.up();
      }
      await tester.pumpAndSettle();
      expect(lens, findsNothing);
      expect(changes, cancel ? isEmpty : [506]);
    }
  });

  testWidgets('RTL 点击和键盘方向一致，读屏有边界提示和调节动作，零页与单页可隐藏', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final values = <int>[];
    Widget app(int count) => host(
      CupertinoPageControl(
        numberOfPages: count,
        focusNode: focus,
        semanticLabel: 'Images',
        pageLabel: (i, n) => '${i + 1} of $n',
        onPageChanged: values.add,
      ),
      rtl: true,
      version: .ios18,
    );
    await tester.pumpWidget(app(4));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(strip).translate(-28, 0), kind: .mouse);
    await tester.pumpAndSettle();
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    final item = tester.widget<Div>(
      find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == 'Images'),
    );
    final semantics = item.semantics!.properties;
    expect(semantics.value, '1 of 4');
    expect(semantics.onDecrease, isNull);
    semantics.onIncrease!();
    expect(values, [3, 1, 3, 1]);
    for (final n in [1, 0]) {
      await tester.pumpWidget(app(n));
      await tester.pumpAndSettle();
      expect(strip, findsNothing);
    }
  });

  testWidgets('按需分页，页面带动分数进度，圆点反向驱动；更换底板位置不丢页，外部控制器可复用', (tester) async {
    final driver = PageDriver(initialPage: 2);
    addTearDown(driver.dispose);
    final pages = <int>[];
    final builds = <int>{};
    Widget app({bool overlay = false, bool show = true, int count = 16}) => host(
      CupertinoPageView.builder(
        controller: driver,
        overlayPageControl: overlay,
        showPageControl: show,
        onPageChanged: pages.add,
        itemCount: count,
        itemBuilder: (_, i) {
          builds.add(i);
          return Center(child: Div(child: 'Page$i'));
        },
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(label('Page2'), findsOneWidget);
    expect(builds.length, lessThan(4));
    expect(driver.page, closeTo(2, .01));
    await tester.drag(label('Page2'), const .new(-220, 0), kind: .mouse);
    await tester.pumpAndSettle();
    expect(driver.page, closeTo(2, .01));
    final drag = await tester.startGesture(tester.getCenter(label('Page2')));
    await drag.moveBy(const .new(-28, 0));
    await drag.moveBy(const .new(-90, 0));
    await tester.pump(const .new(milliseconds: 16));
    expect(driver.page, inExclusiveRange(2, 3));
    expect(tester.widget<CupertinoPageControl>(control).progress, closeTo(driver.page!, .01));
    await drag.moveBy(const .new(-150, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(driver.page, closeTo(3, .01));
    final start = tester.getCenter(strip);
    final scrub = await tester.startGesture(start);
    await scrub.moveTo(start.translate(38, -84));
    await tester.pumpAndSettle();
    expect(driver.page, closeTo(3, .01));
    await scrub.up();
    await tester.pumpAndSettle();
    expect(driver.page, closeTo(5, .01));
    expect(pages.last, 5);
    await tester.pumpWidget(app(overlay: true));
    await tester.pumpAndSettle();
    expect(lens, findsOneWidget);
    expect(driver.page, closeTo(5, .01));
    await tester.pumpWidget(app(show: false));
    await tester.pumpAndSettle();
    expect(driver.page, closeTo(5, .01));
    await tester.pumpWidget(app(count: 2));
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoPageControl>(control).currentPage, 1);
    expect(driver.page, closeTo(1, .01));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(driver.attached, isFalse);
  });

  testWidgets('减少动画时立即翻页；页数缩减或为空不越界', (tester) async {
    Widget app(int n) => host(
      CupertinoPageView(
        children: [for (var i = 0; i < n; i++) Center(child: Div(child: 'P$i'))],
      ),
      reduce: true,
    );
    await tester.pumpWidget(app(3));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(strip).translate(19, 0));
    await tester.pump();
    expect(label('P2'), findsOneWidget);
    await tester.pumpWidget(app(1));
    await tester.pumpAndSettle();
    expect(label('P0'), findsOneWidget);
    expect(strip, findsNothing);
    await tester.pumpWidget(app(0));
    await tester.pumpAndSettle();
    expect(strip, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
