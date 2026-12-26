part of 'index.dart';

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
