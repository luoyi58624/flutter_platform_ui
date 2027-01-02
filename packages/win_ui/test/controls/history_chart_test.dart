import 'dart:ui' as ui;

import 'package:core_widgets/cores.dart' show Div;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  final key = GlobalKey();
  Widget stage(
    List<double> values, {
    bool contrast = false,
    List<double>? second,
    bool tiny = false,
    bool monitor = false,
  }) => WinStage.build(
    MediaQuery(
      data: .new(highContrast: contrast),
      child: RepaintBoundary(
        key: key,
        child: SizedBox(
          height: tiny ? 1 : 61,
          child: WinHistoryChart(
            samples: values,
            secondary: second,
            divisions: monitor ? 10 : 0,
            darkGrid: monitor,
            color: monitor ? null : const .new(0xff0080c0),
            semanticLabel: 'CPU 使用率',
            phase: 3,
          ),
        ),
      ),
    ),
    width: tiny ? .5 : 121,
  );

  testWidgets('小数原点和跨屏缩放下，性能图四边和移动网格均为单物理像素', (t) async {
    const size = Size(240, 136);
    final samples = List<double>.filled(21, .nan);
    addTearDown(t.view.reset);
    for (final ratio in [1.0, 1.25, 1.5, 1.75, 2.0]) {
      t.view.physicalSize = size * ratio;
      t.view.devicePixelRatio = ratio;
      for (final phase in [4, 5]) {
        await t.pumpWidget(
          WinStage.build(
            RepaintBoundary(
              key: key,
              child: Div(
                style: const .new(height: 136, bgColor: .new(0xffffffff)),
                child: Padding(
                  padding: const .fromLTRB(13.3, 11.7, 10.45, 15.15),
                  child: WinHistoryChart(samples: samples, darkGrid: true, divisions: 5, phase: phase),
                ),
              ),
            ),
            width: size.width,
          ),
        );
        await t.pumpAndSettle();
        final image = await Pixels.read(t, key);
        final bounds = t.getRect(find.byType(WinHistoryChart));
        int px(double v) => (v * ratio + 1e-10).round();
        int rgb(int x, int y) => image.rgba.getUint32(4 * (y * image.width + x)) >> 8;
        void check(int start, int end, int Function(int) color, int count) {
          expect(color(start - 1), 0xffffff);
          expect(color(start), 0x888888);
          expect(color(end - 1), 0x888888);
          expect(color(end), 0xffffff);
          var lines = 0;
          for (var i = start + 1; i < end - 1; i++) {
            if (color(i) == 0) continue;
            expect(color(i), 0x006600);
            expect(color(i - 1), 0);
            expect(color(i + 1), 0);
            lines++;
          }
          expect(lines, count, reason: '${ratio}x phase=$phase');
        }

        final x = px(bounds.left), y = px(bounds.top);
        check(x, px(bounds.right), (i) => rgb(i, y + 5), phase == 4 ? 4 : 5);
        check(y, px(bounds.bottom), (i) => rgb(x + 5, i), 4);
      }
    }
  });

  testWidgets('图表断点不插值，面积停在采样边缘，换数据重绘且不留后台时钟', (t) async {
    await t.pumpWidget(stage([65, 65, double.nan, 85, 85]));
    await t.pumpAndSettle();
    final node = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await t.runAsync(() async {
      final image = await node.toImage();
      try {
        final color = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        int red(int x, int y) => color.getUint8((y * image.width + x) * 4);
        expect(red(8, 30), lessThan(255));
        expect(red(8, 8), 255);
        expect(red(60, 45), 255);
        expect(red(110, 17), lessThan(255));
        expect(red(0, 20), 0);
      } finally {
        image.dispose();
      }
    });
    await t.pumpWidget(stage([10, 25, 13, 20], second: [15, 7]));
    await t.pumpAndSettle();
    expect(t.getSemantics(find.byType(WinHistoryChart)).value, '20.0');
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('监视器用黑底、绿色面积和连续蓝线，高对比度切回系统色', (t) async {
    for (final contrast in [false, true]) {
      await t.pumpWidget(stage([35, 35], monitor: true, contrast: contrast, second: [75, 75]));
      await t.pumpAndSettle();
      final node = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await node.toImage();
        try {
          final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          int channel(int x, int y, int c) => data.getUint8((y * image.width + x) * 4 + c);
          expect(channel(8, 8, 0), contrast ? 255 : 0);
          if (!contrast) {
            for (var x = 4; x < 117; x++) {
              expect(channel(x, 15, 2), greaterThan(200));
            }
            expect(channel(8, 47, 1), greaterThan(70));
            expect(channel(8, 47, 0), 0);
          }
        } finally {
          image.dispose();
        }
      });
    }
  });

  testWidgets('隐藏网格或移动整格不重绘历史曲线，网格相位变化仍重绘', (t) async {
    final samples = List<double>.filled(21, 50);
    Future<CustomPainter> painter(int phase, {bool grid = true}) async {
      await t.pumpWidget(WinStage.build(WinHistoryChart(samples: samples, divisions: grid ? 5 : 0, phase: phase)));
      final plot = find.descendant(of: find.byType(WinHistoryChart), matching: find.byType(CustomPaint));
      return t.widget<CustomPaint>(plot).painter!;
    }

    final hidden = await painter(0, grid: false);
    expect((await painter(1, grid: false)).shouldRepaint(hidden), isFalse);
    final first = await painter(0);
    expect(first.shouldRepaint(hidden), isTrue);
    expect((await painter(4)).shouldRepaint(first), isFalse);
    expect((await painter(5)).shouldRepaint(first), isTrue);
  });

  testWidgets('空值、负载越界、单点与极小视口仍可绘制', (t) async {
    await t.pumpWidget(stage([]));
    await t.pumpWidget(stage([double.infinity], second: [21]));
    await t.pumpWidget(stage([-50, 250, 99, 42], contrast: true, second: [1, 9, double.nan, 31]));
    await t.pumpWidget(stage([25], tiny: true));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
