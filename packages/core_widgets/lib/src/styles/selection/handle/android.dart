part of 'index.dart';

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
