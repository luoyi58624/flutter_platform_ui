import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/render/box_painter.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show LinearGradient;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

const _box = Rect.fromLTWH(10, 20, 100, 60);
const _color = Color(0xff3366ff);

/// 记录真正交给 Canvas 的几何，避免只检查声明参数。
List<(Object, Paint)> _draws(Outline outline, {BorderRadius? radius}) {
  final canvas = TestRecordingCanvas();
  DivBoxPainter.paintOutline(canvas, outerRect: _box, outline: outline, borderRadius: radius);
  return [
    for (final call in canvas.invocations)
      if ({#drawRect, #drawRRect}.contains(call.invocation.memberName))
        (call.invocation.positionalArguments[0] as Object, call.invocation.positionalArguments[1] as Paint),
  ];
}

void main() {
  for (final (align, distance) in [(BorderAlign.inside, -2.0), (BorderAlign.center, 0.0), (BorderAlign.outside, 2.0)]) {
    for (final offset in [0.0, 3.0, -2.0]) {
      test('四像素轮廓的中心线位置：$align offset=$offset', () {
        final draws = _draws(Outline(outlineWidth: 4, outlineColor: _color, outlineOffset: offset, align: align));
        expect(draws, hasLength(1));
        expect(draws.single.$1, _box.inflate(distance + offset));
        expect(draws.single.$2.strokeWidth, 4);
        expect(draws.single.$2.style, PaintingStyle.stroke);
        expect(draws.single.$2.color.toARGB32(), _color.toARGB32());
      });
    }

    test('圆角跟随轮廓中心线，向内收缩不产生负半径：$align', () {
      final draws = _draws(Outline(outlineWidth: 4, align: align), radius: BorderRadius.circular(12));
      final shape = draws.single.$1 as RRect;
      expect(shape.outerRect, _box.inflate(distance));
      switch (align) {
        case BorderAlign.inside:
          expect(shape.tlRadiusX, 10);
          final thick = _draws(
            const Outline(outlineWidth: 40, align: BorderAlign.inside),
            radius: BorderRadius.circular(12),
          ).single.$1;
          expect(thick, _box.deflate(20), reason: '向内收缩超过圆角半径后退化为直角');
        case BorderAlign.center:
          expect(shape.tlRadiusX, 12);
        case BorderAlign.outside:
          // 向外默认保留已有的自适应圆角计算。
          expect(shape.tlRadiusX, closeTo(13.846153846, 1e-8));
      }
    });
  }

  test('默认向外，copyWith 和值比较保留扩散方式', () {
    const base = Outline(outlineWidth: 4);
    expect(base.align, BorderAlign.outside);
    final center = base.copyWith(align: BorderAlign.center);
    expect(center.copyWith(outlineWidth: 8).align, BorderAlign.center);
    expect(center, const Outline(outlineWidth: 4, align: BorderAlign.center));
    expect({base, center, center.copyWith()}, hasLength(2));
  });

  test('宽度与显隐插值保持扩散方式，切换方式按离散值过渡', () {
    const a = Outline(outlineWidth: 2, align: BorderAlign.center);
    const b = Outline(outlineWidth: 10, align: BorderAlign.center);
    expect(Outline.lerp(a, b, .5)!.outlineWidth, 6);
    for (final t in [0.0, .25, .75, 1.0]) {
      expect(Outline.lerp(null, b, t)!.align, BorderAlign.center);
      expect(Outline.lerp(b, null, t)!.align, BorderAlign.center);
    }
    const inside = Outline(outlineWidth: 10, align: BorderAlign.inside);
    expect(Outline.lerp(a, inside, .25)!.align, BorderAlign.center);
    expect(Outline.lerp(a, inside, .75)!.align, BorderAlign.inside);
  });

  test('无宽度与退化的内侧轮廓不绘制', () {
    for (final align in BorderAlign.values) {
      expect(_draws(Outline(outlineWidth: 0, align: align)), isEmpty);
    }
    expect(_draws(const Outline(outlineWidth: 80, align: BorderAlign.inside)), isEmpty);
  });

  test('渐变轮廓遵循同样的扩散位置', () {
    for (final (align, distance) in [
      (BorderAlign.inside, -2.0),
      (BorderAlign.center, 0.0),
      (BorderAlign.outside, 2.0),
    ]) {
      final draw = _draws(
        Outline(
          outlineWidth: 4,
          align: align,
          gradient: const flutter.LinearGradient(colors: [Color(0xffff0000), Color(0xff0000ff)]),
        ),
      ).single;
      expect(draw.$1, _box.inflate(distance));
      expect(draw.$2.shader, isNotNull);
    }
  });

  testWidgets('仅切换扩散方式即可更新绘制，尺寸与布局不变', (tester) async {
    const key = ValueKey('outline');
    for (final (align, distance) in [
      (BorderAlign.outside, 3.0),
      (BorderAlign.center, 0.0),
      (BorderAlign.inside, -3.0),
    ]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: Div(
              key: key,
              style: Style(width: 100, height: 60, outline: Outline(outlineWidth: 6, align: align)),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byKey(key)), const Size(100, 60));
      expect(find.byKey(key), paints..rect(rect: const Rect.fromLTWH(0, 0, 100, 60).inflate(distance), strokeWidth: 6));
    }
  });

  testWidgets('居中轮廓增宽时向两侧扩散，布局尺寸保持不变', (tester) async {
    const key = ValueKey('outline');
    Widget buildDiv(double width) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(
          key: key,
          style: Style(
            width: 100,
            height: 60,
            borderRadius: BorderRadius.circular(12),
            outline: Outline(outlineWidth: width, outlineColor: _color, align: BorderAlign.center),
            transition: const [Transition.field(TransitionField.outline, Duration(milliseconds: 200), Curves.linear)],
          ),
        ),
      ),
    );
    await tester.pumpWidget(buildDiv(2));
    await tester.pumpWidget(buildDiv(10));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byKey(key)), const Size(100, 60));
    expect(
      find.byKey(key),
      paints..rrect(
        rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 100, 60), const Radius.circular(12)),
        strokeWidth: 6,
        style: PaintingStyle.stroke,
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byKey(key)), const Size(100, 60));
    expect(find.byKey(key), paints..rrect(strokeWidth: 10));
  });
}
