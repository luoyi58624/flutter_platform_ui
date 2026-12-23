import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:base_ui/src/cores/div/render/box_painter.dart' show ViewBoxPainter;
import 'package:base_ui/base_ui.dart' show ElBorderAlign, ElBorderStyle, ElOutline;
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _timeout = Timeout(Duration(seconds: 1));
const _width = 96;
const _height = 48;

Future<Uint8List> _pixels(WidgetTester tester, ElOutline outline, {BorderRadius? radius}) async {
  final recorder = ui.PictureRecorder();
  ViewBoxPainter.paintOutline(
    ui.Canvas(recorder),
    outerRect: const Rect.fromLTWH(12, 12, 72, 24),
    outline: outline,
    borderRadius: radius,
  );
  final picture = recorder.endRecording();
  try {
    return (await tester.runAsync(() async {
      final image = await picture.toImage(_width, _height);
      try {
        final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    }))!;
  } finally {
    picture.dispose();
  }
}

int _alpha(Uint8List pixels, int x, int y) => pixels[(y * _width + x) * 4 + 3];

int _longestRun(List<int> values) {
  var current = 0;
  var longest = 0;
  for (final value in values) {
    current = value > 0 ? current + 1 : 0;
    if (current > longest) longest = current;
  }
  return longest;
}

void main() {
  test('轮廓样式默认实线，副本与离散插值保留线型契约', () {
    const solid = ElOutline(outlineWidth: 2);
    const dotted = ElOutline(outlineWidth: 2, outlineStyle: ElBorderStyle.dotted);
    expect(solid.outlineStyle, ElBorderStyle.solid);
    expect(solid.copyWith(outlineStyle: ElBorderStyle.dotted), dotted);
    expect({solid, dotted, dotted.copyWith()}, hasLength(2));
    expect(dotted.toString(), contains('outlineStyle: ElBorderStyle.dotted'));
    expect(ElOutline.lerp(solid, dotted, .49)!.outlineStyle, ElBorderStyle.solid);
    expect(ElOutline.lerp(solid, dotted, .5)!.outlineStyle, ElBorderStyle.dotted);
    expect(ElOutline.lerp(null, dotted, .25)!.outlineStyle, ElBorderStyle.dotted);
    expect(ElOutline.lerp(dotted, null, .75)!.outlineStyle, ElBorderStyle.dotted);
  }, timeout: _timeout);

  testWidgets('点线与虚线具有真实像素间隔，实线连续且 none 不绘制', (tester) async {
    final rows = <ElBorderStyle, List<int>>{};
    for (final style in ElBorderStyle.values) {
      final pixels = await _pixels(tester, ElOutline(outlineWidth: 2, outlineStyle: style));
      rows[style] = [for (var x = 20; x < 76; x++) _alpha(pixels, x, 11)];
      if (style == ElBorderStyle.none) {
        expect([for (var i = 3; i < pixels.length; i += 4) pixels[i]], everyElement(0));
      }
    }
    expect(rows[ElBorderStyle.solid], everyElement(greaterThan(200)));
    for (final style in [ElBorderStyle.dotted, ElBorderStyle.dashed]) {
      expect(rows[style], contains(0), reason: '$style 必须留出空隙');
      expect(rows[style]!.any((alpha) => alpha > 0), isTrue);
    }
    expect(_longestRun(rows[ElBorderStyle.dashed]!), greaterThan(_longestRun(rows[ElBorderStyle.dotted]!)));
  }, timeout: _timeout);

  testWidgets('点线保留渐变、内侧对齐、负偏移与圆角几何', (tester) async {
    final pixels = await _pixels(
      tester,
      const ElOutline(
        outlineWidth: 2,
        outlineStyle: ElBorderStyle.dotted,
        outlineOffset: -2,
        align: ElBorderAlign.inside,
        gradient: LinearGradient(
          colors: [Color(0xffff0000), Color(0xff0000ff)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      radius: BorderRadius.circular(8),
    );
    final painted = <(int, int)>[];
    var leftRed = 0, leftBlue = 0, rightRed = 0, rightBlue = 0;
    for (var y = 0; y < _height; y++) {
      for (var x = 0; x < _width; x++) {
        if (_alpha(pixels, x, y) == 0) continue;
        painted.add((x, y));
        final index = (y * _width + x) * 4;
        if (x < _width ~/ 2) {
          leftRed += pixels[index];
          leftBlue += pixels[index + 2];
        } else {
          rightRed += pixels[index];
          rightBlue += pixels[index + 2];
        }
      }
    }
    expect(painted, isNotEmpty);
    expect(painted.every((point) => point.$1 >= 14 && point.$1 < 82 && point.$2 >= 14 && point.$2 < 34), isTrue);
    expect(_alpha(pixels, 14, 14), 0, reason: '圆角保留空出的顶角');
    expect(leftRed, greaterThan(leftBlue));
    expect(rightBlue, greaterThan(rightRed));
  }, timeout: _timeout);
}
