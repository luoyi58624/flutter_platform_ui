import 'dart:typed_data';

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

/// 从实际合成后的色块取样，不把字体栅格化差异或测试机的本地字体固化成整张金图。
class Pixels {
  Pixels(this.width, this.rgba);

  final int width;
  final ByteData rgba;

  /// 按测试视图的真实像素比读取，回收引擎侧图像后只保留 RGBA 数据。
  /// [region] 为边界内的逻辑坐标。连续比较同一行时只读这块区域，不复制整张桌面。
  static Future<Pixels> read(WidgetTester tester, GlobalKey key, {Rect? region}) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ratio = tester.view.devicePixelRatio;
    final result = await tester.runAsync(() async {
      final image = region == null
          ? await boundary.toImage(pixelRatio: ratio)
          : await (boundary.debugLayer! as OffsetLayer).toImage(region, pixelRatio: ratio);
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
