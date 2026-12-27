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

  testWidgets('反向条形只翻转填充位置，方向切换立即更新缓冲和完成量，加载动画从右侧起步', (tester) async {
    const samples = [(10, 8), (55, 8), (90, 8)];
    for (final reverse in [false, true]) {
      await tester.pumpWidget(
        host(
          Progress(
            value: 20,
            buffer: 60,
            fillEndOffset: 5,
            reverse: reverse,
            color: red,
            bufferColor: green,
            trackColor: blue,
            style: line,
          ),
        ),
      );
      final colors = [0xff0000ff, 0x00ff00ff, 0x0000ffff];
      expect(await pixels(tester, samples), reverse ? colors.reversed.toList() : colors);
    }
    await tester.pumpWidget(
      host(const Progress(reverse: true, motion: .bounce, color: red, trackColor: blue, style: line)),
    );
    expect(await pixels(tester, [(10, 8), (90, 8)]), [0x0000ffff, 0xff0000ff]);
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

  testWidgets('条形高度只约束画布，尾部读数能高于轨道，无界时保留内容', (tester) async {
    const label = ValueKey('readout');
    Widget progress({double? width}) => Progress(
      value: 40,
      color: red,
      style: Style(width: width, height: 4),
      contentBuilder: (_, _) => const SizedBox(key: label, width: 38, height: 26),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: .rtl,
        child: Center(child: progress(width: 150)),
      ),
    );
    expect(tester.getSize(find.byKey(label)), const Size(38, 26));
    expect(tester.getSize(canvas), const Size(100, 4));
    expect(tester.getCenter(canvas).dy, tester.getCenter(find.byKey(label)).dy);
    expect(tester.getRect(canvas).left - tester.getRect(find.byKey(label)).right, 12);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Row(children: [progress()]),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(label)), const Size(38, 26));
    expect(tester.getSize(canvas).width, 0);
  });

  testWidgets('受限圆环缩进父级，宽约束不把环形撑成椭圆', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .rtl,
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: const Progress.circle(value: 50, color: red, style: ring),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(canvas), const Size(24, 24));
    await tester.pumpWidget(
      Directionality(
        textDirection: .rtl,
        child: Column(
          crossAxisAlignment: .stretch,
          children: [const Progress.circle(value: 50, color: red, style: ring)],
        ),
      ),
    );
    expect(tester.getSize(canvas), const Size(100, 100));
    expect(tester.getRect(canvas).right, tester.getRect(find.byType(Column)).right);
  });

  testWidgets('减少动画时不确定进度保留可见图形，动态恢复动画和切换确定值不漏帧', (tester) async {
    Widget frame(bool reduce, {double? value}) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: host(Progress(value: value, color: red, trackColor: blue, style: line)),
    );
    await tester.pumpWidget(frame(true));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.binding.hasScheduledFrame, isFalse);
    final colors = await pixels(tester, [(10, 8), (50, 8), (90, 8)]);
    expect(colors, contains(0xff0000ff));
    expect(colors, contains(0x0000ffff));
    await tester.pumpWidget(frame(false));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(frame(true, value: 75));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(await pixels(tester, [(65, 8), (85, 8)]), [0xff0000ff, 0x0000ffff]);
  });

  testWidgets('窄卡片的长读数不能挤没轨道，有高度时允许读数另起一行', (tester) async {
    for (final direction in TextDirection.values) {
      for (final height in [40.0, null]) {
        final item = Progress(
          color: red,
          value: 50,
          style: const Style(height: 4),
          contentBuilder: (_, _) => const SizedBox(width: 80, height: 20),
        );
        final bar = SizedBox(width: 60, height: height, child: item);
        await tester.pumpWidget(
          Directionality(
            textDirection: direction,
            child: Center(
              child: height == null ? Column(mainAxisSize: .min, children: [bar]) : bar,
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(canvas).height, 4);
        expect(tester.getSize(canvas).width, height == null ? 60 : 20);
      }
    }
  });
}
