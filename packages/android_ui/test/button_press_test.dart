import 'dart:ui' as ui;

import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  testWidgets('扩展热区不改变按钮宽度与视觉高度，边缘激活一次，禁用时不激活', (tester) async {
    var count = 0;
    for (final (width, expected) in [(null, 200.0), (96.0, 96.0), ('70%', 140.0)]) {
      for (final disabled in [false, true]) {
        await tester.pumpWidget(
          AndroidTestHost.build(
            SizedBox(
              width: 200,
              child: Center(
                child: AndroidButton(
                  block: true,
                  minTapHeight: 52,
                  style: .new(width: width, height: 36),
                  onTap: (_) => count++,
                  disabled: disabled,
                  child: '保存',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final target = find.byType(AndroidButton);
        final face = find
            .descendant(of: target, matching: find.byWidgetPredicate((w) => w is Div && w.style?.borderRadius != null))
            .first;
        expect(tester.getSize(target), Size(expected, 52), reason: '$width');
        expect(tester.getSize(face), Size(expected, 36));
        expect(tester.getCenter(face), tester.getCenter(target));
        expect(tester.getSemantics(find.byType(Button)).rect.size, Size(expected, 52));
        final before = count;
        await tester.tapAt(tester.getCenter(target) + const .new(0, 25));
        await tester.pumpAndSettle();
        expect(count, before + (disabled ? 0 : 1));
      }
    }
  });

  testWidgets('175% 下从热区下沿按住，波纹只画在 36 高的圆角内，边缘保留过渡像素', (tester) async {
    final frame = GlobalKey();
    await tester.pumpWidget(
      AndroidTestHost.build(
        RepaintBoundary(
          key: frame,
          child: Div(
            style: const .new(width: 80, height: 60, bgColor: .new(0xffffffff), alignment: .center),
            child: AndroidButton(type: .primary, variant: .text, minTapHeight: 48, onTap: (_) {}, child: 'OK'),
          ),
        ),
      ),
    );
    final press = await tester.startGesture(tester.getCenter(find.byType(AndroidButton)) + const .new(0, 23));
    await tester.pump();
    await tester.pump(const .new(milliseconds: 350));
    final node = frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await node.toImage(pixelRatio: 1.75);
      try {
        final bytes = (await image.toByteData(format: .rawRgba))!;
        int green(int x, int y) => bytes.getUint8((y * image.width + x) * 4 + 1);
        // 80×60 的画布上，64×36 的视觉盒从 (14, 21) 到 (126, 84)，不包括右边和下边。
        final inside = green(31, 52);
        expect(inside, lessThan(220));
        expect([green(14, 21), green(31, 20), green(31, 84)], everyElement(255));
        expect([green(31, 21), green(31, 83)], everyElement(inside));
        final corner = [
          for (var y = 21; y < 31; y++)
            for (var x = 14; x < 24; x++) green(x, y),
        ];
        expect(corner.where((g) => g > inside + 3 && g < 252).length, greaterThan(4));
      } finally {
        image.dispose();
      }
    });
    await press.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('显式指定按压态时，波纹沿用调用方的当前颜色', (tester) async {
    const ink = Color(0xff3179eb);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidButton(
          variant: .text,
          onTap: (_) {},
          style: const Style(
            onTap: Style(color: ink, vars: {Tokens.currentColor: ink}),
          ),
          child: '保存',
        ),
      ),
    );
    final press = await tester.startGesture(tester.getCenter(find.byType(AndroidButton)));
    await tester.pump();
    final wave = find.byWidgetPredicate(
      (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
    );
    expect(tester.widget<Div>(wave).style!.bgColor, ink);
    await press.up();
    await tester.pumpAndSettle();
  });

  testWidgets('文字和描边按钮始终使用主题原色，悬停和波纹只叠加底色', (tester) async {
    for (final (mode, bg, primary) in const [
      (Brightness.light, Color(0xffffffff), null),
      (Brightness.dark, Color(0xff252525), null),
      // 灰色面板不改变语义色。
      (Brightness.light, Color(0xff4e4e4e), null),
      (Brightness.dark, Color(0xff837f7a), null),
      (Brightness.light, Color(0xff777777), null),
      // 主题显式指定同色或半透明色时，不能擅自替换成黑白。
      (Brightness.light, Color(0xfffafafa), Color(0xfffafafa)),
      (Brightness.dark, Color(0xff161616), Color(0x05ffffff)),
    ]) {
      final frame = GlobalKey();
      await tester.pumpWidget(
        AndroidTestHost.build(
          RepaintBoundary(
            key: frame,
            child: Div(
              style: .new(
                width: 200,
                height: 48,
                bgColor: bg,
                vars: {Tokens.currentBgColor: bg, ThemeType.primary: ?primary},
              ),
              child: Row(
                children: [
                  for (final variant in const <ComponentVariant>[.text, .outline])
                    AndroidButton(
                      type: .primary,
                      variant: variant,
                      style: const Style(width: 100, height: 48),
                      onTap: (_) {},
                      child: 'OK',
                    ),
                ],
              ),
            ),
          ),
          brightness: mode,
        ),
      );
      final node = frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ink = Div.of(tester.element(find.byType(AndroidButton).first)).primary;

      // 分别取测试字体第一个字的实心像素和相邻底色，排除描边。
      Future<Color> sample(int index, String phase) async {
        final bytes = (await tester.runAsync(() async {
          final image = await node.toImage();
          try {
            return await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          } finally {
            image.dispose();
          }
        }))!;
        Color at(int x, int y) {
          final offset = 4 * (200 * y + x + index * 100);
          return Color.fromARGB(255, bytes.getUint8(offset), bytes.getUint8(offset + 1), bytes.getUint8(offset + 2));
        }

        final paper = at(30, 24);
        expect(
          at(43, 24),
          isSameColorAs(.alphaBlend(ink, paper), threshold: 2 / 255),
          reason: '$mode $bg $index $phase',
        );
        return paper;
      }

      final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      for (final i in [0, 1]) {
        final center = tester.getCenter(find.byType(AndroidButton).at(i));
        expect(await sample(i, '初始'), bg);
        await mouse.moveTo(center);
        await tester.pumpAndSettle();
        final hover = await sample(i, '悬停');
        expect(hover, isSameColorAs(.alphaBlend(ink.withValues(alpha: ink.a * .04), bg), threshold: 2 / 255));
        await mouse.down(center);
        await tester.pump();
        await tester.pump(const .new(milliseconds: 160));
        final pressed = await sample(i, '按压');
        // 旧版 ElButton 的纯色区实测：4% 悬停上叠加 25% 波纹，不能降到只比悬停稍深。
        final Color reference = switch (bg.toARGB32()) {
          0xffffffff => const .new(0xffd3b8fa),
          0xff252525 => const .new(0xff47264c),
          _ => .alphaBlend(ink.withValues(alpha: ink.a * .25), hover),
        };
        expect(pressed, isSameColorAs(reference, threshold: 2 / 255));
        await mouse.up();
        await tester.pump(const .new(milliseconds: 110));
        await sample(i, '松开');
        await tester.pumpAndSettle();
        expect(await sample(i, '余波消失'), hover);
      }
      await mouse.removePointer();
      await tester.pumpAndSettle();
    }
  });
}
