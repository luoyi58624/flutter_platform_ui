import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/painting.dart' show BoxShadow;

import '../../official_widgets.dart';

import 'geometry.dart' show ElPopupGeometry;
import 'index.dart' show ElPopup;

/// 气泡面板：圆角面板与指向目标的箭头合成同一条轮廓后一次填充，衔接处没有拼接缝；阴影沿同一轮廓绘制。
///
/// 面板本身不再绘制背景与阴影，由气泡统一承担；未解算方位或不显示箭头时只画圆角面板。
class ElPopupBubble extends StatelessWidget {
  /// 箭头在交叉轴上与面板两端保持 inset，避免压到圆角。
  const ElPopupBubble({
    super.key,
    required this.color,
    required this.radius,
    this.arrow = true,
    this.arrowDirection,
    this.shadows = const [],
    this.size = 6,
    this.inset = 12,
    required this.child,
  });

  /// 填充色。
  final Color color;

  /// 面板圆角。
  final BorderRadius radius;

  /// 是否画指向目标的箭头。
  final bool arrow;

  /// 手动定位时指定箭头指向，箭头居中；省略时跟随弹窗实际位置。
  final AxisDirection? arrowDirection;

  /// 沿气泡轮廓绘制的阴影。
  final List<BoxShadow> shadows;

  /// 箭头最大高度，也是最大底边半宽。
  final double size;

  /// 箭头中心距面板两端的最小距离。
  final double inset;

  /// 面板内容。
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(
      arrow && arrowDirection == null ? ElPopup.watch(context)?.geometry : null,
      arrow ? arrowDirection : null,
      color,
      radius,
      shadows,
      size,
      inset,
      MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
    ),
    child: child,
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(
    this.geometry,
    this.arrowDirection,
    this.color,
    this.radius,
    this.shadows,
    this.extent,
    this.inset,
    this.devicePixelRatio,
  );

  final ElPopupGeometry? geometry;
  final AxisDirection? arrowDirection;
  final Color color;
  final BorderRadius radius;
  final List<BoxShadow> shadows;
  final double extent;
  final double inset;
  final double devicePixelRatio;

  Path _outline(Size size) {
    final panel = radius.toRRect(Offset.zero & size).scaleRadii();
    final body = Path()..addRRect(panel);
    final geometry = this.geometry;
    final side = arrowDirection == null ? geometry?.direction : flipAxisDirection(arrowDirection!);
    if (side == null || extent <= 0) return body;
    final vertical = axisDirectionToAxis(side) == Axis.vertical;
    final length = vertical ? size.width : size.height;
    final target = geometry == null
        ? length / 2
        : vertical
        ? geometry.arrowTarget.dx
        : geometry.arrowTarget.dy;
    final (startRadius, endRadius) = switch (side) {
      AxisDirection.up => (panel.blRadiusX, panel.brRadiusX),
      AxisDirection.down => (panel.tlRadiusX, panel.trRadiusX),
      AxisDirection.left => (panel.trRadiusY, panel.brRadiusY),
      AxisDirection.right => (panel.tlRadiusY, panel.blRadiusY),
    };
    final edgeEnd = length - endRadius;
    if (edgeEnd <= startRadius) return body;

    // 箭根落在直边上；贴近圆角时等比缩小，保持三角形比例和落点偏移。
    final minimumExtent = math.min(extent, (edgeEnd - startRadius) / 3);
    final preferred = length < inset * 2 ? length / 2 : target.clamp(inset, length - inset);
    final along = preferred.clamp(startRadius + minimumExtent, edgeEnd - minimumExtent);
    final arrowExtent = math.min(extent, math.min(along - startRadius, edgeEnd - along));
    // normal 指向目标，tangent 沿面板边缘。
    final (base, normal) = switch (side) {
      AxisDirection.up => (Offset(along, size.height), const Offset(0, 1)),
      AxisDirection.down => (Offset(along, 0), const Offset(0, -1)),
      AxisDirection.left => (Offset(size.width, along), const Offset(1, 0)),
      AxisDirection.right => (Offset(0, along), const Offset(-1, 0)),
    };
    final tangent = Offset(normal.dy, normal.dx) * arrowExtent;
    final tip = base + normal * arrowExtent;
    // 底边伸进面板内部，合并后只绘制一次背景；箭尖稍微收圆。
    final a = base + tangent - normal * arrowExtent, b = base - tangent - normal * arrowExtent;
    final left = base + tangent, right = base - tangent;
    final nearA = tip + (left - tip) * .25, nearB = tip + (right - tip) * .25;
    final arrow = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(left.dx, left.dy)
      ..lineTo(nearA.dx, nearA.dy)
      ..quadraticBezierTo(tip.dx, tip.dy, nearB.dx, nearB.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(b.dx, b.dy)
      ..close();
    return Path.combine(PathOperation.union, body, arrow);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outline = _outline(size);
    for (final shadow in shadows) {
      canvas.drawPath(outline.shift(shadow.offset), shadow.toPaint());
    }
    // 只柔化气泡的外轮廓，按物理像素控制羽化宽度。
    canvas.drawPath(
      outline,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, .75 / devicePixelRatio),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      geometry != oldDelegate.geometry ||
      arrowDirection != oldDelegate.arrowDirection ||
      color != oldDelegate.color ||
      radius != oldDelegate.radius ||
      !listEquals(shadows, oldDelegate.shadows) ||
      extent != oldDelegate.extent ||
      inset != oldDelegate.inset ||
      devicePixelRatio != oldDelegate.devicePixelRatio;
}
