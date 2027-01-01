import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show TextPainter;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

const _textStyle = Style(fontSize: 16, fontWeight: .normal, color: .new(0x26000000));

/// 覆盖正文的平铺水印，正文继续响应指针操作。
///
/// 在 [child] 上方重复绘制 [content]，不改变正文布局。
class const Watermark({
  super.key,

  /// 水印下方的正文。
  required final Widget child,

  /// 水印文案，单行传 String，多行传 `List<String>`
  final Object? content,

  /// 只设置水印文字，不改变正文的字体、颜色和布局。
  final Style? style,

  /// 顺时针旋转角度，单位为度。
  final double rotate = -22,

  /// 相邻水印的水平 / 垂直间距
  final Offset gap = const .new(100, 100),

  /// 整体偏移，缺省取 [gap] 的一半
  final Offset? offset,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final text = switch (content) {
      null => '',
      List lines => lines.join('\n'),
      final value => value.toString(),
    };
    final ink = _textStyle.merge(style).resolveEnvironment(context);
    return CustomPaint(
      foregroundPainter: text.isEmpty
          ? null
          : _WatermarkPainter((
              text: text,
              style: ink,
              direction: ink.direction ?? Directionality.maybeOf(context) ?? .ltr,
              angle: rotate * math.pi / 180,
              gap: gap,
              offset: offset ?? gap / 2,
            )),
      child: child,
    );
  }
}

/// 只比较实际绘制的数据；正文重建或等值的多行文案无需重绘。
class _WatermarkPainter(
  final ({String text, Style style, TextDirection direction, double angle, Offset gap, Offset offset}) data,
) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final (:text, :style, :direction, :angle, :gap, :offset) = data;
    final painter = TextPainter(
      text: TextSpan(text: text, style: Style.toTextStyle(style)),
      textDirection: direction,
      textAlign: .center,
    )..layout();

    final stepX = painter.width + gap.dx;
    final stepY = painter.height + gap.dy;
    if (!stepX.isFinite || !stepY.isFinite || stepX <= 0 || stepY <= 0) {
      painter.dispose();
      return;
    }

    // 旋转后单块会越界，两侧各多铺一圈保证边角不留白
    for (var y = -stepY; y < size.height + stepY; y += stepY) {
      for (var x = -stepX; x < size.width + stepX; x += stepX) {
        canvas.save();
        // 绕自身中心旋转，再把中心挪到网格点
        canvas.translate(x + offset.dx + painter.width / 2, y + offset.dy + painter.height / 2);
        canvas.rotate(angle);
        painter.paint(canvas, .new(-painter.width / 2, -painter.height / 2));
        canvas.restore();
      }
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_WatermarkPainter oldDelegate) => data != oldDelegate.data;
}
