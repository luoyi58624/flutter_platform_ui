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

  static Future<void> loadFonts() async {
    if (_dir == null) return;
    final font = Platform.environment['UI_FONT']!;
    final icons = Platform.environment['UI_ICONS']!;
    for (final name in ['Microsoft YaHei', 'Roboto', 'Segoe UI', 'MaterialIcons']) {
      final data = await File(name == 'MaterialIcons' ? icons : font).readAsBytes();
      await (FontLoader(name)..addFont(Future.value(ByteData.sublistView(data)))).load();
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

  /// 指定局部区域时直接从渲染层以双倍像素取图，便于复核按钮边缘。
  static Future<void> save(WidgetTester tester, GlobalKey key, String name, {Rect? region}) async {
    if (_dir == null) return;
    final node = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = region == null
          ? await node.toImage()
          : await (node.debugLayer! as OffsetLayer).toImage(region, pixelRatio: 2);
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
