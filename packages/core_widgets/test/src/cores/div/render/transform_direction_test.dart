import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

void main() {
  for (final direction in TextDirection.values) {
    for (final styleOrigin in [true, false]) {
      for (final composited in [true, false]) {
        testWidgets('方向原点：$direction，styleOrigin=$styleOrigin，composited=$composited', (tester) async {
          final boundaryKey = GlobalKey();
          final divKey = GlobalKey();
          const red = Color(0xffff0000), blue = Color(0xff0000ff);
          const origin = AlignmentDirectional.topStart;
          await tester.pumpWidget(
            Directionality(
              textDirection: direction,
              child: TestFrame(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: TestBox(
                    width: 8,
                    height: 8,
                    child: Div(
                      style: Style(bgColor: blue),
                      child: TestInsets(
                        padding: const EdgeInsets.all(2),
                        child: Div(
                          key: divKey,
                          style: Style(
                            width: 4,
                            height: 4,
                            bgColor: red,
                            direction: direction,
                            transform: styleOrigin
                                ? const Transform.scale(0.5)
                                : const Transform.scale(0.5).alignment(origin),
                            transformOrigin: styleOrigin ? origin : null,
                            filter: composited ? const Filter() : null,
                          ),
                          child: const TestBox(width: 4, height: 4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final render = tester.renderObject<RenderDiv>(find.byKey(divKey));
          final rtl = direction == TextDirection.rtl;
          expect(render.hitTest(BoxHitTestResult(), position: const Offset(1, 1)), !rtl);
          expect(render.hitTest(BoxHitTestResult(), position: const Offset(3, 1)), rtl);
          final boundaryOrigin = tester.getTopLeft(find.byKey(boundaryKey));
          expect(render.firstChild!.localToGlobal(Offset.zero), boundaryOrigin + Offset(rtl ? 4 : 2, 2));
          await tester.runAsync(() async {
            final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundaryKey));
            final image = await boundary.toImage(pixelRatio: 1);
            try {
              final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
              Color pixel(int x) {
                final index = (3 * image.width + x) * 4;
                return Color.fromARGB(
                  bytes.getUint8(index + 3),
                  bytes.getUint8(index),
                  bytes.getUint8(index + 1),
                  bytes.getUint8(index + 2),
                );
              }

              expect(pixel(3), rtl ? blue : red);
              expect(pixel(5), rtl ? red : blue);
            } finally {
              image.dispose();
            }
          });
        });
      }
    }
  }
}
