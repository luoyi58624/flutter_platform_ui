part of 'index.dart';

/// 视觉厚度独立于拖动命中框，不用在端点每次移动时重建居中、限宽和装饰节点。
class const _Thumb(final Color tone, final bool vertical) extends CustomPainter {
  static const trackHeight = 2.0;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = size._thumbBounds(vertical);
    final paint = Paint()..color = tone;

    canvas.drawRRect(.fromRectAndRadius(bounds, .circular(4)), paint);
  }

  @override
  bool shouldRepaint(_Thumb old) => tone != old.tone || vertical != old.vertical;
}

/// Win32 的滑块游标有两套物理大小，轨道厚度则随 DPI 连续变化。
/// 游标由基础 Slider 定位，绘制不再按 value 自行换算（包括 RTL、步进和拖动预览）。
class _TrackBar extends CustomPainter {
  _TrackBar(this.dpr, this.vertical, this.dark, {this.thumb});

  final double dpr;
  final bool vertical, dark;
  final Color? thumb;

  static final _small = _pointer(11, 19, 5);
  static final _large = _pointer(15, 28, 6.75);

  static Path _pointer(double width, double height, double tip) => Path()
    ..lineTo(width, 0)
    ..lineTo(width, height - tip)
    ..lineTo(width - tip, height)
    ..lineTo(tip, height)
    ..lineTo(0, height - tip)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final large = dpr >= 1.5;
    final width = (vertical ? size.height : size.width) * dpr;
    final height = (vertical ? size.width : size.height) * dpr;
    // 系统在 150% 切换图元，此后不继续放大；过高的密度下不把顶部移出命中框。
    final origin = height / 2 - math.min(12 * dpr, large ? 21.5 : 15.5);
    canvas.save();
    final inset = (width - (large ? 15 : 11)) / 2;
    if (thumb != null) {
      // 任意预览值的中心不一定落在整像素。只修正游标的绘制坐标，不量化拖动或读屏值。
      final m = canvas.getTransform();
      if (m[0] > 0 && m[5] > 0 && m[1] == 0 && m[4] == 0) {
        final x = m[12] * dpr / m[0] + (vertical ? origin + 2 : inset);
        final y = m[13] * dpr / m[5] + (vertical ? inset : origin + 2);
        // 画布回读的矩阵可能把 132.5 写成 132.499996，半像素向同一边取整。
        const tolerance = 1e-4;
        if (x.isFinite && y.isFinite) {
          canvas.translate(((x + tolerance).round() - x) / dpr, ((y + tolerance).round() - y) / dpr);
        }
      }
    }
    if (vertical) {
      canvas.translate(0, size.height);
      canvas.rotate(-math.pi / 2);
    }
    canvas.scale(1 / dpr);
    final paint = Paint();
    if (thumb case final color?) {
      canvas.translate(inset, origin + 2);
      canvas.drawPath(large ? _large : _small, paint..color = color);
    } else {
      final end = large ? 11.0 : 8.0;
      final rail = Rect.fromLTWH(
        end,
        origin.round() + (large ? 12.0 : 8.0),
        width - end * 2,
        (4 * dpr).roundToDouble(),
      );
      if (!rail.isEmpty) {
        paint.isAntiAlias = false;
        canvas.drawRect(rail, paint..color = .new(dark ? 0xff656565 : 0xffd6d6d6));
        if (rail.shortestSide > 2) {
          canvas.drawRect(rail.deflate(1), paint..color = .new(dark ? 0xff414141 : 0xffe7eaea));
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrackBar old) =>
      dpr != old.dpr || vertical != old.vertical || dark != old.dark || thumb != old.thumb;
}
