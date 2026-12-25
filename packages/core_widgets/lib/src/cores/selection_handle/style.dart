import 'dart:math' as math;

import '../../../flutter_widgets.dart';

/// 句柄相对文字的物理方向。选区宿主负责按文本书写方向映射起点和终点。
enum SelectionHandleDirection {
  /// 左侧句柄。
  left,

  /// 选区折叠成光标时的居中句柄。
  center,

  /// 右侧句柄。
  right,
}

/// 句柄图形、尺寸和锚点。锚点是句柄局部坐标中与文本端点底部重合的位置，不含触摸热区。
typedef SelectionHandleSpec = ({Widget child, Size size, Offset anchor});

/// 选区和独立句柄共用的绘制与定位规则。
@immutable
abstract class SelectionHandleStyle {
  /// 供自定义句柄样式继承。
  const SelectionHandleStyle();

  /// Android 和 Fuchsia 的水滴形句柄。
  const factory SelectionHandleStyle.android() = _AndroidStyle;

  /// iOS 的圆点和竖杆；光标折叠时仍使用居中水滴。
  const factory SelectionHandleStyle.ios() = _IosStyle;

  /// 按方向、颜色和行高构建句柄。返回 null 可隐藏特定方向的句柄。
  SelectionHandleSpec? build(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  });
}

class _AndroidStyle extends SelectionHandleStyle {
  const _AndroidStyle();

  @override
  SelectionHandleSpec build(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) {
    const radius = 11.0;
    final (size, anchor) = switch (direction) {
      .left => (const Size.square(2 * radius), const Offset(2 * radius, 0)),
      .right => (const Size.square(2 * radius), Offset.zero),
      .center => (const Size(2 * radius, radius * (math.sqrt2 + 1)), const Offset(radius, 0)),
    };
    return (size: size, anchor: anchor, child: CustomPaint(size: size, painter: _DropPainter(color, direction)));
  }
}

class _IosStyle extends SelectionHandleStyle {
  const _IosStyle();

  @override
  SelectionHandleSpec build(
    BuildContext context, {
    required SelectionHandleDirection direction,
    required Color color,
    required double stemLength,
  }) {
    if (direction == .center) {
      return const _AndroidStyle().build(context, direction: direction, color: color, stemLength: stemLength);
    }
    // 圆点与杆重叠 1.5px，左侧圆点在文本上方，右侧在下方。
    final size = Size(12, stemLength + 10.5);
    final left = direction == .left;
    final anchor = Offset(size.width / 2, left ? size.height : stemLength);
    return (size: size, anchor: anchor, child: CustomPaint(size: size, painter: _StemPainter(color, left, stemLength)));
  }
}

class _DropPainter extends CustomPainter {
  const _DropPainter(this.color, this.direction);

  final Color color;
  final SelectionHandleDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final r = size.width / 2;
    canvas.save();
    if (direction == .center) {
      // 把左上角的尖端旋转到顶部中央，与光标底部对齐。
      canvas
        ..translate(r, r * math.sqrt2)
        ..rotate(math.pi / 4)
        ..translate(-r, -r);
    }
    canvas
      ..drawCircle(Offset(r, r), r, paint)
      ..drawRect(Rect.fromLTWH(direction == .left ? r : 0, 0, r, r), paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_DropPainter old) => color != old.color || direction != old.direction;
}

class _StemPainter extends CustomPainter {
  const _StemPainter(this.color, this.left, this.stem);

  final Color color;
  final bool left;
  final double stem;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final r = size.width / 2;
    final bottom = left ? size.height : stem;
    canvas
      ..drawRect(Rect.fromLTRB(r - 1, bottom - stem, r + 1, bottom), paint)
      ..drawCircle(Offset(r, left ? r : size.height - r), r, paint);
  }

  @override
  bool shouldRepaint(_StemPainter old) => color != old.color || left != old.left || stem != old.stem;
}
