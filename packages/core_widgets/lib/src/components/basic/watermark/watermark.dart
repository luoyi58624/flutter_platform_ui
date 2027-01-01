import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

part 'style.dart';

/// 覆盖正文的平铺水印，正文继续响应指针操作。
///
/// 在 [child] 上方重复绘制 [content]，不改变正文布局。
class const Watermark({
  super.key,

  /// 水印下方的正文。
  required final Widget child,

  /// 水印文案，单行传 String，多行传 `List<String>`
  final Object? content,

  /// 水印字号。
  final double fontSize = _defaultFontSize,

  /// 水印字重。
  final FontWeight fontWeight = _defaultFontWeight,

  /// 水印字体。
  final String? fontFamily,

  /// 水印文字颜色。
  final Color color = _defaultColor,

  /// 顺时针旋转角度，单位为度。
  final double rotate = -22,

  /// 相邻水印的水平 / 垂直间距
  final Offset gap = const Offset(100, 100),

  /// 整体偏移，缺省取 [gap] 的一半
  final Offset? offset,

  /// 包含正文和水印的外层样式。
  final Style? style,
}) extends StatelessWidget {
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
                textStyle: _textStyle,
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

class _WatermarkPainter({
  required final String text,
  required final Style textStyle,
  required final TextDirection textDirection,
  required final double rotate,
  required final Offset gap,
  required final Offset offset,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: Style.toTextStyle(textStyle)),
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
