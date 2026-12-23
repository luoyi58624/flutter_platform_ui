import 'package:flutter/rendering.dart' hide Border;
import 'package:flutter_test/flutter_test.dart';

import '../support/view_test_api.dart' hide BoxShadow;

/// 记录实际边框指令，保留原有几何断言使用的形状和画笔；传入 [dashCache] 时走缓存路径。

List<(Object, Paint)>? recordBorderPaints({
  required Rect rect,
  required Border border,
  required BorderRadius? borderRadius,
  DashPathCache? dashCache,
}) {
  final draws = _recordDraws(
    (canvas) => ViewBoxPainter.paintBorder(
      canvas,
      rect: rect,
      border: border,
      borderRadius: borderRadius,
      dashCache: dashCache,
    ),
  );
  return draws.isEmpty ? null : draws;
}

/// 记录内阴影的实际 Path，裁剪与保存顺序由绘制管线测试单独断言。
List<(Path, Paint)> recordInsetShadowPaints({required RRect outerRRect, required List<BoxShadow> shadows}) => [
  for (final (shape, paint) in _recordDraws(
    (canvas) => ViewBoxPainter.paintShadows(canvas, outerRRect: outerRRect, shadows: shadows, inset: true),
  ))
    (shape as Path, paint),
];

List<(Object, Paint)> _recordDraws(void Function(Canvas) paint) {
  final canvas = TestRecordingCanvas();
  paint(canvas);
  return [
    for (final call in canvas.invocations)
      if ({#drawRect, #drawRRect, #drawPath}.contains(call.invocation.memberName))
        (call.invocation.positionalArguments[0] as Object, call.invocation.positionalArguments[1] as Paint),
  ];
}
