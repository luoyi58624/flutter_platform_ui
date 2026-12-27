import 'dart:typed_data';

import 'package:core_widgets/cores.dart' as core show Div, Menu;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

/// 从实际合成后的色块取样，不把字体栅格化差异或测试机的本地字体固化成整张金图。
class _Pixels {
  _Pixels(this.width, this.rgba);

  final int width;
  final ByteData rgba;

  static Future<_Pixels> read(WidgetTester tester, GlobalKey key) async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final result = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
      try {
        return _Pixels(image.width, (await image.toByteData(format: .rawRgba))!);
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

void main() {
  final windows = TargetPlatformVariant({.windows});
  const entries = [
    MenuItem(
      title: '文件(F)',
      children: [MenuItem(title: '打开(O)')],
    ),
    MenuItem(
      title: '编辑(E)',
      children: [MenuItem(title: '保存(S)')],
    ),
  ];

  testWidgets('宽松菜单栏保留 24 高；F10 和方向键只移动一个可见焦点框', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(
      WinStage.build(
        RepaintBoundary(
          key: key,
          child: const WinMenuBar(compact: false, items: entries),
        ),
        width: 400,
      ),
    );
    await t.pumpAndSettle();
    final bar = t.getRect(find.byType(WinMenuBar));
    expect(bar.height, 24);
    final next = t.getRect(find.byKey(const ValueKey<Object>('编辑(E)')).first).left - bar.left;
    await t.sendKeyEvent(.f10);
    await t.pumpAndSettle();
    final focused = await _Pixels.read(t, key);
    focused.check(3, 2, 0xe5f3ff);
    focused.check(next.round() + 3, 2, 0xffffff);
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    final moved = await _Pixels.read(t, key);
    moved.check(3, 2, 0xffffff);
    moved.check(next.round() + 3, 2, 0xe5f3ff);
    await t.sendKeyEvent(.escape);
    await t.pumpAndSettle();
    final idle = await _Pixels.read(t, key);
    idle.check(next.round() + 3, 2, 0xffffff);
    await t.sendKeyEvent(.keyF);
    await t.pumpAndSettle();
    expect(find.byType(core.Menu), findsNothing);
  }, variant: windows);

  for (final (dpr, height) in const [(1.0, 19), (1.75, 33)]) {
    testWidgets('Win10 菜单栏 ${dpr}x：热区、展开框、底线和弹出锚点对齐原生物理像素', (t) async {
      final key = GlobalKey();
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(400, 300) * dpr;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        WinStage.build(
          Column(
            crossAxisAlignment: .stretch,
            children: [
              RepaintBoundary(
                key: key,
                child: const WinMenuBar(items: entries),
              ),
            ],
          ),
          width: 400,
        ),
      );
      await t.pumpAndSettle();
      final file = find.byWidgetPredicate((w) => w is core.Div && w.key == const ValueKey<Object>('文件(F)'));
      final box = t.getRect(file);
      expect(box.topLeft, Offset.zero);
      expect(box.height * dpr, closeTo(height, .001));
      expect(t.getSize(find.byType(WinMenuBar)).height * dpr, closeTo(height + 1, .001));
      final mouse = await t.createGesture(kind: .mouse);
      await mouse.addPointer(location: const Offset(350, 100));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(box.center);
      await t.pumpAndSettle();
      final hover = await _Pixels.read(t, key);
      hover.check(3, 0, 0xcce8ff);
      hover.check(3, 1, 0xe5f3ff);
      hover.check(3, height - 1, 0xc2def5);
      hover.check(3, height, 0xf2f2f2);
      hover.check(hover.width - 5, 1, 0xffffff);
      hover.check(hover.width - 5, height - 1, 0xf2f2f2);

      await mouse.down(box.center);
      await t.pumpAndSettle();
      final tap = await _Pixels.read(t, key);
      tap.check(3, 0, 0x99d1ff);
      tap.check(3, 1, 0xcce8ff);
      await mouse.up();
      await t.pumpAndSettle();
      final panel = t.getRect(find.byType(core.Menu));
      expect(panel.left, box.left);
      expect(panel.top * dpr, closeTo(height, .001));
      final open = await _Pixels.read(t, key);
      open.check(3, 0, 0x99d1ff);
      open.check(3, 1, 0xcce8ff);
      open.check(3, height - 1, 0x91c9f7);
      await t.sendKeyEvent(.escape);
      await t.pumpAndSettle();
      expect(find.byType(core.Menu), findsNothing);
    }, variant: windows);
  }
}
