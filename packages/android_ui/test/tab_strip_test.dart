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
                style: const .new(width: 300, bgColor: .new(0xffffffff)),
                child: bottom
                    ? AndroidBottomTabBar(
                        selectedIndex: 1,
                        onChanged: (_) {},
                        children: [for (final tab in tabs.take(3)) .new(label: tab.label, icon: null)],
                      )
                    : AndroidTabs<int>(tabs: tabs.take(3).toList(), value: 1),
              ),
            ),
            components: AndroidComponents(version: version),
          ),
        );
        final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        Future<(int, int)> pixels() async => (await tester.runAsync(() async {
          final image = await box.toImage();
          final bytes = (await image.toByteData())!;
          // 第二项左边界在 x=100。圆弧在中线越过边界，顶部不能画成方角。
          int sample(int y) => bytes.getUint32((image.width * y + 96) * 4);
          final pair = (sample(image.height ~/ 2), sample(1));
          image.dispose();
          return pair;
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
        child: AndroidTabs<int>(
          value: 3,
          tabs: [
            .new(value: 0, label: name),
            ...tabs.skip(1),
          ],
          equalWidth: false,
          centerActive: true,
          showArrows: true,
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
    testWidgets('${direction.name} 标题自然宽度支持居中和末端对齐，并允许替换或隐藏指示条', (tester) async {
      Rect? painted;
      Widget scene(AlignmentDirectional alignment, {bool show = true}) => AndroidTestHost.build(
        SizedBox(
          width: 420,
          child: AndroidTabs<int>(
            tabs: tabs.take(2).toList(),
            alignment: alignment,
            equalWidth: false,
            showIndicator: show,
            indicator: (_, rect) => painted = rect,
          ),
        ),
        direction: direction,
      );
      await tester.pumpWidget(scene(.center));
      await tester.pumpAndSettle();
      final strip = tester.getRect(find.byType(AndroidTabs<int>));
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
          child: AndroidTabs<int>(
            tabs: tabs,
            equalWidth: false,
            centerActive: true,
            showArrows: true,
            onChanged: changes.add,
          ),
        ),
        direction: direction,
      );
      final arrows = find.byType(AndroidIconButton);
      await tester.pumpWidget(scene(320));
      await tester.pumpAndSettle();
      expect(arrows, findsNWidgets(2));
      expect(tester.widget<AndroidIconButton>(arrows.first).disabled, isTrue);
      await tester.tap(row(1));
      await tester.pumpAndSettle();
      final center = tester.getCenter(find.byType(AndroidTabs<int>));
      expect(tester.getCenter(row(1)).dx, closeTo(center.dx, .1));
      for (var i = 0; i < 4 && !tester.widget<AndroidIconButton>(arrows.last).disabled; i++) {
        await tester.tap(arrows.last);
        await tester.pumpAndSettle();
      }
      expect(tester.widget<AndroidIconButton>(arrows.last).disabled, isTrue);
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
