import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core_widgets/core_widgets.dart' show BorderAlign, BorderStyle, Outline;
import 'package:core_widgets/src/cores/div/render/box_painter.dart' show ViewBoxPainter;
import 'package:flutter/painting.dart' as flutter show LinearGradient;
import 'package:flutter/painting.dart' hide BorderStyle;
import 'package:flutter_test/flutter_test.dart';

const _timeout = Timeout(Duration(seconds: 1));
const _width = 96;
const _height = 48;

Future<Uint8List> _pixels(WidgetTester tester, Outline outline, {BorderRadius? radius}) async {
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
    const solid = Outline(outlineWidth: 2);
    const dotted = Outline(outlineWidth: 2, outlineStyle: BorderStyle.dotted);
    expect(solid.outlineStyle, BorderStyle.solid);
    expect(solid.copyWith(outlineStyle: BorderStyle.dotted), dotted);
    expect({solid, dotted, dotted.copyWith()}, hasLength(2));
    expect(dotted.toString(), contains('outlineStyle: BorderStyle.dotted'));
    expect(Outline.lerp(solid, dotted, .49)!.outlineStyle, BorderStyle.solid);
    expect(Outline.lerp(solid, dotted, .5)!.outlineStyle, BorderStyle.dotted);
    expect(Outline.lerp(null, dotted, .25)!.outlineStyle, BorderStyle.dotted);
    expect(Outline.lerp(dotted, null, .75)!.outlineStyle, BorderStyle.dotted);
  }, timeout: _timeout);

  testWidgets('点线与虚线具有真实像素间隔，实线连续且 none 不绘制', (tester) async {
    final rows = <BorderStyle, List<int>>{};
    for (final style in BorderStyle.values) {
      final pixels = await _pixels(tester, Outline(outlineWidth: 2, outlineStyle: style));
      rows[style] = [for (var x = 20; x < 76; x++) _alpha(pixels, x, 11)];
      if (style == BorderStyle.none) {
        expect([for (var i = 3; i < pixels.length; i += 4) pixels[i]], everyElement(0));
      }
    }
    expect(rows[BorderStyle.solid], everyElement(greaterThan(200)));
    for (final style in [BorderStyle.dotted, BorderStyle.dashed]) {
      expect(rows[style], contains(0), reason: '$style 必须留出空隙');
      expect(rows[style]!.any((alpha) => alpha > 0), isTrue);
    }
    expect(_longestRun(rows[BorderStyle.dashed]!), greaterThan(_longestRun(rows[BorderStyle.dotted]!)));
  }, timeout: _timeout);

  testWidgets('点线保留渐变、内侧对齐、负偏移与圆角几何', (tester) async {
    final pixels = await _pixels(
      tester,
      const Outline(
        outlineWidth: 2,
        outlineStyle: BorderStyle.dotted,
        outlineOffset: -2,
        align: BorderAlign.inside,
        gradient: flutter.LinearGradient(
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
