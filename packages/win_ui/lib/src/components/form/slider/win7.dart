part of 'index.dart';

class const _AeroThumb(final Color tone, final bool vertical) extends CustomPainter {
  static const trackHeight = 4.0;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = size._thumbBounds(vertical);
    final paint = Paint()..color = tone;
    paint.shader = LinearGradient(
      angle: 90,
      colors: [Color.lerp(tone, const .new(0xffffffff), .52)!, tone],
    ).createShader(bounds);
    canvas.drawRRect(.fromRectAndRadius(bounds, .circular(1)), paint);
  }

  @override
  bool shouldRepaint(_AeroThumb old) => tone != old.tone || vertical != old.vertical;
}
