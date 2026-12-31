import 'dart:ui' show ImageByteFormat;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/render/render.dart' show RenderDivTestAccess;
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show BoxShadow;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final box = find.byType(Div);

  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Stack(alignment: Alignment.topLeft, children: [child]),
  );

  testWidgets('切换装饰单位只换算边框、轮廓和阴影，保留布局和圆角', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    final rect = Rect.fromLTWH(0, 0, 40, 24);
    final radius = Radius.circular(4);
    final outline = Outline(outlineWidth: 4, outlineOffset: 2);
    final child = CustomPaint(size: Size.infinite);
    for (final enabled in [null, true, false]) {
      await tester.pumpWidget(
        host(
          Div(
            style: Style(
              options: StyleOptions(physicalPixels: enabled),
              width: rect.width,
              height: rect.height,
              padding: EdgeInsets.all(2),
              borderRadius: BorderRadius.all(radius),
              border: Border.all(borderWidth: 2),
              outline: outline,
              boxShadow: [flutter.BoxShadow(offset: Offset(4, 6), spreadRadius: -2)],
            ),
            child: child,
          ),
        ),
      );
      final unit = enabled == true ? .5 : 1.0;
      RRect shape(double delta) => RRect.fromRectAndRadius(rect.inflate(delta), Radius.circular(4 + delta));
      final outlineRadius = outline.extrudeRadius(
        BorderRadius.all(radius),
        resolvedWidth: 4 * unit,
        resolvedOffset: 2 * unit,
      );
      expect(
        box,
        paints
          ..rrect(rrect: shape(-2 * unit).shift(Offset(4, 6) * unit))
          ..rrect(rrect: shape(-unit), strokeWidth: 2 * unit)
          ..rrect(rrect: outlineRadius.toRRect(rect.inflate(4 * unit)), strokeWidth: 4 * unit),
      );
      expect(tester.getRect(find.byWidget(child)), rect.deflate(2));
    }
  });

  testWidgets('相邻直角盒可只关闭自身抗锯齿，切换时不改布局或命中边界', (tester) async {
    final key = GlobalKey();
    const childKey = ValueKey('硬边背景');
    final child = find.byKey(childKey);
    const black = Color(0xff000000);
    Widget tree(bool? smooth) => host(
      RepaintBoundary(
        key: key,
        child: SizedBox(
          width: 35,
          height: 12,
          child: Stack(
            children: [
              for (var index = 0; index < 4; index++)
                Positioned(
                  left: .25 + 8 * index,
                  top: 0,
                  child: Div(
                    key: index == 0 ? childKey : null,
                    style: .new(
                      width: 6,
                      height: 12,
                      options: index == 3 ? null : .new(isAntiAlias: smooth),
                      bgColor: index == 0 || index == 3 ? black : null,
                      border: switch (index) {
                        1 => const .all(),
                        2 => const .only(borderLeft: .new()),
                        _ => null,
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    int? layouts;
    for (final smooth in [null, false, true, false]) {
      await tester.pumpWidget(tree(smooth));
      final render = tester.renderObject<RenderDiv>(child);
      layouts ??= render.debugLayoutCount;
      expect(render.debugLayoutCount, layouts);
      expect(tester.getRect(child), const Rect.fromLTWH(.25, 0, 6, 12));
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final alphas = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final data = (await image.toByteData(format: .rawRgba))!;
          return [for (var x = 0; x <= 24; x += 8) data.getUint8((6 * image.width + x) * 4 + 3)];
        } finally {
          image.dispose();
        }
      });
      expect(alphas!.take(3), everyElement(smooth == false ? equals(255) : inExclusiveRange(0, 255)));
      expect(alphas.last, inExclusiveRange(0, 255));
    }
  });

  testWidgets('同一 const 样式在重绘边界内跟随设备像素比变化', (tester) async {
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    final tree = host(
      RepaintBoundary(
        key: key,
        child: const Div(
          style: Style(
            width: 40,
            height: 24,
            options: StyleOptions(physicalPixels: true),
            bgColor: Color(0xffffffff),
            border: Border.only(borderLeft: BorderSide(borderWidth: 2)),
          ),
        ),
      ),
    );
    await tester.pumpWidget(tree);
    for (final ratio in [1.0, 2.0, 1.25]) {
      tester.view.devicePixelRatio = ratio;
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final pixels = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: ratio);
        try {
          final data = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
          return [for (var x = 0; x < 3; x++) data.getUint8((image.width * 8 + x) * 4)];
        } finally {
          image.dispose();
        }
      });
      expect(pixels, [0, 0, 255], reason: 'DPR = $ratio');
    }
  });
}
