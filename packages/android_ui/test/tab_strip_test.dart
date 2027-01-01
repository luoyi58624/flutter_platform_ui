import 'dart:ui' show SemanticsRole;

import 'package:android_ui/android_ui.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

import 'support/host.dart';

void main() {
  Finder row(int id) => find.byWidgetPredicate(
    (w) => w is Div && w.child == 'Tab $id' && w.semantics?.properties.role == SemanticsRole.tab,
  );
  final tabs = [for (var i = 0; i < 7; i++) TabItem(value: i, label: 'Tab $i')];

  for (final version in AndroidVersion.values) {
    for (final bottom in [false, true]) {
      testWidgets('${version.name} ${bottom ? "底栏" : "标题栏"}：悬停与波纹同心同径，在相邻项边缘实测圆弧', (tester) async {
        final key = GlobalKey();
        await tester.pumpWidget(
          AndroidTestHost.build(
            RepaintBoundary(
              key: key,
              child: Div(
                style: const .new(width: 300, padding: .symmetric(vertical: 12), bgColor: .new(0xffffffff)),
                child: bottom
                    ? AndroidBottomTabBar(
                        selectedIndex: 1,
                        onChanged: (_) {},
                        children: [for (final tab in tabs.take(3)) .new(label: tab.label, icon: null)],
                      )
                    : Tabs<int>(tabs: tabs.take(3).toList(), value: 1),
              ),
            ),
            components: AndroidComponents(version: version),
          ),
        );
        final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        Future<(int, int, int, int)> pixels() async => (await tester.runAsync(() async {
          final image = await box.toImage();
          final bytes = (await image.toByteData())!;
          // 第二项左边界在 x=100。圆弧在中线越过边界，顶部不能画成方角。
          int sample(int x, int y) => bytes.getUint32((image.width * y + x) * 4);
          final values = (sample(96, image.height ~/ 2), sample(96, 13), sample(150, 6), sample(150, image.height - 6));
          image.dispose();
          return values;
        }))!;
        final before = await pixels();
        final mouse = await tester.createGesture(kind: .mouse);
        addTearDown(mouse.removePointer);
        final center = tester.getCenter(find.byKey(key));
        await mouse.addPointer(location: .zero);
        await mouse.moveTo(center);
        await tester.pumpAndSettle();
        final hover = await pixels();
        expect(hover.$1, isNot(before.$1));
        expect(hover.$2, before.$2);
        expect((hover.$3, hover.$4), (before.$3, before.$4), reason: '圆形悬停不能涂到栏外');
        final disk = find.byWidgetPredicate(
          (w) =>
              w is Div &&
              w.style?.width is double &&
              w.style!.width == w.style!.height &&
              w.style?.borderRadius != null &&
              w.style?.bgColor != null &&
              w.style?.animation == null,
        );
        final rect = tester.getRect(disk);
        expect(rect.center, center);
        await mouse.down(center);
        await tester.pump();
        await tester.pump(const .new(milliseconds: 450));
        final wave = find.byWidgetPredicate(
          (w) => version == .m3
              ? w is CustomPaint && w.painter != null
              : w is Div && w.style?.animation?.isNotEmpty == true && w.style?.bgColor != null,
        );
        expect(tester.getRect(wave), rect);
        final pressed = await pixels();
        expect(pressed.$1, isNot(hover.$1));
        expect(pressed.$2, before.$2);
        expect((pressed.$3, pressed.$4), (before.$3, before.$4), reason: '波纹不能盖住上下方的正文');
        await mouse.up();
        await mouse.moveTo(.zero);
        await tester.pumpAndSettle();
        expect(await pixels(), before);
      });
    }
  }

  testWidgets('自然宽度标题内容改变后重新对准选中项，首次布局之外也能适配', (tester) async {
    Widget scene(String name) => AndroidTestHost.build(
      SizedBox(
        width: 320,
        child: Tabs<int>(
          value: 3,
          tabs: [
            .new(value: 0, label: name),
            ...tabs.skip(1),
          ],
          equalWidth: false,
          centerActive: true,
          style: .new(vars: {Tokens.tabs: AndroidTabsThemeData(showArrows: true)}),
        ),
      ),
    );
    await tester.pumpWidget(scene('A'));
    await tester.pumpAndSettle();
    final center = tester.getCenter(row(3));
    await tester.pumpWidget(scene('A very long title'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(row(3)), center);
  });

  for (final direction in TextDirection.values) {
    testWidgets('${direction.name} 关闭居中与箭头，点到贴边项后能直接点下一项，再一路点回去', (tester) async {
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 270,
            child: Tabs<int>(tabs: tabs, tabStyle: const .new(maxWidth: 90)),
          ),
          direction: direction,
        ),
      );
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(Tabs<int>));
      Rect visible(int i) => viewport.intersect(tester.getRect(row(i)));
      expect(visible(3).isEmpty, isTrue);
      for (final i in [2, 3, 4, 5, 6, 4, 3, 2, 1, 0]) {
        expect(visible(i).width, greaterThanOrEqualTo(45), reason: '应能直接点击第 $i 项的可见部分');
        await tester.tapAt(visible(i).center, kind: .mouse);
        await tester.pumpAndSettle();
        expect(tester.widget<Div>(row(i)).selected, isTrue);
        expect(visible(i).width, closeTo(90, .01));
      }
    });

    testWidgets('${direction.name} 标题自然宽度支持居中和末端对齐，并允许替换或隐藏指示条', (tester) async {
      Rect? painted;
      Widget scene(AlignmentDirectional alignment, {bool show = true}) => AndroidTestHost.build(
        SizedBox(
          width: 420,
          child: Tabs<int>(
            tabs: tabs.take(2).toList(),
            alignment: alignment,
            equalWidth: false,
            style: .new(vars: {Tokens.tabs: AndroidTabsThemeData(showIndicator: show)}),
            indicator: (_, rect) => painted = rect,
          ),
        ),
        direction: direction,
      );
      await tester.pumpWidget(scene(.center));
      await tester.pumpAndSettle();
      final strip = tester.getRect(find.byType(Tabs<int>));
      expect(tester.getRect(row(0)).expandToInclude(tester.getRect(row(1))).center, strip.center);
      expect(painted?.size, tester.getSize(row(0)));
      painted = null;
      await tester.pumpWidget(scene(.centerEnd, show: false));
      await tester.tap(row(1));
      await tester.pumpAndSettle();
      final last = tester.getRect(row(1));
      if (direction == .rtl) {
        expect(last.left, strip.left);
      } else {
        expect(last.right, strip.right);
      }
      expect(painted, isNull);
      expect(tester.widget<Div>(row(1)).selected, isTrue);
    });

    testWidgets('${direction.name} 只在溢出时显示箭头；滚动不改选择，激活才居中，宽屏自动收回', (tester) async {
      final changes = <int?>[];
      Widget scene(double width) => AndroidTestHost.build(
        SizedBox(
          width: width,
          child: Tabs<int>(
            tabs: tabs,
            equalWidth: false,
            centerActive: true,
            style: .new(vars: {Tokens.tabs: AndroidTabsThemeData(showArrows: true)}),
            onChanged: changes.add,
          ),
        ),
        direction: direction,
      );
      final arrows = find.byType(IconButton);
      await tester.pumpWidget(scene(320));
      await tester.pumpAndSettle();
      expect(arrows, findsNWidgets(2));
      expect(tester.widget<IconButton>(arrows.first).disabled, isTrue);
      await tester.tap(row(1));
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.byType(Tabs<int>));
      expect(tester.getCenter(row(1)).dx, closeTo(center.dx, .1));
      for (var i = 0; i < 4 && !tester.widget<IconButton>(arrows.last).disabled; i++) {
        await tester.tap(arrows.last);
        await tester.pumpAndSettle();
      }
      expect(tester.widget<IconButton>(arrows.last).disabled, isTrue);
      expect(row(6).hitTestable(), findsOneWidget);
      expect(changes, [1]);
      await tester.tap(row(6));
      await tester.pumpAndSettle();
      expect(changes, [1, 6]);
      await tester.pumpWidget(scene(760));
      await tester.pumpAndSettle();
      expect(arrows, findsNothing);
      expect(tester.widget<Div>(row(6)).selected, isTrue);
      await tester.pumpWidget(scene(144));
      await tester.pumpAndSettle();
      expect(arrows, findsNothing);
      expect(row(6).hitTestable(), findsOneWidget);
    });
  }
}
