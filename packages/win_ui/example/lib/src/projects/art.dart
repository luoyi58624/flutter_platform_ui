import 'package:win_example/src/ui.dart';

/// Small vector glyphs, also usable on systems without a Windows icon font.
enum Kind {
  folder('文件夹', 0xffedaa26),
  text('文本文档', 0xff2678d4),
  table('工作表', 0xff148664),
  slide('演示文稿', 0xffd75931);

  const Kind(this.label, this.shade);
  final String label;
  final int shade;
  Widget glyph([double size = 20]) => CustomPaint(size: Size.square(size), painter: _FilePainter(this));
}

class _FilePainter extends CustomPainter {
  const _FilePainter(this.kind);
  final Kind kind;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    void box(double x, double y, double w, double h, int color, [double radius = 0]) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(radius)),
      Paint()..color = Color(color),
    );
    if (kind == Kind.folder) {
      box(1, 3, 10, 7, kind.shade, 1.5);
      box(1, 5, 22, 16, kind.shade, 1.5);
      box(3, 7, 18, 7, 0xfffff3d2);
      box(1, 9, 22, 12, 0xffffcf59, 1.2);
      box(2, 10, 20, 1, 0xffffe695);
      return;
    }
    box(4, 1, 16, 22, kind.shade, 1);
    box(5, 2, 14, 20, 0xfff8fcff);
    for (var i = 0; i < 4; i++) {
      box(7, 5 + 3.0 * i, 10, 1, kind.shade);
    }
    box(1, 11, 13, 10, kind.shade, 1);
    if (kind == Kind.table) {
      for (var i = 0; i < 2; i++) {
        for (var j = 0; j < 2; j++) {
          box(4 + 4.0 * i, 13 + 3.0 * j, 3, 2, 0xffffffff);
        }
      }
    } else if (kind == Kind.slide) {
      canvas.drawCircle(const Offset(7.5, 16), 3, Paint()..color = const Color(0xffffffff));
    } else {
      box(4, 14, 7, 1, 0xffffffff);
      box(4, 17, 5, 1, 0xffffffff);
    }
  }

  @override
  bool shouldRepaint(_FilePainter oldDelegate) => kind != oldDelegate.kind;
}
