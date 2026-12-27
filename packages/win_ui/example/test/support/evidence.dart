import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show AssetManifest, FontLoader, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Optional real-font evidence. Without the environment variables these are ordinary widget tests.
abstract final class Evidence {
  static final _dir = Platform.environment['UI_CAPTURE_DIR'];
  static Future<void> loadFonts() async {
    if (_dir == null) return;
    final font = Platform.environment['UI_FONT']!;
    for (final name in ['Microsoft YaHei', 'Microsoft YaHei UI', 'Roboto', 'Segoe UI', 'Consolas']) {
      final path = switch (name) {
        'Segoe UI' => Platform.environment['UI_LATIN'] ?? font,
        'Consolas' => Platform.environment['UI_MONO'] ?? font,
        _ => font,
      };
      final data = await File(path).readAsBytes();
      await (FontLoader(name)..addFont(Future.value(ByteData.sublistView(data)))).load();
    }
  }

  /// 在真实异步区预热桌面素材，避免首次截图早于图标解码完成。
  static Future<void> desktopAssets(WidgetTester tester) async {
    if (_dir == null) return;
    const anchor = SizedBox.shrink(key: ValueKey('assets'));
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr, child: anchor));
    final context = tester.element(find.byKey(anchor.key!));
    await tester.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final paths = manifest.listAssets().where((p) => p.startsWith('assets/'));
      expect(paths, contains('assets/desktop.jpg'));
      if (!context.mounted) return;
      await Future.wait([for (final path in paths) precacheImage(AssetImage(path), context)]);
    });
    await tester.pump();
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

  static Future<void> save(WidgetTester tester, GlobalKey key, String name) async {
    if (_dir == null) return;
    final node = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // flutter_test 默认把阴影画成实色块。截图时显式恢复真实投影并重绘缓存层，
    // 退出后保持测试绑定的原值，不改变普通回归测试的渲染开销。
    final old = debugDisableShadows;
    try {
      debugDisableShadows = false;
      void repaint(RenderObject object) {
        if (object.isRepaintBoundary) object.markNeedsPaint();
        object.visitChildren(repaint);
      }

      repaint(node);
      await tester.pump();
      await tester.runAsync(() async {
        final ratio = double.tryParse(Platform.environment['UI_CAPTURE_RATIO'] ?? '') ?? 1;
        final image = await node.toImage(pixelRatio: ratio);
        try {
          final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          await File('$_dir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
        } finally {
          image.dispose();
        }
      });
    } finally {
      debugDisableShadows = old;
    }
    expect(tester.takeException(), isNull);
  }
}
