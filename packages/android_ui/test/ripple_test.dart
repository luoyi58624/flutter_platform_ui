import 'dart:io';
import 'dart:ui' as ui;

import 'package:android_ui/android_ui.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget scene(AndroidVersion version, Widget child) {
    Components.instance = AndroidComponents(version: version);
    return Directionality(
      textDirection: .ltr,
      child: App(child: Center(child: child)),
    );
  }

  final patterned = find.byType(CustomPaint);
  final solid = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor != null && w.style?.animation != null);

  testWidgets('指定版本只改自己的波纹，切换注入不重建目标或替换已按下的波纹', (tester) async {
    const key = Key('target');
    final view = Div(
      key: key,
      style: const .new(width: 160, height: 64, color: .new(0xff645488)),
      event: Event(onTap: (_) {}),
    );
    final auto = view.withRipple();
    await tester.pumpWidget(scene(.m2, auto));
    final element = tester.element(find.byKey(key));
    final center = tester.getCenter(find.byKey(key));
    final a = await tester.startGesture(center, pointer: 1);
    await tester.pump();
    expect(solid, findsOneWidget);
    await tester.pumpWidget(scene(.m3, auto));
    expect(tester.element(find.byKey(key)), same(element));
    final b = await tester.startGesture(center, pointer: 2);
    await tester.pump();
    expect(solid, findsOneWidget);
    expect(patterned, findsOneWidget);
    await a.cancel();
    await tester.pump(const .new(milliseconds: 450));
    expect(solid, findsNothing);
    expect(patterned, findsOneWidget);
    await b.up();
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(.m3, view.withRipple(version: .m2)));
    await tester.tapAt(center);
    await tester.pump();
    expect(patterned, findsNothing);
    final animation = tester.widget<Div>(solid).style!.animation!.single;
    expect(animation.keyframes[100]!.opacity, .25);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('M3 长按停帧，取消后用 375ms 退出，卸载时释放所有触点', (tester) async {
    final target = Div(
      event: Event(onTap: (_) {}),
      style: const .new(width: 120, height: 56),
    );
    await tester.pumpWidget(scene(.m2, target.withRipple(version: .m3)));
    final center = tester.getCenter(find.byWidget(target));
    final press = await tester.startGesture(center);
    await tester.pump();
    await tester.pump(const .new(milliseconds: 450));
    await tester.pump(const .new(seconds: 2));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(patterned, findsOneWidget);
    await press.cancel();
    await tester.pump();
    await tester.pump(const .new(milliseconds: 374));
    expect(patterned, findsOneWidget);
    await tester.pump(const .new(milliseconds: 1));
    expect(patterned, findsNothing);
    final a = await tester.startGesture(center, pointer: 5);
    final b = await tester.startGesture(center, pointer: 6);
    await tester.pump();
    expect(patterned, findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
    await a.up();
    await b.cancel();
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  // 参考图由 Android 硬件 Canvas 运行 SDK 36.1 RippleShader 后经 PixelCopy 取得，
  // 不是 Flutter 的自生成基准。每行左侧是偏心触点，右侧是指定半径的中心触点。
  for (final dpr in [1.0, 2.0]) {
    testWidgets('M3 短按从入场到退场逐帧对照 Android 原生波纹（${dpr}x）', (tester) async {
      tester.view.devicePixelRatio = dpr;
      tester.view.physicalSize = const .new(640, 960);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      const key = Key('pair');
      Widget panel(bool left) => Div(
        event: Event(onTap: (_) {}),
        style: .new(
          bgColor: .new(left ? 0xff252038 : 0xffeadeff),
          color: .new(left ? 0xffeadfff : 0xff6750a4),
          width: 220 / dpr,
          height: 68 / dpr,
          clipBehavior: .hardEdge,
        ),
      ).withRipple(version: left ? null : .m3, opacity: left ? null : .20, radius: left ? null : 32 / dpr);
      await tester.pumpWidget(
        scene(
          .m3,
          RepaintBoundary(
            key: key,
            child: Row(mainAxisSize: .min, children: [panel(true), panel(false)]),
          ),
        ),
      );
      await tester.pump(const .new(milliseconds: 2048)); // 固定原生噪声时钟的起点。
      final layer = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final origin = tester.getTopLeft(find.byKey(key));
      final a = await tester.startGesture(origin + const Offset(32, 46) / dpr, pointer: 1);
      final b = await tester.startGesture(origin + const Offset(330, 34) / dpr, pointer: 2);
      await tester.pump();
      await a.up();
      await b.up();
      await tester.pump();
      final reference = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(File('test/fixtures/aosp_ripple.png').readAsBytesSync());
        final image = (await codec.getNextFrame()).image;
        final bytes = await image.toByteData();
        image.dispose();
        codec.dispose();
        return bytes!.buffer.asUint8List();
      });
      var ms = 0;
      const times = [20, 55, 80, 100, 125, 150, 200, 300, 450, 550, 690, 825];
      for (final (row, time) in times.indexed) {
        await tester.pump(.new(milliseconds: time - ms));
        ms = time;
        final frame = await tester.runAsync(() async {
          final image = await layer.toImage(pixelRatio: dpr);
          final bytes = await image.toByteData();
          image.dispose();
          return bytes!.buffer.asUint8List();
        });
        expect(frame, hasLength(440 * 68 * 4));
        var error = 0;
        for (var i = 0; i < frame!.length; i += 4) {
          for (var c = 0; c < 3; c++) {
            error += (frame[i + c] - reference![row * frame.length + i + c]).abs();
          }
        }
        // GPU 与软件光栅化在颗粒格点和圆周会有极少量差异，不能忽略整圈的误差。
        expect(error / (440 * 68 * 3), lessThan(.12), reason: '$time ms');
      }
      expect(patterned, findsNothing);
    });
  }
}
