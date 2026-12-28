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
    FutureOr<void> Function(bool)? submit,
    TextDirection direction = .ltr,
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
    direction: direction,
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

  testWidgets('20dp 滑钮有紧贴的软投影，不应在下方拖出长尾', (t) async {
    final previous = debugDisableShadows;
    try {
      debugDisableShadows = false;
      await t.pumpWidget(scene());
      await t.pumpAndSettle();
      final px = await sample(t, scale: 3);
      expect(px(0, 12).r, lessThan(.98));
      expect(px(0, 20).r, greaterThan(.99));
    } finally {
      debugDisableShadows = previous;
    }
  });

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

  testWidgets('拖动当帧按真实行程混合滑块和轨道，回拖、取消和松手从当前色继续', (t) async {
    const off = Color(0xffeeeeee);
    const on = Color(0xff2222ee);
    const colors = M2SwitchThemeData(
      trackStyle: .new(
        bgColor: .new(0xffff0000),
        onSelected: .new(bgColor: .new(0xff0000ff)),
      ),
      thumbStyle: .new(
        bgColor: off,
        onSelected: .new(bgColor: on),
        boxShadow: [],
      ),
    );
    for (final direction in TextDirection.values) {
      final calls = <bool>[];
      await t.pumpWidget(scene(local: colors, direction: direction, submit: calls.add));
      final start = t.getCenter(thumb);
      final sign = direction == .ltr ? 1 : -1;

      Future<Color> check(double fraction, int dx) async {
        final pixel = await sample(t, scale: 3);
        expect(t.getCenter(thumb).dx, closeTo(start.dx + sign * 24 * fraction, .01));
        final expected = Color.lerp(off, on, fraction)!;
        expect(pixel(0, 0).r, closeTo(expected.r, 2 / 255));
        return pixel(sign * dx, 0);
      }

      final touch = await t.startGesture(start);
      await touch.moveTo(start + Offset(sign * 6.0, 0));
      await t.pump();
      final early = await check(.25, 14);
      await touch.moveTo(start + Offset(sign * 18.0, 0));
      await t.pump();
      final late = await check(.75, -14);
      // 按住时另有半透明圆形反馈盖在轨道上，检查通道变化而非假定其透明度。
      expect(early.r - late.r, greaterThan(.3));
      expect(late.b - early.b, greaterThan(.3));
      await touch.moveTo(start + Offset(sign * 12.0, 0));
      await t.pump();
      await check(.5, 0);
      final forward = await sample(t, scale: 4);
      await touch.cancel();
      await t.pump();
      await check(.5, 0);
      await t.pumpAndSettle();
      await check(0, 14);
      expect(calls, isEmpty);

      final commit = await t.startGesture(start);
      await commit.moveBy(Offset(sign * 18.0, 0));
      await t.pump();
      expect(calls, isEmpty);
      await commit.up();
      await t.pump();
      await check(.75, -14);
      await t.pumpAndSettle();
      await check(1, -14);
      expect(calls, [true]);
      final back = await t.startGesture(t.getCenter(thumb));
      await back.moveBy(Offset(-sign * 12.0, 0));
      await t.pump();
      await check(.5, 0);
      final reverse = await sample(t, scale: 4);
      expect(reverse(0, -16), forward(0, -16), reason: '同一进度的光晕不应取决于从哪一端起拖');
      expect(reverse(11, 0), forward(11, 0));
      await back.up();
      await t.pumpAndSettle();
      await check(1, -14);
      expect(calls, [true], reason: '恰好在中点松手不提交');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('轨道和滑块的主题透明度仍作用于实际填色，选中时使用对应的透明度', (t) async {
    await t.pumpWidget(
      scene(
        local: const .new(
          trackStyle: .new(opacity: 0),
          thumbStyle: .new(
            bgColor: .new(0xff000000),
            opacity: .5,
            boxShadow: [],
            onSelected: .new(bgColor: .new(0xff000000), opacity: 1),
          ),
        ),
      ),
    );
    final idle = await sample(t, scale: 3);
    expect(idle(19, 0), paper);
    expect(idle(0, 0).r, closeTo(.5, 2 / 255));
    final drag = await t.startGesture(t.getCenter(thumb));
    await drag.moveBy(const .new(12, 0));
    await t.pump();
    final middle = await sample(t, scale: 3);
    // 没有轨道和投影时，半程的黑色滑块应透出下方光晕的四分之一。
    expect(middle(0, 0).r, closeTo(middle(0, -16).r * .25, 2 / 255));
    await drag.moveBy(const .new(6, 0));
    await t.pump();
    await drag.up();
    await t.pumpAndSettle();
    expect((await sample(t))(0, 0), const Color(0xff000000));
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
