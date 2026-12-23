import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'selection_probe.dart';

/// 光标叠层实际绘制的一次 drawRRect：叠层坐标的圆角矩形与颜色。
typedef PaintedCaret = ({RRect rrect, Color color});

/// 编辑器的光标叠层；光标不再由正文行绘制，统一画在这里。
RenderCustomPaint caretLayer(EditorProbe probe) => probe.state.debugCaretLayer! as RenderCustomPaint;

/// 按当前状态重放一次叠层绘制，返回画出的光标；没有画光标时为空。
List<PaintedCaret> paintedCarets(EditorProbe probe) {
  final layer = caretLayer(probe);
  final canvas = TestRecordingCanvas();
  layer.painter!.paint(canvas, layer.size);
  return [
    for (final record in canvas.invocations)
      if (record.invocation.memberName == #drawRRect)
        (
          rrect: record.invocation.positionalArguments[0] as RRect,
          color: (record.invocation.positionalArguments[1] as Paint).color,
        ),
  ];
}

/// 唯一一次光标绘制；没有绘制时为 null。
PaintedCaret? paintedCaret(EditorProbe probe) => paintedCarets(probe).singleOrNull;

/// 把 [box] 本地坐标的矩形换到光标叠层坐标。
Rect rectInCaretLayer(EditorProbe probe, RenderBox box, Rect rect) {
  final layer = caretLayer(probe);
  return Rect.fromPoints(
    layer.globalToLocal(box.localToGlobal(rect.topLeft)),
    layer.globalToLocal(box.localToGlobal(rect.bottomRight)),
  );
}

/// 把全局矩形换到光标叠层坐标。
Rect globalRectInCaretLayer(EditorProbe probe, Rect rect) {
  final layer = caretLayer(probe);
  return Rect.fromPoints(layer.globalToLocal(rect.topLeft), layer.globalToLocal(rect.bottomRight));
}

/// 两个矩形在 [tolerance] 内相等。
Matcher rectCloseTo(Rect expected, {double tolerance = 0.01}) => predicate<Rect>(
  (rect) =>
      (rect.left - expected.left).abs() <= tolerance &&
      (rect.top - expected.top).abs() <= tolerance &&
      (rect.right - expected.right).abs() <= tolerance &&
      (rect.bottom - expected.bottom).abs() <= tolerance,
  '矩形接近 $expected',
);

/// 断言叠层恰好画了一个光标，位置为 [rect]（叠层坐标），可选断言颜色。
void expectCaretPainted(EditorProbe probe, Rect rect, {Color? color, String? reason}) {
  final carets = paintedCarets(probe);
  expect(carets, hasLength(1), reason: reason ?? '应当绘制一个光标');
  expect(carets.single.rrect.outerRect, rectCloseTo(rect), reason: reason);
  if (color != null) expect(carets.single.color.toARGB32(), color.toARGB32(), reason: reason);
}

/// 断言叠层没有绘制光标。
void expectNoCaretPainted(EditorProbe probe, {String? reason}) =>
    expect(paintedCarets(probe), isEmpty, reason: reason ?? '不应绘制光标');
