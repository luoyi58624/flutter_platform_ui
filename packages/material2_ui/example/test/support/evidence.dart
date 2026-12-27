import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer, RenderRepaintBoundary;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// 截图需要真实投影，否则白色菜单在同色卡片上只剩一条灰边。
class _CaptureBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  bool get disableShadows => false;
}

/// Optional real-font evidence. Without the environment variables these are ordinary widget tests.
abstract final class Evidence {
  static final _dir = Platform.environment['UI_CAPTURE_DIR'];
  static _CaptureBinding? _binding;

  /// 在注册测试之前调用。未请求截图时不替换 Flutter 的默认测试环境。
  static void enableShadows() {
    if (_dir != null) _binding ??= _CaptureBinding();
  }

  static Future<void> loadFonts({bool measureRoboto = false}) async {
    if (_dir == null && !measureRoboto) return;
    // 拉丁文字直接使用画廊的两档 Roboto，不能把中文字体别名成 Roboto 后再做几何验收。
    for (final entry in {
      'Roboto': ['assets/roboto/Roboto-Regular.ttf', 'assets/roboto/Roboto-Medium.ttf'],
      if (_dir != null) 'Microsoft YaHei': [Platform.environment['UI_FONT']!],
      if (_dir != null) 'MaterialIcons': [Platform.environment['UI_ICONS']!],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final file in entry.value) {
        final data = await File(file).readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(data)));
      }
      await loader.load();
    }
  }

  static Future<GlobalKey> mount(WidgetTester tester, Widget child, Size size, {double scale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: child));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);
    return key;
  }

  /// 局部区域默认以双倍像素取图；可按实机或参照图倍率复核控件边缘。
  static Future<void> save(
    WidgetTester tester,
    GlobalKey key,
    String name, {
    Rect? region,
    double pixelRatio = 2,
  }) async {
    if (_dir == null) return;
    final node = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = region == null
          ? await node.toImage()
          : await (node.debugLayer! as OffsetLayer).toImage(region, pixelRatio: pixelRatio);
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File('$_dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  }
}
