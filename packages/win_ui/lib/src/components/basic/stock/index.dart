import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/style.dart' show LinearGradient;
import 'package:core_widgets/flutter_widgets.dart';

part 'folder_icons.dart';

/// 适合文件列表、树和经典工具栏的彩色图形。按钮操作和单色线框请用 WinIcon。
enum WinStockSymbol {
  folder,
  folderFull,
  desktop,
  objects3D,
  downloads,
  documents,
  pictures,
  music,
  videos,
  archive,
  drive,
  systemDrive,
  resourceMonitor,
  document,
  text,
  pdf,
  favorite,
  properties,
  run,
  copy,
  paste,
  moveTo,
  copyTo,
  remove,
  pin,
  unpin,
  information,
  question,
  warning,
  error,
}

/// 不依赖系统字体或平台 API 的小图标。无障碍名称默认由外层项目或命令提供。
class const WinStockIcon(final WinStockSymbol symbol, {super.key, final double size = 16, final String? semanticLabel})
    extends StatelessWidget {
  this : assert(size > 0 && size < double.infinity);

  @override
  Widget build(BuildContext context) {
    final icon = CustomPaint(size: Size.square(size), painter: _StockPainter(symbol));
    return semanticLabel == null
        ? icon
        : Div(
            semantics: .new(image: true, label: semanticLabel),
            child: icon,
          );
  }
}

class _StockPainter extends CustomPainter {
  const _StockPainter(this.symbol);
  final WinStockSymbol symbol;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = size.shortestSide / 32;
    canvas.translate((size.width - size.shortestSide) / 2, (size.height - size.shortestSide) / 2);
    canvas.scale(scale);
    final ink = _StockInk(canvas, size.shortestSide <= 20);
    switch (symbol) {
      case .folder || .folderFull || .archive:
        ink.folder(contents: symbol == .folderFull, zip: symbol == .archive);
      case .objects3D:
        ink.objects();
      case .desktop:
        ink.desktop();
      case .downloads || .documents || .pictures || .music || .videos:
        ink.library(symbol);
      case .drive || .systemDrive:
        ink.drive(system: symbol == .systemDrive);
      case .document || .text || .pdf || .properties:
        ink.document(symbol);
      case .copy || .paste || .copyTo || .moveTo:
        ink.clipboard(symbol);
      case .pin || .unpin:
        ink.pin(symbol == .unpin);
      case .remove:
        ink.remove();
      case .favorite:
        ink.star();
      case .run:
        ink.run();
      case .resourceMonitor:
        ink.meter();
      case .information || .question || .error || .warning:
        ink.message(symbol);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StockPainter oldDelegate) => symbol != oldDelegate.symbol;
}

/// 所有路径使用 32×32 坐标；16px 列表图形省去装饰线，并确保轮廓和高光不会缩成灰边。
class _StockInk {
  _StockInk(this.c, this.small);
  final Canvas c;
  final bool small;
  final _brush = Paint();
  final _pen = Paint()..style = PaintingStyle.stroke;

  Paint _paint(int color) => _brush
    ..shader = null
    ..color = Color(color);
  Paint _stroke(int color, double width) => _pen
    ..color = Color(color)
    ..strokeWidth = width;

  Paint _shade(Rect rect, int start, int end, {bool diagonal = false}) => _brush
    ..color = const Color(0xffffffff)
    ..shader = LinearGradient(angle: diagonal ? 135 : 180, colors: [.new(start), .new(end)]).createShader(rect);

  void _box(double x, double y, double w, double h, int color, [int? end]) {
    final r = Rect.fromLTWH(x, y, w, h);
    c.drawRect(r, end == null ? _paint(color) : _shade(r, color, end));
  }

  void _fill(Path shape, int color, [int? end]) {
    c.drawPath(shape, end == null ? _paint(color) : _shade(shape.getBounds(), color, end, diagonal: true));
  }

  /// 消息框的彩色系统图形。保持告警的三角轮廓，缩成小图标时省略高光。
  void message(WinStockSymbol kind) {
    const face = Rect.fromLTWH(1, 1, 29, 29);
    const center = Offset(15.5, 15.5);
    final warning = kind == .warning;
    final error = kind == .error;
    if (warning) {
      final shape = Path()
        ..moveTo(14.6, 2.9)
        ..quadraticBezierTo(15.7, .8, 16.9, 2.9)
        ..lineTo(30.5, 27.3)
        ..quadraticBezierTo(31.3, 29.2, 29, 29.2)
        ..lineTo(2.5, 29.2)
        ..quadraticBezierTo(.3, 29.2, 1.3, 27.3)
        ..close();
      c.drawPath(shape, _shade(face, 0xfff4fa1a, 0xffed9c00));
      c.drawPath(shape, _stroke(0xff858585, 2.2));
      c.drawPath(shape, _stroke(0xffeaeaea, 1.3));
      _fill(
        Path()
          ..moveTo(13.6, 10)
          ..lineTo(18, 10)
          ..lineTo(17.6, 22)
          ..lineTo(14.1, 22)
          ..close(),
        0xff4f4f4f,
        0xff101010,
      );
      c.drawCircle(const .new(15.8, 25), 2, _paint(0xff232323));
      return;
    }
    c.drawCircle(const .new(16.5, 16.5), 15, _paint(0x40939393));
    c.drawCircle(center, 15.3, _shade(face, 0xffbdbdbd, 0xff828282));
    c.drawCircle(center, 14.6, _paint(0xffefefef));
    c.drawCircle(center, 13.7, _shade(face, error ? 0xffc02620 : 0xff2450bb, error ? 0xff950500 : 0xff193785));
    if (!small) {
      c.save();
      c.clipPath(Path()..addOval(.fromCircle(center: center, radius: 13.7)));
      c.drawOval(
        const .fromLTWH(-10, 10, 65, 34),
        _shade(face, error ? 0xff6d0000 : 0xff102c79, error ? 0xffcf0800 : 0xff2f52bf),
      );
      c.drawOval(const .fromLTWH(-3, -6, 36, 18), _shade(face, 0x44ffffff, 0x00ffffff));
      c.restore();
    }
    final ink = _shade(face, 0xffffffff, 0xffc3c3c3);
    if (error) {
      c.save();
      c.translate(15.5, 15.5);
      c.rotate(math.pi / 4);
      final cross = Path()
        ..addRect(const .fromLTWH(-9, -2.1, 18, 4.2))
        ..addRect(const .fromLTWH(-2.1, -9, 4.2, 18));
      c.drawPath(cross, _shade(const .fromLTWH(-10, -10, 20, 20), 0xfffafafa, 0xffbbbbbb, diagonal: true));
      c.restore();
    } else if (kind == .information) {
      c.drawCircle(const .new(15.5, 7), 2, ink);
      c.drawRRect(.fromRectAndRadius(const .fromLTWH(13.35, 11, 4.3, 14), const .circular(.8)), ink);
    } else {
      _fill(
        Path()
          ..moveTo(10.6, 7)
          ..cubicTo(14, 4.8, 21.2, 5, 21.2, 10.6)
          ..cubicTo(21.2, 15, 16.7, 15.1, 16.7, 19.2)
          ..lineTo(13.4, 19.2)
          ..cubicTo(12.8, 14.7, 17.1, 13.7, 17.1, 11.1)
          ..quadraticBezierTo(17.1, 7.3, 10.6, 10.6)
          ..close(),
        0xffffffff,
        0xffd0d0d0,
      );
      c.drawCircle(const .new(15, 23), 2.4, _paint(0xffd8d8d8));
    }
  }

  /// 仪表盘在任务栏和进程列表里使用同一条红色指针，小号刻度只保留主分度。
  void meter() {
    const center = Offset(16, 16);
    const face = Rect.fromLTWH(2, 2, 28, 28);
    c.drawCircle(center, 15, _shade(face, 0xff5c6469, 0xff949b9e));
    c.drawCircle(center, 13.5, _shade(face, 0xffdddddd, 0xffffffff));
    c.drawCircle(center, 11, _shade(face, 0xffffffff, 0xffc7ccce));
    for (var i = 0; i <= 12; i += small ? 2 : 1) {
      final angle = math.pi * (.75 + i / 8);
      c.drawLine(
        center + Offset.fromDirection(angle, i.isEven ? 8.4 : 10),
        center + Offset.fromDirection(angle, 11.6),
        _stroke(0xff515558, small ? 1.5 : .85),
      );
    }
    _fill(
      Path()
        ..moveTo(8, 4)
        ..lineTo(17.5, 15)
        ..lineTo(19.4, 21)
        ..lineTo(14.3, 17)
        ..close(),
      0xffff2525,
      0xffb40708,
    );
    c.drawCircle(center, 2.3, _paint(0xff4a4a4a));
    if (!small) c.drawCircle(const Offset(15.6, 15.5), .92, _paint(0xffeeeeee));
  }

  void run() {
    const panel = Rect.fromLTRB(1, 5, 31, 27);
    c.drawRect(panel, _shade(panel, 0xffffffff, 0xffe4f2fb));
    c.drawRect(panel, _stroke(0xff647e95, 1.2));
    c.drawRect(const Rect.fromLTRB(1, 5, 31, 10), _paint(0xff48a8e5));
    c.drawRect(const Rect.fromLTRB(25, 6, 30, 9), _paint(0xffeb7254));
    c.drawRect(const Rect.fromLTRB(11, 13, 28, 17), _paint(0xffffffff));
    c.drawRect(const Rect.fromLTRB(11, 13, 28, 17), _stroke(0xff4b91bb, 1));
    for (final x in [15.0, 22.0]) {
      c.drawRect(Rect.fromLTWH(x, 21, 5.5, 3), _paint(0xff9ec7e2));
      if (!small) c.drawRect(Rect.fromLTWH(x, 21, 5.5, 3), _stroke(0xff5988a7, .8));
    }
    final arrow = Path()
      ..moveTo(.5, 19)
      ..lineTo(6, 19)
      ..lineTo(6, 15)
      ..lineTo(14, 22)
      ..lineTo(6, 29)
      ..lineTo(6, 25)
      ..lineTo(.5, 25)
      ..close();
    c.drawPath(arrow, _shade(arrow.getBounds(), 0xff8ed74b, 0xff3c9e1a));
    c.drawPath(arrow, _stroke(0xff397b16, 1));
  }

  void folder({bool contents = false, bool zip = false}) {
    final back = Path()
      ..moveTo(1, 27)
      ..lineTo(1, 5)
      ..quadraticBezierTo(1, 4, 2, 4)
      ..lineTo(12.6, 4)
      ..lineTo(15.6, 7)
      ..lineTo(29, 7)
      ..lineTo(29, 27)
      ..close();
    _fill(back, 0xffffbd36, 0xffdf8013);
    _box(2, 5, 10, 1, 0xffffe399);
    _box(2, 8, 26, 2, 0xffffcf60);
    if (contents) {
      _box(4, 6, 21, 18, 0xffc2cbce);
      _box(5, 6.6, 19, 11, 0xffffffff, 0xffdaeaf2);
      if (!small) _box(7, 8, 10, 1, 0xff8498a3);
    }
    _box(3, 10, 25, 7, 0xfffffffb, 0xfffff0c1);
    final left = contents ? 4.0 : 1.0;
    final front = Path()
      ..moveTo(left, 12)
      ..lineTo(31, 12)
      ..lineTo(contents ? 28 : 31, 28)
      ..lineTo(1, 28)
      ..close();
    _fill(front, 0xffffe993, 0xffffbd37);
    _box(left, 12, 31 - left, 1.2, 0xfffff5bc);
    _box(1, 27, contents ? 27 : 30, 1, 0xffdb941e);
    if (!small) {
      c.drawPath(front, _stroke(0x55bd7b16, .65));
      _box(2, 26, contents ? 26 : 28, .7, 0x77fff3be);
    }
    if (!zip) return;
    _box(14, 7, 6, 21, 0xffda9a34);
    for (int i = 0; i < 6; i++) {
      _box(i.isEven ? 14 : 17, 7.0 + i * 2, 3, 2, 0xff66503a);
    }
    _box(13, 19, 8, 7, 0xff755a37);
    _box(14, 19, 6, 6, 0xfffcfcfb, 0xffaeacac);
    _box(15.5, 22, 3, 2, 0xff6c6553);
  }

  void drive({bool system = false}) {
    final deck = Path()
      ..moveTo(1, 20)
      ..lineTo(5.3, 9)
      ..lineTo(26.7, 9)
      ..lineTo(31, 20)
      ..close();
    _fill(deck, 0xffedf3f5, 0xff96a4ad);
    c.drawPath(deck, _stroke(0xff75848d, small ? 1.3 : .8));
    _box(1, 19, 30, 8, 0xff62717c, 0xff343f45);
    _box(1.5, 19.4, 29, 6.5, 0xfff6f9fa, 0xffa3b0b9);
    _box(3, 21, 18, 2.5, 0xff526571, 0xff808e95);
    _box(25, 21, 4, 3, 0xff10742d);
    _box(25.4, 21, 3.2, 2.4, 0xffb5ff71, 0xff38c401);
    if (!small) {
      _box(6, 9.5, 20, .8, 0xfffcfefe);
      _box(3, 23.5, 18, .7, 0xffe7ecef);
      _box(3, 26.5, 5, 1.2, 0xff586068);
      _box(24, 26.5, 5, 1.2, 0xff586068);
    }
    if (!system) return;
    const blue = 0xff0081da;
    _fill(
      Path()
        ..moveTo(1, 5)
        ..lineTo(7, 4)
        ..lineTo(7, 9)
        ..lineTo(1, 9)
        ..close(),
      blue,
    );
    _fill(
      Path()
        ..moveTo(8, 3.8)
        ..lineTo(16, 2.5)
        ..lineTo(16, 9)
        ..lineTo(8, 9)
        ..close(),
      blue,
    );
    _fill(
      Path()
        ..moveTo(1, 10)
        ..lineTo(7, 10)
        ..lineTo(7, 15.3)
        ..lineTo(1, 14.2)
        ..close(),
      blue,
    );
    _fill(
      Path()
        ..moveTo(8, 10)
        ..lineTo(16, 10)
        ..lineTo(16, 17)
        ..lineTo(8, 15.5)
        ..close(),
      blue,
    );
  }

  void document(WinStockSymbol kind) {
    final paper = Path()
      ..moveTo(5, 1)
      ..lineTo(20, 1)
      ..lineTo(27, 8)
      ..lineTo(27, 31)
      ..lineTo(5, 31)
      ..close();
    _fill(paper, 0xffffffff, 0xffedf2f5);
    c.drawPath(paper, _stroke(0xff8a9ca7, small ? 1.8 : 1.1));
    final fold = Path()
      ..moveTo(20, 1)
      ..lineTo(20, 8)
      ..lineTo(27, 8);
    _fill(fold, 0xffdeebf1, 0xffb0c2cb);
    c.drawPath(fold, _stroke(0xff8a9ca7, small ? 1.4 : .9));
    if (kind == .document) return;
    if (kind == .properties) {
      c.drawPath(
        Path()
          ..moveTo(9, 16)
          ..lineTo(14, 22)
          ..lineTo(24, 10),
        _stroke(0xffdc411e, small ? 4 : 3.1),
      );
      return;
    }
    _box(8, 6, 9, 1.7, 0xff7896aa);
    for (var i = 0; i < (kind == .pdf ? 2 : 5); i++) {
      _box(8, 10.0 + i * 4, i == 4 ? 10 : 16, small ? 2 : 1.45, 0xff8497a0);
    }
    if (kind == .pdf) {
      _box(1, 16, 28, 12, 0xffea4039, 0xffbb1718);
      final letters = Path()
        ..moveTo(5, 26)
        ..lineTo(5, 18.7)
        ..lineTo(8, 18.7)
        ..cubicTo(11, 18.7, 11, 22.7, 8, 22.7)
        ..lineTo(5, 22.7)
        ..moveTo(13, 18.7)
        ..lineTo(13, 25.3)
        ..lineTo(15, 25.3)
        ..cubicTo(19.4, 25.3, 19.4, 18.7, 15, 18.7)
        ..close()
        ..moveTo(26, 18.7)
        ..lineTo(21.5, 18.7)
        ..lineTo(21.5, 26)
        ..moveTo(21.5, 22)
        ..lineTo(25.2, 22);
      c.drawPath(letters, _stroke(0xffffffff, 1.6));
    }
  }

  void clipboard(WinStockSymbol kind) {
    if (kind == .copyTo || kind == .moveTo) {
      c.save();
      c.translate(9, 6);
      c.scale(.74);
      folder();
      c.restore();
      c.save();
      c.scale(.63);
      document(kind == .moveTo ? .text : .document);
      c.restore();
      _fill(
        Path()
          ..moveTo(1, 21)
          ..lineTo(10, 21)
          ..lineTo(10, 17)
          ..lineTo(19, 24)
          ..lineTo(10, 31)
          ..lineTo(10, 27)
          ..lineTo(1, 27)
          ..close(),
        0xff3aa8ef,
        0xff0065b9,
      );
      if (kind == .copyTo) {
        _box(22, 18, 3, 11, 0xff148c47);
        _box(18, 22, 11, 3, 0xff148c47);
      }
      return;
    }
    if (kind == .paste) {
      _box(3, 3, 21, 24, 0xffe7ae57, 0xffb87422);
      _box(5, 5, 17, 20, 0xffffe5ac, 0xfff0b45a);
      _box(8, 2, 11, 5, 0xffcad5dd, 0xff7f92a1);
      _box(11, 1, 5, 2, 0xff8497a4);
    } else {
      c.save();
      c.translate(-2, 0);
      c.scale(.75);
      document(.text);
      c.restore();
    }
    c.save();
    c.translate(8, 8);
    c.scale(.76);
    document(.text);
    c.restore();
  }

  void star() {
    _fill(
      Path()
        ..moveTo(16, 1)
        ..lineTo(20, 11)
        ..lineTo(31, 12)
        ..lineTo(22.6, 19)
        ..lineTo(25.3, 30)
        ..lineTo(16, 24)
        ..lineTo(6.7, 30)
        ..lineTo(9.4, 19)
        ..lineTo(1, 12)
        ..lineTo(12, 11)
        ..close(),
      0xffffcf28,
      0xffef8d0a,
    );
  }

  void remove() {
    c.drawPath(
      Path()
        ..moveTo(5, 5)
        ..lineTo(27, 27)
        ..moveTo(5, 27)
        ..lineTo(27, 5),
      _stroke(0xffdc4135, 4.6),
    );
  }

  void pin(bool crossed) {
    c.save();
    c.translate(16, 16);
    c.rotate(.78539816339);
    _fill(
      Path()
        ..moveTo(-1.7, 1)
        ..lineTo(1.7, 1)
        ..lineTo(0, 18)
        ..close(),
      0xff8695a0,
      0xff293d4e,
    );
    _fill(
      Path()
        ..moveTo(-7, -15)
        ..lineTo(7, -15)
        ..lineTo(7, -12)
        ..lineTo(5, -11)
        ..lineTo(5, -2)
        ..lineTo(9, 1)
        ..lineTo(9, 3)
        ..lineTo(-9, 3)
        ..lineTo(-9, 1)
        ..lineTo(-5, -2)
        ..lineTo(-5, -11)
        ..lineTo(-7, -12)
        ..close(),
      0xff33b9fa,
      0xff0062ab,
    );
    c.restore();
    if (crossed) {
      c.drawLine(const Offset(4, 4), const Offset(28, 28), _stroke(0xffffffff, 5));
      c.drawLine(const Offset(4, 4), const Offset(28, 28), _stroke(0xffca3c2a, 2.5));
    }
  }
}
