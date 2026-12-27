import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

void main() {
  final key = GlobalKey();
  Widget stage(
    List<double> values, {
    bool contrast = false,
    List<double>? second,
    bool tiny = false,
    bool monitor = false,
  }) {
    return Directionality(
      textDirection: .ltr,
      child: MediaQuery(
        data: MediaQueryData(highContrast: contrast),
        child: ThemeModeProvider(
          data: const ThemeModeData(brightness: .light),
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: tiny ? .5 : 121,
                height: tiny ? 1 : 61,
                child: WinHistoryChart(
                  samples: values,
                  secondary: second,
                  showGrid: monitor,
                  darkGrid: monitor,
                  color: monitor ? null : const Color(0xff0080c0),
                  semanticLabel: 'CPU 使用率',
                  phase: 3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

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

  testWidgets('空值、负载越界、单点与极小视口仍可绘制', (t) async {
    await t.pumpWidget(stage([]));
    await t.pumpWidget(stage([double.infinity], second: [21]));
    await t.pumpWidget(stage([-50, 250, 99, 42], contrast: true, second: [1, 9, double.nan, 31]));
    await t.pumpWidget(stage([25], tiny: true));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
