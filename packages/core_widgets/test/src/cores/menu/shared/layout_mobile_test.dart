import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_scene.dart';

void main() {
  const phones = TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS});
  const style = MenuStyle(style: Style(width: 168));
  const items = [
    MenuItem(title: '打开'),
    MenuItem(
      title: '打开方式',
      submenuStyle: MenuStyle(style: Style(width: 210)),
      children: [
        MenuItem(title: '预览'),
        MenuItem(
          title: '更多应用',
          submenuStyle: MenuStyle(style: Style(width: 156)),
          children: [
            MenuItem(title: '浏览器'),
            MenuItem(
              title: '设计工具',
              submenuStyle: MenuStyle(style: Style(width: 198)),
              children: [
                MenuItem(title: 'Figma'),
                MenuItem(title: 'Sketch'),
              ],
            ),
          ],
        ),
      ],
    ),
  ];

  for (final direction in TextDirection.values) {
    testWidgets('左右分档边界两侧与临界点：${direction.name} 不改变物理缩放锚点', (tester) async {
      final scene = MenuScene(tester, const Size(418, 700), dpr: 2);
      await scene.mount(direction: direction, items: items, style: style);
      // 可用水平区间 [28, 376]，168 宽面板的左边可以移动 180，两条分界线是 88 和 148。
      for (final (x, fixed, childLeft) in const [
        (87.5, Alignment.topLeft, 87.5),
        (88.0, Alignment.topCenter, 67.0),
        (148.0, Alignment.topCenter, 127.0),
        (148.5, Alignment.topRight, 106.5),
      ]) {
        await scene.open(Offset(x, 60));
        final before = scene.line('打开');
        await scene.tap('打开方式', 2);
        final after = scene.line('打开');
        expect(after.width, closeTo(151.2, .01));
        expect(fixed.withinRect(after), offsetMoreOrLessEquals(fixed.withinRect(before), epsilon: .01), reason: 'x=$x');
        expect(scene.panel(1).left, closeTo(childLeft, .01), reason: 'x=$x');
        expect(scene.panel(1).width, closeTo(210, .01));
        await scene.reset();
      }
    }, variant: phones);
  }

  for (final (direction, x, edge) in const [
    (TextDirection.ltr, 28.0, Alignment.topLeft),
    (TextDirection.rtl, 376.0, Alignment.topRight),
  ]) {
    testWidgets('底部四级菜单 ${direction.name}：不同宽度、首帧原位、向上避让并逐层复原', (tester) async {
      final scene = MenuScene(tester, const Size(418, 700));
      const viewport = Rect.fromLTRB(28, 34, 376, 652);
      await scene.mount(direction: direction, items: items, style: style);
      await scene.open(Offset(x, 652));
      const path = ['打开方式', '更多应用', '设计工具'];
      const widths = [210.0, 156.0, 198.0];
      final originals = <Rect>[];
      for (var i = 0; i < path.length; i++) {
        final title = path[i];
        final before = scene.line(title);
        originals.add(before);
        final oldLabel = tester.element(scene.label(title));
        await tester.tap(scene.label(title));
        await tester.pump();
        scene.expectRect(scene.panel(i + 1), before, '$title 首帧不应跳位');
        await tester.pump(const Duration(milliseconds: 100));
        scene.expectInside(viewport);
        await tester.pumpAndSettle();
        expect(tester.element(scene.label(title)), same(oldLabel));
        final child = scene.panel(i + 1);
        expect(child.width, closeTo(widths[i], .01));
        expect(edge.withinRect(child).dx, closeTo(x, .01));
        expect(child.bottom, closeTo(viewport.bottom, .01));
        expect(child.top, lessThan(before.top));
        expect(scene.line(title).top, closeTo(child.top, .01));
        scene.expectInside(viewport);
      }
      expect(scene.label('Sketch').hitTestable(), findsOneWidget);
      for (var i = path.length - 1; i >= 0; i--) {
        await scene.tap(path[i], i + 1);
        scene.expectRect(scene.line(path[i]), originals[i], '返回后 ${path[i]} 没有复原');
      }
    }, variant: phones);
  }

  testWidgets('窄视口和键盘：超宽超高子菜单保留安全区、固定首行、末项可滚入', (tester) async {
    final scene = MenuScene(tester, const Size(264, 360));
    await scene.mount(
      direction: TextDirection.rtl,
      style: style,
      items: [
        const MenuItem(title: '打开'),
        MenuItem(
          title: '更多',
          submenuStyle: const MenuStyle(style: Style(width: 320)),
          children: [for (var i = 0; i < 25; i++) MenuItem(title: '选项 $i')],
        ),
      ],
    );
    await scene.open(const Offset(28, 300));
    await scene.tap('更多', 2);
    final full = scene.panel(1);
    scene.expectRect(full, const Rect.fromLTRB(28, 34, 222, 312), '面板最大范围');
    tester.view.viewInsets = const FakeViewPadding(bottom: 112);
    await tester.pumpAndSettle();
    const reduced = Rect.fromLTRB(28, 34, 222, 232);
    scene.expectInside(reduced);
    scene.expectRect(scene.panel(1), reduced, '键盘出现');
    final pinned = scene.line('更多');
    await tester.drag(find.byType(Scroll).last, const Offset(0, -1400));
    await tester.pumpAndSettle();
    expect(scene.label('选项 24').hitTestable(), findsOneWidget);
    scene.expectRect(scene.line('更多'), pinned, '滚动时首行不能漂移');
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    scene.expectRect(scene.panel(1), full, '键盘消失');
    await scene.tap('更多', 1);
  }, variant: phones);
}
