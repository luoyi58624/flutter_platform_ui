import 'dart:typed_data';

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 从实际合成后的色块取样，不把字体栅格化差异或测试机的本地字体固化成整张金图。
class Pixels {
  Pixels(this.width, this.rgba);

  final int width;
  final ByteData rgba;

  /// 按测试视图的真实像素比读取，回收引擎侧图像后只保留 RGBA 数据。
  static Future<Pixels> read(WidgetTester tester, GlobalKey key) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final result = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
      try {
        return Pixels(image.width, (await image.toByteData(format: .rawRgba))!);
      } finally {
        image.dispose();
      }
    });
    return result!;
  }

  /// 比较非文字像素，包括透明度。出错时保留行列方便定位偏移。
  void check(int x, int y, int rgb) {
    final i = 4 * (y * width + x);
    expect(rgba.getUint32(i), (rgb << 8) | 255, reason: '($x, $y) 期望 #${rgb.toRadixString(16).padLeft(6, '0')}');
  }
}
