import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const boundary = ValueKey('progress');
  const line = Style(width: 100, height: 16);
  const ring = Style(width: 100, height: 100);
  const red = Color(0xffff0000), green = Color(0xff00ff00), blue = Color(0xff0000ff);
  final canvas = find.descendant(of: find.byType(Progress), matching: find.byType(CustomPaint));

  Widget host(Progress child) => Directionality(
    textDirection: .ltr,
    child: Center(
      child: RepaintBoundary(key: boundary, child: child),
    ),
  );

  // 读取实际画面，不向 painter 注入尺寸，否则画布缩成零也会通过测试。
  Future<List<int>?> pixels(WidgetTester tester, List<(int, int)> points) => tester.runAsync(() async {
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
    final image = await box.toImage();
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
      return [for (final (x, y) in points) data.getUint32((y * image.width + x) * 4)];
    } finally {
      image.dispose();
    }
  });

  testWidgets('条形画布占满轨道，完成、缓冲和剩余段各自使用指定颜色', (tester) async {
    await tester.pumpWidget(
      host(const Progress(value: 25, buffer: 60, color: red, bufferColor: green, trackColor: blue, style: line)),
    );
    expect(tester.getSize(canvas), const Size(100, 16));
    expect(await pixels(tester, [(10, 8), (40, 8), (90, 8)]), [0xff0000ff, 0x00ff00ff, 0x0000ffff]);
    await tester.pumpWidget(
      host(Progress(value: 25, color: red, style: line, contentBuilder: (_, _) => const SizedBox(width: 8))),
    );
    expect(tester.getSize(canvas), const Size(80, 16));
  });

  testWidgets('Row 没有提供宽度时不申请无限宽，显式指定宽度后撑满', (tester) async {
    Widget row(Style? style) => Directionality(
      textDirection: .ltr,
      child: Row(
        children: [Progress(value: 50, color: red, style: style)],
      ),
    );
    await tester.pumpWidget(row(null));
    expect(tester.getSize(canvas), const Size(0, 6));
    await tester.pumpWidget(row(line));
    expect(tester.getSize(canvas), const Size(100, 16));
  });

  testWidgets('条形和圆环的渐变不受纯色透明度影响', (tester) async {
    const gradient = LinearGradient(angle: 90, colors: [red, red]);
    const transparent = Color(0x00000000);
    await tester.pumpWidget(host(const Progress(value: 100, color: transparent, fillGradient: gradient, style: line)));
    expect(await pixels(tester, [(50, 8)]), [0xff0000ff]);
    await tester.pumpWidget(
      host(const Progress.circle(value: 100, color: transparent, fillGradient: gradient, strokeWidth: 12, style: ring)),
    );
    expect(tester.getSize(canvas), const Size.square(100));
    expect(await pixels(tester, [(94, 50)]), [0xff0000ff]);
  });

  testWidgets('不确定圆环逐帧通知绘制，切回确定值后停表并更新中央读数', (tester) async {
    late ProgressValue reading;
    Widget circle(double? value) => host(
      Progress.circle(
        color: red,
        value: value,
        max: 80,
        duration: Duration.zero,
        style: ring,
        contentBuilder: (_, data) {
          reading = data;
          return const SizedBox.square(dimension: 10);
        },
      ),
    );
    await tester.pumpWidget(circle(null));
    expect(reading.value, isNull);
    final painter = tester.widget<CustomPaint>(canvas).painter!;
    var frames = 0;
    void onPaint() => frames++;
    painter.addListener(onPaint);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    painter.removeListener(onPaint);
    expect(frames, greaterThanOrEqualTo(2));
    expect(tester.widget<CustomPaint>(canvas).painter, same(painter));

    await tester.pumpWidget(circle(20));
    expect(reading.value, 20);
    expect(reading.percentage, 25);
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
