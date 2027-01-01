import 'package:android_ui/src/core.dart';
import 'package:flutter/physics.dart' show SpringSimulation;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final origin = GlobalKey();
  final panel = SizedBox.expand(key: ValueKey('panel'));
  final sheet = find.byKey(ValueKey('panel'));

  Future<BuildContext> mount(WidgetTester tester, {Style? style}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, 720);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: style,
          child: SizedBox.expand(key: origin),
        ),
      ),
    );
    return origin.currentContext!;
  }

  testWidgets('原版弹簧逐帧位置一致，正文在过渡期间不重复构建或重绘', (tester) async {
    final context = await mount(tester);
    final spring = SpringDescription.withDampingRatio(mass: 2, stiffness: 600);
    final reference = SpringSimulation(spring, 0, 1.01, 1);
    for (final edge in AxisDirection.values) {
      final side = edge.isHorizontal;
      final reverse = edge == .left || edge == .up;
      final length = side ? 304.0 : 190.0;
      final origin = reverse ? 0.0 : (side ? 360 : 720) - length;
      var builds = 0, paints = 0;
      final marker = ValueKey(edge);
      final result = Drawer.show<void>(
        context,
        placement: edge,
        style: side ? null : Style(height: length),
        child: Builder(
          builder: (_) {
            builds++;
            return CustomPaint(key: marker, size: Size(100, 80), painter: _PaintCounter(() => paints++));
          },
        ),
      );
      double distance() {
        final p = tester.getTopLeft(find.byKey(marker));
        return ((side ? p.dx : p.dy) - origin) * (reverse ? -1 : 1);
      }

      await tester.pump();
      expect(distance(), closeTo(length, .01));
      await tester.pump(Duration(milliseconds: 16));
      final first = (builds, paints);
      expect(paints, greaterThan(0));
      for (var frame = 2; frame <= 14; frame++) {
        await tester.pump(Duration(milliseconds: 16));
        expect(distance(), closeTo(length * (1 - reference.x(frame * .016)), .01));
      }
      expect((builds, paints), first);
      await tester.pumpAndSettle();
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      await result;
    }
  });

  testWidgets('四边尺寸和投影来自当前设计，切回基础 Drawer 不携带 Android 默认值', (tester) async {
    final context = await mount(tester);
    for (final edge in AxisDirection.values) {
      final result = Drawer.show<int>(context, placement: edge, child: panel);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(sheet);
      expect(bounds, switch (edge) {
        .left => Rect.fromLTWH(0, 0, 304, 720),
        .right => Rect.fromLTWH(56, 0, 304, 720),
        .up => Rect.fromLTWH(0, 0, 360, 648),
        .down => Rect.fromLTWH(0, 72, 360, 648),
      });
      final surface = find.ancestor(of: sheet, matching: find.byType(Div)).first;
      expect(tester.widget<Div>(surface).style!.boxShadow, AndroidShadow.drawer);
      Navigator.of(context).pop(42);
      await tester.pumpAndSettle();
      expect(await result, 42);
    }
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = const .new();
    final result = Drawer.show<void>(context, placement: .left, child: panel);
    await tester.pumpAndSettle();
    final surface = find.ancestor(of: sheet, matching: find.byType(Div)).first;
    expect(tester.widget<Div>(surface).style!.boxShadow, isNull);
    expect(tester.getSize(sheet).width, 360);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });

  testWidgets('局部主题跨路由保留，半透明面板传递合成底色，零海拔明确清除投影', (tester) async {
    final context = await mount(
      tester,
      style: .new(vars: {Tokens.drawer: Style(bgColor: .new(0xff123456))}),
    );
    final result = Drawer.show<void>(
      context,
      placement: .left,
      child: panel,
      style: .new(width: '50%', bgColor: .new(0x80000000), boxShadow: []),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(sheet).width, 180);
    final vars = Div.of(tester.element(sheet));
    final backdrop = Color.alphaBlend(const Color(0x99000000), const Color(0xfff5f5f5));
    expect(vars.currentBgColor, Color.alphaBlend(const Color(0x80000000), backdrop));
    final surface = tester.widget<Div>(find.ancestor(of: sheet, matching: find.byType(Div)).first);
    expect(surface.style!.boxShadow, isEmpty);
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });

  testWidgets('关闭门禁、遮罩与系统返回均由基础路由处理；显式 pop 仍能返回结果', (tester) async {
    final context = await mount(tester);
    final result = Drawer.show<String>(context, placement: .right, dismissible: false, child: panel);
    await tester.pumpAndSettle();
    await tester.tapAt(Offset(10, 10));
    await tester.binding.handlePopRoute();
    await tester.dragFrom(tester.getCenter(sheet), Offset(220, 0));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    Navigator.of(context).pop('ok');
    await tester.pumpAndSettle();
    expect(await result, 'ok');
    final cancel = Drawer.show<String>(context, placement: .left, child: panel);
    await tester.pumpAndSettle();
    await tester.tapAt(Offset(350, 10));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(await cancel, isNull);
  });

  testWidgets('双向连续模式把列表边界的剩余拖动交给面板，反向展开后还能继续滚动', (tester) async {
    final context = await mount(tester);
    final scroll = GlobalKey<ScrollState>();
    final result = Drawer.show<void>(
      context,
      placement: .down,
      nestedScrollMode: .continuous,
      style: .new(height: 300),
      child: KeyedSubtree(
        key: ValueKey('scroll'),
        child: Scroll(
          initialPixels: 50,
          key: scroll,
          primary: false,
          physics: .clamp,
          children: [SizedBox(width: double.infinity, height: 1200)],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final content = find.byKey(ValueKey('scroll'));
    final start = tester.getTopLeft(content);
    final drag = await tester.startGesture(Offset(120, 590));
    await drag.moveBy(Offset(0, 32));
    await tester.pump();
    await drag.moveBy(Offset(0, 130));
    await tester.pump();
    expect(scroll.currentState!.offset, 0);
    expect(tester.getTopLeft(content).dy, greaterThan(start.dy));
    await drag.moveBy(Offset(0, -150));
    await tester.pump();
    expect(scroll.currentState!.offset, greaterThan(0));
    await drag.up();
    await tester.pumpAndSettle();
    Navigator.of(context).pop();
    await tester.pumpAndSettle();
    await result;
  });
}

/// 只统计真实绘制，不把过渡节点的重建误当成正文重绘。
class _PaintCounter extends CustomPainter {
  _PaintCounter(this.onPaint);
  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_PaintCounter oldDelegate) => false;
}
