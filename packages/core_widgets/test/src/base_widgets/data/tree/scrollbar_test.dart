import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

class _DesktopScrollBehavior extends ScrollBehavior {
  const _DesktopScrollBehavior();

  @override
  TargetPlatform getPlatform(BuildContext context) => TargetPlatform.windows;
}

class _DesktopScrollbar extends Scrollbar {
  const _DesktopScrollbar();

  @override
  Widget build(BuildContext context, Widget child, ScrollableDetails details) =>
      ScrollConfiguration.of(context).buildScrollbar(context, child, details);
}

class _DesktopComponents extends Components {
  const _DesktopComponents();

  @override
  ScrollbarBuilder get scrollbarBuilder =>
      (_) => const _DesktopScrollbar();
}

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: ScrollConfiguration(
    behavior: const ScrollBehavior().copyWith(overscroll: false, scrollbars: false),
    child: TestFrame(child: TestBox(width: 240, height: 160, child: child)),
  ),
);

void main() {
  testWidgets('桌面两条滚动条固定在视口边缘且可以独立拖动', (tester) async {
    final controller = TreeController(
      items: List.generate(100, (i) => TreeItem(value: i, label: 'node $i')),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        ScrollConfiguration(
          behavior: const _DesktopScrollBehavior(),
          child: ComponentProvider(
            components: const _DesktopComponents(),
            child: Tree(controller: controller, builder: (_, _) => const TestBox(width: 700)),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.widgetList<CustomPaint>(find.byType(CustomPaint)).where((p) => p.foregroundPainter is ScrollbarPainter),
      hasLength(2),
    );
    final viewport = tester.getRect(find.byType(Tree));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(Offset(viewport.center.dx, viewport.bottom - 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final horizontal = _thumbRect(tester, controller.horizontalController.position)!;
    expect(horizontal.bottom, closeTo(viewport.bottom, 4));
    await mouse.moveTo(horizontal.center);
    await mouse.down(horizontal.center);
    await mouse.moveBy(const Offset(45, 0));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(controller.horizontalController.offset, greaterThan(0));
    expect(controller.verticalController.offset, 0);
    await mouse.moveTo(Offset(viewport.right - 5, viewport.center.dy));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final vertical = _thumbRect(tester, controller.verticalController.position)!;
    expect(vertical.right, closeTo(viewport.right, 4));
    await mouse.moveTo(vertical.center);
    await mouse.down(vertical.center);
    await mouse.moveBy(const Offset(0, 40));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.verticalController.offset, greaterThan(0));
    expect(_thumbRect(tester, controller.verticalController.position)!.right, closeTo(vertical.right, 0.01));
    await mouse.removePointer();
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}

/// 通过官方 Painter 的命中区域取得滑块矩形，按控制器关联所属滚动位置。
Rect? _thumbRect(WidgetTester tester, ScrollPosition position) {
  for (final element in find.byType(CustomPaint).evaluate()) {
    final paint = element.widget as CustomPaint;
    final painter = paint.foregroundPainter;
    if (painter is! ScrollbarPainter) continue;
    var owned = false;
    element.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      if (widget is RawScrollbar) {
        final controller = widget.controller ?? PrimaryScrollController.maybeOf(ancestor);
        owned = controller?.positions.any((candidate) => identical(candidate, position)) ?? false;
        return false;
      }
      return true;
    });
    final render = element.renderObject;
    if (!owned || render is! RenderBox || !render.hasSize) continue;
    final vertical = position.axis == Axis.vertical;
    final cross = (vertical ? render.size.width : render.size.height) - painter.crossAxisMargin - painter.thickness / 2;
    double? first;
    double? last;
    final extent = vertical ? render.size.height : render.size.width;
    // 直接查询官方命中区域，避免在测试里复制滑块长度和反向轴算法。
    for (var main = 0.5; main < extent; main += 1) {
      final point = vertical ? Offset(cross, main) : Offset(main, cross);
      if (!painter.hitTestOnlyThumbInteractive(point, PointerDeviceKind.mouse)) continue;
      first ??= main - 0.5;
      last = main + 0.5;
    }
    if (first == null || last == null) continue;
    final local = vertical
        ? Rect.fromLTWH(cross - painter.thickness / 2, first, painter.thickness, last - first)
        : Rect.fromLTWH(first, cross - painter.thickness / 2, last - first, painter.thickness);
    return local.shift(render.localToGlobal(Offset.zero));
  }
  return null;
}
