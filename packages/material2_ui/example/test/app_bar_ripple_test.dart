import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show OffsetLayer, RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:m2_example/main.dart';

import 'support/evidence.dart';

void main() {
  setUpAll(Evidence.loadFonts);

  testWidgets('顶栏月亮按钮：鼠标按住时整圈扩散，松开换肤后不残留', (tester) async {
    final key = await Evidence.mount(tester, const GalleryApp(), const Size(1280, 880));
    final action = find.byKey(const Key('theme'));
    final center = tester.getCenter(action);
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

    // 直接采样合成后的颜色，不能靠波纹的布局尺寸证明它没有被内部 Stack 裁切。
    Future<List<int>> samples() async {
      final result = await tester.runAsync(() async {
        final bounds = Rect.fromCenter(center: center, width: 72, height: 64);
        final image = await (boundary.debugLayer! as OffsetLayer).toImage(bounds);
        try {
          final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          int red(int dx, int dy) => pixels.getUint8(((32 + dy) * image.width + 36 + dx) * 4);
          return [
            red(27, 0),
            red(-28, 0),
            red(0, 27),
            red(0, -28),
            red(19, 19),
            red(-20, 19),
            red(19, -20),
            red(-20, -20),
            red(26, 26),
            red(-27, 26),
            red(26, -27),
            red(-27, -27),
          ];
        } finally {
          image.dispose();
        }
      });
      return result!;
    }

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: center);
    await mouse.moveTo(center);
    await tester.pump(const Duration(milliseconds: 160));
    final idle = await samples();
    await mouse.down(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await Evidence.save(tester, key, 'm2-held', region: Rect.fromLTWH(boundary.size.width - 144, 0, 144, 68));
    final held = await samples();
    await mouse.up();
    await tester.pump();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    final released = await samples();
    expect(held.take(8), everyElement(lessThan(idle.first - 20)), reason: '同半径八个点都应在圆内：$held');
    expect(held.skip(8), orderedEquals(idle.skip(8)), reason: '圆外不着色');
    expect(released.first, lessThan(100), reason: '松开后切换为深色');
    expect(released.toSet(), hasLength(1), reason: '淡出后不应留有波纹');
  });
}
