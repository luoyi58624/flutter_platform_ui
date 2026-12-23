import 'package:base_ui/base_ui.dart' show ElBorderAlign, ElOutline, ElStyle, ElTransition, ElTransitionField, ElView;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:base_ui/src/cores/div/render/box_painter.dart';

const _box = Rect.fromLTWH(10, 20, 100, 60);
const _color = Color(0xff3366ff);

/// 记录真正交给 Canvas 的几何，避免只检查声明参数。
List<(Object, Paint)> _draws(ElOutline outline, {BorderRadius? radius}) {
  final canvas = TestRecordingCanvas();
  ViewBoxPainter.paintOutline(canvas, outerRect: _box, outline: outline, borderRadius: radius);
  return [
    for (final call in canvas.invocations)
      if ({#drawRect, #drawRRect}.contains(call.invocation.memberName))
        (call.invocation.positionalArguments[0] as Object, call.invocation.positionalArguments[1] as Paint),
  ];
}

void main() {
  for (final (align, distance) in [
    (ElBorderAlign.inside, -2.0),
    (ElBorderAlign.center, 0.0),
    (ElBorderAlign.outside, 2.0),
  ]) {
    for (final offset in [0.0, 3.0, -2.0]) {
      test('四像素轮廓的中心线位置：$align offset=$offset', () {
        final draws = _draws(ElOutline(outlineWidth: 4, outlineColor: _color, outlineOffset: offset, align: align));
        expect(draws, hasLength(1));
        expect(draws.single.$1, _box.inflate(distance + offset));
        expect(draws.single.$2.strokeWidth, 4);
        expect(draws.single.$2.style, PaintingStyle.stroke);
        expect(draws.single.$2.color.toARGB32(), _color.toARGB32());
      });
    }

    test('圆角跟随轮廓中心线，向内收缩不产生负半径：$align', () {
      final draws = _draws(ElOutline(outlineWidth: 4, align: align), radius: BorderRadius.circular(12));
      final shape = draws.single.$1 as RRect;
      expect(shape.outerRect, _box.inflate(distance));
      switch (align) {
        case ElBorderAlign.inside:
          expect(shape.tlRadiusX, 10);
          final thick = _draws(
            const ElOutline(outlineWidth: 40, align: ElBorderAlign.inside),
            radius: BorderRadius.circular(12),
          ).single.$1;
          expect(thick, _box.deflate(20), reason: '向内收缩超过圆角半径后退化为直角');
        case ElBorderAlign.center:
          expect(shape.tlRadiusX, 12);
        case ElBorderAlign.outside:
          // 向外默认保留已有的自适应圆角计算。
          expect(shape.tlRadiusX, closeTo(13.846153846, 1e-8));
      }
    });
  }

  test('默认向外，copyWith 和值比较保留扩散方式', () {
    const base = ElOutline(outlineWidth: 4);
    expect(base.align, ElBorderAlign.outside);
    final center = base.copyWith(align: ElBorderAlign.center);
    expect(center.copyWith(outlineWidth: 8).align, ElBorderAlign.center);
    expect(center, const ElOutline(outlineWidth: 4, align: ElBorderAlign.center));
    expect({base, center, center.copyWith()}, hasLength(2));
  });

  test('宽度与显隐插值保持扩散方式，切换方式按离散值过渡', () {
    const a = ElOutline(outlineWidth: 2, align: ElBorderAlign.center);
    const b = ElOutline(outlineWidth: 10, align: ElBorderAlign.center);
    expect(ElOutline.lerp(a, b, .5)!.outlineWidth, 6);
    for (final t in [0.0, .25, .75, 1.0]) {
      expect(ElOutline.lerp(null, b, t)!.align, ElBorderAlign.center);
      expect(ElOutline.lerp(b, null, t)!.align, ElBorderAlign.center);
    }
    const inside = ElOutline(outlineWidth: 10, align: ElBorderAlign.inside);
    expect(ElOutline.lerp(a, inside, .25)!.align, ElBorderAlign.center);
    expect(ElOutline.lerp(a, inside, .75)!.align, ElBorderAlign.inside);
  });

  test('无宽度与退化的内侧轮廓不绘制', () {
    for (final align in ElBorderAlign.values) {
      expect(_draws(ElOutline(outlineWidth: 0, align: align)), isEmpty);
    }
    expect(_draws(const ElOutline(outlineWidth: 80, align: ElBorderAlign.inside)), isEmpty);
  });

  test('渐变轮廓遵循同样的扩散位置', () {
    for (final (align, distance) in [
      (ElBorderAlign.inside, -2.0),
      (ElBorderAlign.center, 0.0),
      (ElBorderAlign.outside, 2.0),
    ]) {
      final draw = _draws(
        ElOutline(
          outlineWidth: 4,
          align: align,
          gradient: const LinearGradient(colors: [Color(0xffff0000), Color(0xff0000ff)]),
        ),
      ).single;
      expect(draw.$1, _box.inflate(distance));
      expect(draw.$2.shader, isNotNull);
    }
  });

  testWidgets('仅切换扩散方式即可更新绘制，尺寸与布局不变', (tester) async {
    const key = ValueKey('outline');
    for (final (align, distance) in [
      (ElBorderAlign.outside, 3.0),
      (ElBorderAlign.center, 0.0),
      (ElBorderAlign.inside, -3.0),
    ]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ElView(
              key: key,
              style: ElStyle(width: 100, height: 60, outline: ElOutline(outlineWidth: 6, align: align)),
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
    Widget view(double width) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: ElView(
          key: key,
          style: ElStyle(
            width: 100,
            height: 60,
            borderRadius: BorderRadius.circular(12),
            outline: ElOutline(outlineWidth: width, outlineColor: _color, align: ElBorderAlign.center),
            transition: const [
              ElTransition.field(ElTransitionField.outline, Duration(milliseconds: 200), Curves.linear),
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(view(2));
    await tester.pumpWidget(view(10));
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
