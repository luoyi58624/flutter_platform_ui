part of 'index.dart';

/// 16 像素树节点只画易辨认的标记；图标视图再加文件夹、高光和内部细节。
extension _KnownFolders on _StockInk {
  void desktop() {
    _box(13, 21, 6, 7, 0xff566672, 0xff9fb6c4);
    _box(8, 27, 16, 2.5, 0xffb6c3ca, 0xff607584);
    _box(0, 3, 32, 21, 0xff647582, 0xff39434a);
    _box(2, 5, 28, 17, 0xff58c4f6, 0xff0080da);
    if (small) return;
    final reflection = Path()
      ..moveTo(2, 5)
      ..lineTo(24, 5)
      ..lineTo(11, 22)
      ..lineTo(2, 22)
      ..close();
    _fill(reflection, 0x44ffffff, 0x06ffffff);
    _box(26, 22.5, 2, 1, 0xff7deaff);
    _box(8, 27, 16, .6, 0xffe2e9ee);
  }

  void objects() {
    final left = Path()
      ..moveTo(2, 8)
      ..lineTo(16, 14)
      ..lineTo(16, 31)
      ..lineTo(2, 24)
      ..close();
    final top = Path()
      ..moveTo(2, 8)
      ..lineTo(16, 1)
      ..lineTo(30, 8)
      ..lineTo(16, 15)
      ..close();
    final right = Path()
      ..moveTo(16, 14)
      ..lineTo(30, 8)
      ..lineTo(30, 24)
      ..lineTo(16, 31)
      ..close();
    _fill(left, 0xff03c8df, 0xff009aba);
    _fill(right, 0xff008cbe, 0xff005e96);
    _fill(top, 0xff8de9ee, 0xff22d2de);
    if (!small) {
      c.drawPath(
        Path()
          ..moveTo(2, 8)
          ..lineTo(16, 15)
          ..lineTo(30, 8)
          ..moveTo(16, 15)
          ..lineTo(16, 31),
        _stroke(0x99c6ffff, .85),
      );
      _fill(
        Path()
          ..moveTo(2, 8)
          ..lineTo(16, 15)
          ..lineTo(16, 31)
          ..close(),
        0x16ffffff,
      );
      _fill(
        Path()
          ..moveTo(16, 15)
          ..lineTo(30, 8)
          ..lineTo(30, 24)
          ..close(),
        0x16003079,
      );
    }
  }

  void library(WinStockSymbol symbol) {
    c.save();
    if (!small) {
      c.save();
      c.translate(0, 1);
      c.scale(.85, .9);
      folder(contents: true);
      c.restore();
      c.translate(10, 10);
      c.scale(.69);
    }
    switch (symbol) {
      case .downloads:
        final arrow = Path()
          ..moveTo(10, 1)
          ..lineTo(22, 1)
          ..lineTo(22, 15)
          ..lineTo(31, 15)
          ..lineTo(16, 31)
          ..lineTo(1, 15)
          ..lineTo(10, 15)
          ..close();
        _fill(arrow, 0xffa5e864, 0xff289321);
        c.drawPath(arrow, _stroke(0xff2c7f18, small ? 1.4 : .9));
        if (!small) _box(11, 2, 10, 1, 0xffe1ffab);
      case .documents:
        _box(1, 4, 23, 27, 0xff91aabd);
        _box(2, 5, 21, 25, 0xffe9f1fa);
        c.translate(3, 0);
        document(.text);
      case .pictures:
        _box(0, 4, 32, 25, 0xff79888c);
        _box(1, 5, 30, 23, 0xffffffff);
        _box(3, 7, 26, 19, 0xff45adf2, 0xffd7f6ff);
        c.drawCircle(const Offset(22, 12), 3, _paint(0xfffff9b1));
        _fill(
          Path()
            ..moveTo(3, 22)
            ..lineTo(11, 13)
            ..lineTo(21, 26)
            ..lineTo(3, 26)
            ..close(),
          0xff84ce54,
          0xff227a1f,
        );
        _fill(
          Path()
            ..moveTo(10, 26)
            ..lineTo(21, 18)
            ..lineTo(29, 23)
            ..lineTo(29, 26)
            ..close(),
          0xff9adb55,
          0xff39882b,
        );
      case .music:
        final beam = Path()
          ..moveTo(8, 6)
          ..lineTo(29, 1)
          ..lineTo(29, 22)
          ..lineTo(25, 22)
          ..lineTo(25, 8)
          ..lineTo(12, 11)
          ..lineTo(12, 25)
          ..lineTo(8, 25)
          ..close();
        _fill(beam, 0xff35bff1, 0xff0063af);
        for (final r in [const Rect.fromLTWH(.5, 20, 11.5, 10), const Rect.fromLTWH(17, 16, 12, 10)]) {
          c.drawOval(r, _shade(r, 0xff1aadee, 0xff0055a3));
        }
      case .videos:
        _box(0, 3, 32, 26, 0xff545b65, 0xff181f29);
        for (var y = 5.0; y < 28; y += 6) {
          _box(1.5, y, 3.5, 3.5, 0xffebf1f5);
          _box(27, y, 3.5, 3.5, 0xffebf1f5);
        }
        _box(6, 5, 20, 22, 0xffb39bea, 0xff535393);
        _fill(
          Path()
            ..moveTo(13, 9)
            ..lineTo(22, 16)
            ..lineTo(13, 23)
            ..close(),
          0xffffffff,
        );
      default:
        throw ArgumentError.value(symbol);
    }
    c.restore();
  }
}
