import 'dart:ui' as ui;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

import 'support/host.dart';

void main() {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance() + .05;
    final y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  testWidgets('显式指定按压态时，波纹沿用调用方的当前颜色', (tester) async {
    const ink = Color(0xff3179eb);
    await tester.pumpWidget(
      M2TestHost.build(
        M2Button(
          variant: .text,
          onTap: (_) {},
          style: const Style(
            onTap: Style(color: ink, vars: {Tokens.currentColor: ink}),
          ),
          child: '保存',
        ),
      ),
    );
    final press = await tester.startGesture(tester.getCenter(find.byType(M2Button)));
    await tester.pump();
    final wave = find.byWidgetPredicate(
      (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
    );
    expect(tester.widget<Div>(wave).style!.bgColor, ink);
    await press.up();
    await tester.pumpAndSettle();
  });

  testWidgets('文字和描边按钮在悬停、按压峰值和余波中保持可读且有反馈', (tester) async {
    for (final (mode, bg) in const [
      (Brightness.light, Color(0xffffffff)),
      (Brightness.dark, Color(0xff252525)),
      // 透明面板和遮罩合成后的真实底色，以及接近黑白前景切换点的灰色。
      (Brightness.light, Color(0xff4e4e4e)),
      (Brightness.dark, Color(0xff837f7a)),
      (Brightness.light, Color(0xff777777)),
    ]) {
      final frame = GlobalKey();
      await tester.pumpWidget(
        M2TestHost.build(
          RepaintBoundary(
            key: frame,
            child: Div(
              style: Style(width: 200, height: 48, bgColor: bg, vars: {Tokens.currentBgColor: bg}),
              child: Row(
                children: [
                  for (final variant in [ComponentVariant.text, ComponentVariant.outline])
                    M2Button(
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

      // 读按钮正中两个字母的实心像素和紧邻的波纹底色，不把描边当成文字。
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
        var ratio = 1.0;
        for (var y = 16; y < 33; y++) {
          for (var x = 35; x < 65; x++) {
            final value = contrast(at(x, y), paper);
            if (value > ratio) ratio = value;
          }
        }
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$mode $bg $index $phase $paper');
        return paper;
      }

      final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      for (final i in [0, 1]) {
        final center = tester.getCenter(find.byType(M2Button).at(i));
        expect(await sample(i, '初始'), bg);
        await mouse.moveTo(center);
        await tester.pumpAndSettle();
        final hover = await sample(i, '悬停');
        expect(hover, isNot(bg));
        await mouse.down(center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 160));
        expect(await sample(i, '按压'), isNot(hover));
        await mouse.up();
        await tester.pump(const Duration(milliseconds: 110));
        await sample(i, '松开');
        await tester.pumpAndSettle();
        expect(await sample(i, '余波消失'), hover);
      }
      await mouse.removePointer();
      await tester.pumpAndSettle();
    }
  });
}
