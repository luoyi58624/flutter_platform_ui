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
  Future<Color Function(int, int)> sample(WidgetTester t, {bool reverse = false}) async {
    final node = t.renderObject<RenderRepaintBoundary>(find.byKey(frame));
    final c = node.globalToLocal(t.getCenter(thumb));
    return (await t.runAsync(() async {
      final image = await node.toImage();
      try {
        final data = (await image.toByteData())!;
        final stride = image.width;
        return (int dx, int dy) {
          final i = ((c.dy.floor() + dy) * stride + c.dx.floor() + (reverse ? -1 - dx : dx)) * 4;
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

  testWidgets('亮暗、同色、半透明及换底：端帽和滑块均可辨，轨道与滑块之间有清晰分界', (t) async {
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

  testWidgets('空格按住仍有独立焦点环，悬停与拖动反馈跟随滑块且不重建滑块', (t) async {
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
    expect(t.getCenter(thumb), start + const Offset(14, 0));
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
              onSelected: Style(bgColor: paper, iconColor: explicit ? custom : null),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      // 紧凑轨道完全落在半径 22 的按压圆内。取远离滑块阴影的端帽，
      // 分别检查原色、按压叠色和淡出后恢复的原色。
      final idle = await sample(t, reverse: true);
      expect(idle(18, 0), track);
      await t.tap(find.byType(M2Switch));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      final pressed = await sample(t, reverse: true);
      expect(pressed(18, 0), isNot(track));
      await t.pump(const Duration(milliseconds: 300));
      final pixel = await sample(t, reverse: true);
      expect(pixel(18, 0), track);
      final glyph = find.descendant(of: find.byType(LoadingWidget), matching: find.byType(Div)).last;
      final color = t.renderObject<RenderDiv>(glyph).committedResolvedStyle.inheritedBox.iconColor;
      expect(color, explicit ? custom : const Color(0xff000000));
      wait.complete();
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
    }
  });
}
