part of 'index.dart';

/// 16 像素树节点只画易辨认的标记；图标视图再加文件夹、高光和内部细节。
extension _KnownFolders on _StockInk {
  void desktop() {
    _box(13, 21, 6, 7, 0xff566672, 0xff9fb6c4);
    _box(8, 27, 16, 2.5, 0xffb6c3ca, 0xff607584);
    _box(0, 3, 32, 21, 0xff647582, 0xff39434a);
    _box(2, 5, 28, 17, 0xff58c4f6, 0xff0080da);
    if (small) return;
    final reflection = IconPath.parse('M2 5 H24 L11 22 H2 Z');
    _fill(reflection, 0x44ffffff, 0x06ffffff);
    _box(26, 22.5, 2, 1, 0xff7deaff);
    _box(8, 27, 16, .6, 0xffe2e9ee);
  }

  void objects() {
    final left = IconPath.parse('M2 8 L16 14 V31 L2 24 Z');
    final top = IconPath.parse('M2 8 L16 1 L30 8 L16 15 Z');
    final right = IconPath.parse('M16 14 L30 8 V24 L16 31 Z');
    _fill(left, 0xff03c8df, 0xff009aba);
    _fill(right, 0xff008cbe, 0xff005e96);
    _fill(top, 0xff8de9ee, 0xff22d2de);
    if (!small) {
      c.drawPath(IconPath.parse('M2 8 L16 15 L30 8 M16 15 V31'), _stroke(0x99c6ffff, .85));
      _fill(IconPath.parse('M2 8 L16 15 V31 Z'), 0x16ffffff);
      _fill(IconPath.parse('M16 15 L30 8 V24 Z'), 0x16003079);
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
        final arrow = IconPath.parse('M10 1 H22 V15 H31 L16 31 L1 15 H10 Z');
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
        _fill(IconPath.parse('M3 22 L11 13 L21 26 H3 Z'), 0xff84ce54, 0xff227a1f);
        _fill(IconPath.parse('M10 26 L21 18 L29 23 V26 Z'), 0xff9adb55, 0xff39882b);
      case .music:
        final beam = IconPath.parse('M8 6 L29 1 V22 H25 V8 L12 11 V25 H8 Z');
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
        _fill(IconPath.parse('M13 9 L22 16 L13 23 Z'), 0xffffffff);
      default:
        throw ArgumentError.value(symbol);
    }
    c.restore();
  }
}
