import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' as flutter show TextPainter, TextStyle;

/// 覆盖正文的平铺水印，正文继续响应指针操作。
class Watermark extends StatelessWidget {
  /// 在 [child] 上方重复绘制 [content]，不改变正文布局。
  const Watermark({
    super.key,
    required this.child,
    this.content,
    this.fontSize = 16,
    this.fontWeight = FontWeight.normal,
    this.fontFamily,
    this.color = const Color(0x26000000),
    this.rotate = -22,
    this.gap = const Offset(100, 100),
    this.offset,
    this.style,
  });

  /// 水印下方的正文。
  final Widget child;

  /// 水印文案，单行传 String，多行传 `List<String>`
  final Object? content;

  /// 水印字号。
  final double fontSize;

  /// 水印字重。
  final FontWeight fontWeight;

  /// 水印字体。
  final String? fontFamily;

  /// 水印文字颜色。
  final Color color;

  /// 顺时针旋转角度，单位为度。
  final double rotate;

  /// 相邻水印的水平 / 垂直间距
  final Offset gap;

  /// 整体偏移，缺省取 [gap] 的一半
  final Offset? offset;

  /// 包含正文和水印的外层样式。
  final Style? style;

  @override
  Widget build(BuildContext context) {
    final text = switch (content) {
      null => '',
      List lines => lines.join('\n'),
      final value => value.toString(),
    };
    return Div(
      style: style,
      child: CustomPaint(
        foregroundPainter: text.isEmpty
            ? null
            : _WatermarkPainter(
                text: text,
                textStyle: flutter.TextStyle(
                  fontSize: fontSize,
                  fontWeight: fontWeight,
                  fontFamily: fontFamily,
                  color: color,
                ),
                textDirection: Directionality.maybeOf(context) ?? .ltr,
                rotate: rotate,
                gap: gap,
                offset: offset ?? gap / 2,
              ),
        child: child,
      ),
    );
  }
}

class _WatermarkPainter extends CustomPainter {
  _WatermarkPainter({
    required this.text,
    required this.textStyle,
    required this.textDirection,
    required this.rotate,
    required this.gap,
    required this.offset,
  });

  final String text;
  final flutter.TextStyle textStyle;
  final TextDirection textDirection;
  final double rotate;
  final Offset gap;
  final Offset offset;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = flutter.TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: textDirection,
      textAlign: .center,
    )..layout();

    final stepX = painter.width + gap.dx;
    final stepY = painter.height + gap.dy;
    if (!stepX.isFinite || !stepY.isFinite || stepX <= 0 || stepY <= 0) {
      painter.dispose();
      return;
    }

    final radians = rotate * math.pi / 180;
    // 旋转后单块会越界，两侧各多铺一圈保证边角不留白
    for (var y = -stepY; y < size.height + stepY; y += stepY) {
      for (var x = -stepX; x < size.width + stepX; x += stepX) {
        canvas.save();
        // 绕自身中心旋转，再把中心挪到网格点
        canvas.translate(x + offset.dx + painter.width / 2, y + offset.dy + painter.height / 2);
        canvas.rotate(radians);
        painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
        canvas.restore();
      }
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_WatermarkPainter oldDelegate) =>
      text != oldDelegate.text ||
      textStyle != oldDelegate.textStyle ||
      textDirection != oldDelegate.textDirection ||
      rotate != oldDelegate.rotate ||
      gap != oldDelegate.gap ||
      offset != oldDelegate.offset;
}
