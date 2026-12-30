import 'dart:math' show max;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'host.dart';

/// 包住控件周围的空白区。用同一位置的帧差验证真实着色，而不是波纹的布局尺寸。
final class RippleFrame {
  RippleFrame._(this._origin, this._width, this._pixels);

  static const _key = ValueKey('ripple-frame');
  final Offset _origin;
  final int _width;
  final ByteData _pixels;

  static Widget host(Widget child) => AndroidTestHost.build(
    RepaintBoundary(
      key: _key,
      child: ColoredBox(
        color: const Color(0xffffffff),
        child: SizedBox(
          width: 360,
          height: 120,
          child: Center(
            child: SizedBox(width: 280, child: Center(child: child)),
          ),
        ),
      ),
    ),
  );

  static Future<RippleFrame> capture(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
    final origin = boundary.localToGlobal(Offset.zero);
    return (await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        final pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        return RippleFrame._(origin, image.width, pixels);
      } finally {
        image.dispose();
      }
    }))!;
  }

  /// 比较最大通道差值，亮底、暗底和带品牌色的波纹使用同一套判断。
  int difference(RippleFrame other, Offset point) {
    final p = point - _origin;
    final offset = (p.dy.floor() * _width + p.dx.floor()) * 4;
    int channel(int i) => (_pixels.getUint8(offset + i) - other._pixels.getUint8(offset + i)).abs();
    return max(channel(0), max(channel(1), channel(2)));
  }
}
