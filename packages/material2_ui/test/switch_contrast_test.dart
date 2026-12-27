import 'dart:async';

import 'package:core_widgets/base_widgets.dart' show LoadingWidget;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';
import 'package:material2_ui/src/core.dart';

import 'support/host.dart';

void main() {
  const frame = ValueKey('switch-pixels');
  const paper = Color(0xffffffff);
  const night = Color(0xff252431);
  final thumb = find.byType(CompositedTransformTarget);
  final face = find.descendant(of: thumb, matching: find.byType(Div)).first;
  final windows = TargetPlatformVariant({TargetPlatform.windows});

  Widget scene({
    bool value = false,
    bool disabled = false,
    Color bg = paper,
    Color? accent,
    Color? fill,
    M2SwitchThemeData? theme,
    M2SwitchThemeData? local,
    Future<void> Function(bool)? submit,
  }) => M2TestHost.build(
    RepaintBoundary(
      key: frame,
      child: Div(
        style: Style(
          width: 120,
          height: 80,
          bgColor: bg,
          alignment: .center,
          vars: {
            Tokens.currentBgColor: bg,
            Tokens.currentColor: bg == paper ? const Color(0xff232137) : const Color(0xfff7f4ff),
            ThemeType.secondary: ?accent,
            M2SwitchThemeData: ?theme,
          },
        ),
        child: M2Switch(
          value: value,
          disabled: disabled,
          onChanged: submit,
          themeData: local,
          style: fill == null ? null : Style(bgColor: fill),
        ),
      ),
    ),
    brightness: bg == paper ? .light : .dark,
  );

  // 横坐标 0 为实际滑块中心，正向沿着外露轨道。镜像时也反转像素中心的半像素偏移。
  Future<Color Function(int, int)> sample(WidgetTester t, {bool reverse = false, int scale = 1}) async {
    final node = t.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    final c = node.globalToLocal(t.getCenter(thumb)) * scale.toDouble();
    return (await t.runAsync(() async {
      final image = await node.toImage(pixelRatio: scale.toDouble());
      try {
        final data = (await image.toByteData())!;
        final stride = image.width;
        return (int dx, int dy) {
          final x = c.dx.floor() + (reverse ? -1 - dx * scale : dx * scale);
          final i = ((c.dy.floor() + dy * scale) * stride + x) * 4;
          return Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
        };
      } finally {
        image.dispose();
      }
    }))!;
  }

  double ratio(Color a, Color b) {
    final x = a.computeLuminance() + .05;
    final y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  testWidgets('默认 M2 与旧版一致：圆心到边缘没有描边，轨道按 32% / 54% 混色', (t) async {
    for (final (bg, on, knob, ink) in const [
      (paper, false, Color(0xfffafafa), Color(0xff232137)),
      (paper, true, Color(0xff6200ee), Color(0xff6200ee)),
      (night, false, Color(0xffbdbdbd), Color(0xfff7f4ff)),
      (night, true, Color(0xff887eb5), Color(0xff887eb5)),
    ]) {
      await t.pumpWidget(scene(value: on, bg: bg));
      await t.pumpAndSettle();
      final px = await sample(t, reverse: on, scale: 3);
      expect(px(0, 0), knob);
      // 9 在滑块内缘，11 在露出的轨道上：内外两种描边都不应出现。
      expect(px(9, 0), knob);
      expect(px(11, 0), isNot(bg));
      final expected = Color.alphaBlend(ink.withValues(alpha: on ? .54 : .32), bg);
      final rail = px(19, 0);
      for (final (actual, target) in [(rail.r, expected.r), (rail.g, expected.g), (rail.b, expected.b)]) {
        expect(actual, closeTo(target, 2 / 255), reason: '轨道 $bg $on');
      }
      final style = t.renderObject<RenderDiv>(face).committedResolvedStyle.box;
      expect(style.outline, isNull);
    }
  });

  testWidgets('系统高对比度：亮暗、同色、半透明及换底时，轨道与滑块之间保留清晰分界', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final (bg, accent, fill) in const <(Color, Color?, Color?)>[
      (paper, null, null),
      (night, null, null),
      (Color(0xff6200ee), Color(0xff6200ee), null),
      (Color(0xff757575), Color(0xff197070), null),
      (paper, Color(0x44ffcc66), null),
      (paper, Color(0xff252431), night),
    ]) {
      for (final on in [false, true]) {
        await t.pumpWidget(scene(value: on, bg: bg, accent: accent, fill: fill));
        await t.pumpAndSettle();
        final pixel = await sample(t, reverse: on);
        final surface = pixel(12, -20);
        final knob = pixel(0, 0);
        expect(surface, fill ?? bg);
        expect(ratio(pixel(14, 0), surface), greaterThanOrEqualTo(3), reason: '轨道 $bg $accent $on');
        // 亮底关态保留浅色中心，测圆周而非将白滑块误算作整块白底。
        expect(
          [ratio(knob, surface), ratio(pixel(-10, 0), surface)],
          contains(greaterThanOrEqualTo(3)),
          reason: '外轮廓 $bg $accent $on',
        );
        expect(ratio(knob, pixel(on ? 10 : 9, 0)), greaterThanOrEqualTo(3), reason: '内分界 $bg $accent $on');
      }
    }
  });

  testWidgets('高对比度下空格按住仍有独立焦点环，悬停与拖动反馈跟随滑块且不重建滑块', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(scene());
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    await t.sendKeyDownEvent(LogicalKeyboardKey.space);
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
    final held = await sample(t);
    expect(ratio(held(7, -14), paper), greaterThanOrEqualTo(3));
    expect(ratio(held(-10, 0), held(0, 0)), greaterThanOrEqualTo(3));
    await t.sendKeyUpEvent(LogicalKeyboardKey.space);
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(scene(bg: night));
    final start = t.getCenter(thumb);
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(start);
    await t.pumpAndSettle();
    final hover = await sample(t);
    expect(hover(0, -18), isNot(night));
    expect(hover(-18, -18), night);
    await mouse.down(start);
    await mouse.moveBy(const Offset(8, 0));
    await t.pump();
    final before = t.widget(face);
    await mouse.moveBy(const Offset(8, 0));
    await t.pump();
    expect(t.getCenter(thumb), start + const .new(16, 0));
    expect(t.widget(face), same(before));
    final drag = await sample(t);
    expect(drag(0, -18), isNot(hover(0, -18)));
    expect(ratio(drag(0, 0), drag(-10, 0)), greaterThanOrEqualTo(3));
    await mouse.up();
    await t.pumpAndSettle();
  }, variant: windows);

  testWidgets('禁用滑块不透出轨道；异步图标按自定义滑块色选前景，显式颜色优先', (t) async {
    for (final (bg, fill) in [(paper, null), (night, null), (paper, night), (night, paper)]) {
      await t.pumpWidget(scene(bg: bg, fill: fill, disabled: true));
      await t.pumpAndSettle();
      final dim = await sample(t);
      expect(dim(0, 0), dim(-6, 0));
      expect(ratio(dim(14, 0), fill ?? bg), inInclusiveRange(1.2, 3));
      expect(ratio(dim(0, 0), fill ?? bg), inInclusiveRange(1.6, 4));
    }
    const track = Color(0xff027397);
    const custom = Color(0xff009933);
    for (final explicit in [false, true]) {
      final wait = Completer<void>();
      await t.pumpWidget(
        scene(
          value: true,
          submit: (_) => wait.future,
          theme: const M2SwitchThemeData(
            trackStyle: Style(onSelected: Style(bgColor: track)),
          ),
          local: M2SwitchThemeData(
            thumbStyle: Style(
              // 显式清除海拔投影，才能逐通道验证下方轨道原色与按压叠色。
              onSelected: .new(bgColor: paper, iconColor: explicit ? custom : null, boxShadow: const []),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // 距圆心 20 的轨道位置仍在波纹内。
      final idle = await sample(t, reverse: true);
      expect(idle(20, 0), track);
      await t.tap(find.byType(M2Switch));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      final pressed = await sample(t, reverse: true);
      expect(pressed(20, 0), isNot(track));
      await t.pump(const Duration(milliseconds: 300));
      final pixel = await sample(t, reverse: true);
      expect(pixel(20, 0), track);
      final glyph = find.descendant(of: find.byType(LoadingWidget), matching: find.byType(Div)).last;
      final color = t.renderObject<RenderDiv>(glyph).committedResolvedStyle.inheritedBox.iconColor;
      expect(color, explicit ? custom : const Color(0xff000000));
      wait.complete();
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
    }
  });
}
