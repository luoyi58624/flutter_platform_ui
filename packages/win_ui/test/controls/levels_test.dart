import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  final windows = TargetPlatformVariant({.windows});
  late GlobalKey key;

  Future<void> mount(
    WidgetTester t,
    Widget child, {
    double dpr = 1,
    bool rtl = false,
    bool fluent = false,
    bool motion = true,
    bool contrast = false,
    Size size = const .new(160, 24),
  }) async {
    key = GlobalKey();
    t.view.devicePixelRatio = dpr;
    t.view.physicalSize = const Size(400, 280) * dpr;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      WinStage.build(
        MediaQuery(
          data: .new(devicePixelRatio: dpr, disableAnimations: !motion, highContrast: contrast),
          child: RepaintBoundary(
            key: key,
            child: SizedBox.fromSize(
              size: size,
              child: ColoredBox(color: const .new(0xfff0f0f0), child: child),
            ),
          ),
        ),
        width: size.width,
        fluent: fluent,
        rtl: rtl,
        animations: motion,
      ),
    );
    await t.pump();
  }

  testWidgets('自绘滑块不叠加 Windows 经典凹槽或端点，切回普通构造恢复绘制', (t) async {
    await mount(t, Slider<double>.raw(value: 50, builder: (_, _) => const .new()));
    final blank = await Pixels.read(t, key);
    blank.check(30, 9, 0xf0f0f0);
    blank.check(80, 5, 0xf0f0f0);
    await mount(t, const Slider<double>(value: 50));
    final native = await Pixels.read(t, key);
    native.check(30, 9, 0xe7eaea);
    native.check(80, 5, 0x0078d7);
  }, variant: windows);

  for (final (dpr, left, width, bottom, railY, railH) in const [(1.0, 8, 11, 20, 8, 4), (1.75, 12, 15, 29, 12, 7)]) {
    testWidgets('经典滑块 ${dpr}x 使用尖角端点、凹槽和对称热区，不以强调色填满已走过的轨道', (t) async {
      await mount(
        t,
        Slider<double>(value: 0, onChanged: (_) {}, valueLabelDisplay: .off),
        dpr: dpr,
      );
      final pixels = await Pixels.read(t, key);
      const blue = 0x0078d7;
      pixels.check(left - 1, 4, 0xf0f0f0);
      pixels.check(left, 2, blue);
      pixels.check(left + width - 1, 4, blue);
      pixels.check(left + width, 4, 0xf0f0f0);
      pixels.check(left + width ~/ 2, bottom, blue);
      pixels.check(left, bottom, 0xf0f0f0);
      pixels.check(left + width ~/ 2, bottom + 1, 0xf0f0f0);
      pixels.check(64, railY - 1, 0xf0f0f0);
      pixels.check(64, railY, 0xd6d6d6);
      pixels.check(64, railY + 1, 0xe7eaea);
      pixels.check(64, railY + railH - 1, 0xd6d6d6);
      pixels.check(64, railY + railH, 0xf0f0f0);
      await mount(t, Slider<double>(value: 100, onChanged: (_) {}), dpr: dpr);
      await t.pumpAndSettle();
      final full = await Pixels.read(t, key);
      full.check(64, railY + 1, 0xe7eaea);
      full.check(full.width - 1 - left, 3, blue);
    }, variant: windows);

    testWidgets('经典进度条 ${dpr}x 始终保留单物理像素边线；只有带框经典样式使用系统绿色', (t) async {
      await mount(t, const Progress(max: 1, value: .5), dpr: dpr);
      await t.pumpAndSettle();
      final pixels = await Pixels.read(t, key);
      final last = (160 * dpr).round() - 1;
      pixels.check(0, 6, 0xbcbcbc);
      pixels.check(1, 6, 0x06b025);
      pixels.check(last ~/ 2, 6, 0x06b025);
      pixels.check(last ~/ 2 + 1, 6, 0xe6e6e6);
      pixels.check(last - 1, 6, 0xe6e6e6);
      pixels.check(last, 6, 0xbcbcbc);
      expect(t.hasRunningAnimations, isFalse);
      await mount(
        t,
        const Progress(max: 1, value: 1, style: .new(border: .all(borderWidth: 0))),
        dpr: dpr,
      );
      (await Pixels.read(t, key)).check(0, 6, 0x0078d4);
      await mount(t, const Progress(max: 1, value: 1), dpr: dpr, fluent: true);
      (await Pixels.read(t, key)).check(12, 6, 0x0078d4);
    }, variant: windows);
    testWidgets('滑块移动到 ${dpr}x 正中时，两侧不混入半列背景色', (t) async {
      await mount(t, Slider<double>(value: 50, onChanged: (_) {}), dpr: dpr);
      await t.pumpAndSettle();
      final pixels = await Pixels.read(t, key);
      final x = ((pixels.width - width) / 2).round();
      pixels.check(x - 1, 5, 0xf0f0f0);
      pixels.check(x, 5, 0x0078d7);
      pixels.check(x + width - 1, 5, 0x0078d7);
      pixels.check(x + width, 5, 0xf0f0f0);
    }, variant: windows);
  }
  testWidgets('按下、悬停、禁用使用不同的端点颜色；垂直方向从底部开始且尖端指向右边', (t) async {
    await mount(t, Slider<double>(value: 0, onChanged: (_) {}, valueLabelDisplay: .off));
    final point = t.getTopLeft(find.byType(Slider<double>)) + const Offset(14, 10);
    final mouse = await t.createGesture(kind: .mouse);
    await mouse.addPointer(location: point);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(point + const Offset(1, 0));
    await t.pumpAndSettle();
    (await Pixels.read(t, key)).check(14, 8, 0x171717);
    await mouse.down(point);
    await t.pump();
    (await Pixels.read(t, key)).check(14, 8, 0xcccccc);
    await mouse.up();
    await t.pumpAndSettle();
    await mount(t, const Slider<double>(value: 0, disabled: true, orientation: .vertical), size: const .new(24, 160));
    final disabled = await Pixels.read(t, key);
    disabled.check(8, 146, 0xcccccc);
    disabled.check(20, 146, 0xcccccc);
    disabled.check(20, 142, 0xf0f0f0);
    disabled.check(9, 42, 0xe7eaea);
  }, variant: windows);

  testWidgets('进度强对比覆盖同色业务前景和底色，反向确定进度从右侧开始', (t) async {
    await mount(
      t,
      const Progress(
        max: 1,
        value: .25,
        color: .new(0xff888888),
        trackColor: .new(0xff888888),
        style: .new(border: .all(borderWidth: 0)),
      ),
      contrast: true,
      rtl: true,
    );
    final pixels = await Pixels.read(t, key);
    pixels.check(0, 5, 0x000000);
    pixels.check(42, 5, 0xffffff);
    pixels.check(149, 5, 0x000000);
    expect(t.getSemantics(find.byType(Progress)).value, '25%');
  }, variant: windows);

  testWidgets('不定进度在 RTL 中从右侧进入，改回定量时停止动画并且无界场景不溢出', (t) async {
    await mount(t, const Progress(), rtl: true);
    await t.pump(const .new(milliseconds: 270));
    final pixels = await Pixels.read(t, key);
    pixels.check(14, 6, 0xe6e6e6);
    pixels.check(145, 6, 0x06b025);
    await mount(
      t,
      const Row(
        children: [
          Progress(max: 1, value: 0),
          SizedBox(width: 1, child: Progress(max: 1, value: 1, style: .new(height: 1))),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(t.hasRunningAnimations, isFalse);
    expect(t.takeException(), isNull);
  }, variant: windows);

  testWidgets('现代滑块关闭动画时键盘定位立即生效，RTL 最小值在右侧', (t) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    var value = 0.0;
    await mount(
      t,
      Slider<double>(value: value, focusNode: node, step: 10, valueLabelDisplay: .off, onChanged: (v) => value = v),
      motion: false,
      fluent: true,
      rtl: true,
    );
    final pixels = await Pixels.read(t, key);
    pixels.check(148, 6, 0x0078d4);
    pixels.check(12, 6, 0xf0f0f0);
    node.requestFocus();
    await t.pump();
    await t.sendKeyEvent(.arrowLeft);
    await t.pump();
    expect(value, 10);
    expect(t.hasRunningAnimations, isFalse);
  }, variant: windows);
}
