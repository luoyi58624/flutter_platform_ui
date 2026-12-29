import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/examples/mobile_setting/index.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('设置列表：轻点同帧松手仍画出灰色，滑行续拖不点亮，低速点击只触发一次', (tester) async {
    const frame = ValueKey('screen');
    final scroll = GlobalKey<ScrollState>();
    final taps = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: MediaQuery(
          data: const .new(size: .new(360, 480)),
          child: Center(
            child: SizedBox(
              width: 360,
              height: 480,
              child: RepaintBoundary(
                key: frame,
                child: Scroll(
                  key: scroll,
                  physics: .clamp,
                  scrollbar: const NoScrollbar(),
                  children: [
                    MobileSettingGroup([
                      for (var i = 0; i < 40; i++) MobileSettingTile(title: '设置 $i', onTap: () => taps.add(i)),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final viewport = tester.getRect(find.byKey(frame));
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(frame));

    // 取当前可见行中央，避开左侧文字、右侧箭头和分割线。读合成后的颜色而非目标样式。
    (int, Offset) visibleRow() {
      final items = find.byType(MobileSettingTile);
      for (var i = 0; i < 40; i++) {
        final center = tester.getCenter(items.at(i));
        if (viewport.deflate(30).contains(center)) return (i, center);
      }
      throw StateError('没有可见设置行');
    }

    Future<int> gray(Offset point) async {
      final local = point - viewport.topLeft;
      final pixel = await tester.runAsync(() async {
        final image = await boundary.toImage();
        try {
          final data = (await image.toByteData(format: .rawRgba))!;
          final index = (image.width * local.dy.floor() + local.dx.floor()) * 4;
          return data.getUint8(index);
        } finally {
          image.dispose();
        }
      });
      return pixel!;
    }

    for (final gesture in ['轻点', '滑行后续拖', '滑行后轻点']) {
      if (gesture != '轻点') {
        scroll.currentState!.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.fling(find.byKey(frame), const .new(0, -120), 2000);
        await tester.pump();
        await tester.pump(const .new(milliseconds: 620));
        expect(scroll.currentState!.velocity, inExclusiveRange(0, 240));
      }
      final (i, center) = visibleRow();
      expect(await gray(center), 255);
      taps.clear();
      final finger = await tester.startGesture(center);
      if (gesture != '轻点') {
        await tester.pump(const .new(milliseconds: 120));
        await tester.pump(const .new(milliseconds: 32));
        expect(await gray(center), 255);
      }
      if (gesture == '滑行后续拖') {
        await finger.moveBy(const .new(0, -60));
        await finger.moveBy(const .new(0, -40));
        await finger.up();
        await tester.pumpAndSettle();
        expect(taps, isEmpty);
        continue;
      }
      await finger.up();
      expect(taps, [i]);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 65));
      expect(await gray(center), inInclusiveRange(224, 234), reason: gesture);
      await tester.pumpAndSettle();
      expect(await gray(center), 255);
    }
  });
}
