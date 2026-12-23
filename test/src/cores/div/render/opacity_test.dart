import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:base_ui/base_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/view_test_api.dart';

Future<({int width, ByteData bytes})> _rasterize(WidgetTester tester, GlobalKey key, {double pixelRatio = 1}) async {
  late final ({int width, ByteData bytes}) result;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      result = (width: image.width, bytes: (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!);
    } finally {
      image.dispose();
    }
  });
  return result;
}

Color _pixel(({int width, ByteData bytes}) raster, int x, int y) {
  final offset = (y * raster.width + x) * 4;
  return Color.fromARGB(
    raster.bytes.getUint8(offset + 3),
    raster.bytes.getUint8(offset),
    raster.bytes.getUint8(offset + 1),
    raster.bytes.getUint8(offset + 2),
  );
}

void main() {
  testWidgets('半透明小标题保留字形上下边缘，不改变布局', (tester) async {
    final boundaryKey = GlobalKey();
    final viewKey = GlobalKey();
    const family = 'ElOpacityFont';
    final previous = ElTextPainter.fontWeightResolver;
    addTearDown(() => ElTextPainter.fontWeightResolver = previous);
    ElTextPainter.fontWeightResolver = (_) => 680;
    await tester.runAsync(() async {
      // 可变字体在 Impeller 3.5x 下能复现字形边缘超出透明层的情况。
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final variable = File('${Platform.environment['WINDIR']}/Fonts/bahnschrift.ttf');
      final font = Platform.isWindows && variable.existsSync()
          ? variable
          : File('${artifacts.path}/material_fonts/roboto-bold.ttf');
      final bytes = await font.readAsBytes();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });

    Future<ByteData> paint(double? opacity) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: TestFrame(
            alignment: .topLeft,
            child: RepaintBoundary(
              key: boundaryKey,
              child: TestInsets(
                padding: .all(4),
                child: ElView(
                  key: viewKey,
                  style: ElStyle(fontFamily: family, fontSize: 14, fontWeight: .w600, opacity: opacity),
                  child: 'Variants',
                ),
              ),
            ),
          ),
        ),
      );
      return (await _rasterize(tester, boundaryKey, pixelRatio: 3.5)).bytes;
    }

    final opaque = await paint(null);
    final render = tester.renderObject<ElRenderView>(find.byKey(viewKey));
    final layouts = render.debugLayoutCount;
    final translucent = await paint(.72);
    expect(render.debugLayoutCount, layouts);
    expect(render.isRepaintBoundary, isFalse);
    expect(translucent.lengthInBytes, opaque.lengthInBytes);
    final alpha = Color.getAlphaFromOpacity(.72);
    // 在透明底上比较每个字形像素，容许抗锯齿与通道取整误差。
    var mismatched = 0;
    for (var i = 3; i < opaque.lengthInBytes; i += 4) {
      if ((opaque.getUint8(i) * alpha / 255 - translucent.getUint8(i)).abs() > 3) mismatched++;
    }
    expect(mismatched, 0);
  });

  testWidgets('切换字色透明度、装饰和内容时只应用一次 opacity', (tester) async {
    final key = GlobalKey();
    final color = Color(0x80336699);
    Future<ElRenderView> pump({
      Object child = 'Colors',
      double opacity = .5,
      Color? bgColor,
      bool selectable = false,
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: .ltr,
          child: TestFrame(
            alignment: .topLeft,
            child: ElDocsSelection(
              enabled: selectable,
              child: ElView(
                key: key,
                style: ElStyle(color: color, opacity: opacity, bgColor: bgColor),
                child: child,
              ),
            ),
          ),
        ),
      );
      return tester.renderObject<ElRenderView>(find.byKey(key));
    }

    final render = await pump();
    double textAlpha() => (render.content as TextEngine).painterForTest.text!.style!.color!.a;
    expect(render.committedResolvedStyle.inheritedText.color, color);
    expect(textAlpha(), closeTo(color.a * 128 / 255, .0001));
    await pump(opacity: .25);
    expect(textAlpha(), closeTo(color.a * 64 / 255, .0001));
    await pump(bgColor: Color(0xffeeeeee));
    expect(render.compositedOpacityLayerForTest?.alpha, 128);
    expect(textAlpha(), color.a);
    await pump();
    expect(render.compositedOpacityLayerForTest, isNull);
    expect(textAlpha(), closeTo(color.a * 128 / 255, .0001));
    await pump(child: TextSpan(text: 'Colors'));
    expect(render.compositedOpacityLayerForTest?.alpha, 128);
    expect(textAlpha(), color.a);
    await pump(child: TestBox(width: 20, height: 20));
    expect(render.compositedOpacityLayerForTest?.alpha, 128);
    await pump();
    expect(render.compositedOpacityLayerForTest, isNull);
    await pump(selectable: true);
    expect(render.compositedOpacityLayerForTest?.alpha, 128);
    expect(textAlpha(), color.a);
  });

  final foreground = Color(0xffff0000);
  final background = Color(0xff0000ff);
  final cases = <(double?, int)>[
    (null, 255),
    (0, 0),
    (-0.2, 0),
    (double.negativeInfinity, 0),
    (0.0001, 0),
    (0.5, 128),
    (0.9999, 255),
    (double.nan, 255),
    (double.infinity, 255),
  ];

  for (final filter in <ElFilter?>[null, ElFilter()]) {
    for (final (opacity, alpha) in cases) {
      testWidgets('opacity=$opacity，filter=${filter != null}：位移后的像素与最终 alpha 一致', (tester) async {
        final boundaryKey = GlobalKey();
        final viewKey = GlobalKey();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: TestFrame(
              alignment: Alignment.topLeft,
              child: RepaintBoundary(
                key: boundaryKey,
                child: TestBox(
                  width: 8,
                  height: 8,
                  child: ElView(
                    style: ElStyle(bgColor: background),
                    child: TestFrame(
                      alignment: Alignment.topLeft,
                      child: ElView(
                        key: viewKey,
                        style: ElStyle(
                          width: 4,
                          height: 4,
                          bgColor: foreground,
                          opacity: opacity,
                          filter: filter,
                          transform: ElTransform.translateX(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final render = tester.renderObject<ElRenderView>(find.byKey(viewKey));
        final partial = alpha > 0 && alpha < 255;
        expect(render.alwaysNeedsCompositing, filter != null || partial);
        expect(render.isRepaintBoundary, filter == null && partial);

        final raster = await _rasterize(tester, boundaryKey);
        final expected = Color.alphaBlend(foreground.withAlpha(alpha), background);
        final inside = _pixel(raster, 3, 1);
        expect(inside.r, closeTo(expected.r, 1 / 255));
        expect(inside.g, closeTo(expected.g, 1 / 255));
        expect(inside.b, closeTo(expected.b, 1 / 255));
        expect(inside.a, 1);
        expect(_pixel(raster, 0, 1), background, reason: '位移后左侧仍是底色');
      });
    }
  }

  testWidgets('量化为不透明的普通声明不创建绘制控制器', (tester) async {
    final key = GlobalKey();
    for (final opacity in <double?>[null, 1, 0.9999, double.nan, double.infinity]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: ElView(
              key: key,
              style: ElStyle(opacity: opacity),
              child: TestBox(width: 4, height: 4),
            ),
          ),
        ),
      );
      final render = tester.renderObject<ElRenderView>(find.byKey(key));
      expect(render.paintControllerForTest, isNull, reason: 'opacity=$opacity');
      expect(render.isRepaintBoundary, isFalse);
    }
  });
}
