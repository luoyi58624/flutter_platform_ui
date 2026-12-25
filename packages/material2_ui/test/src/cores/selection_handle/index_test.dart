import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';

void main() {
  testWidgets('默认句柄按平台选择样式，光标使用居中水滴', (tester) async {
    await tester.pumpWidget(const Center(child: SelectionHandle()));
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    expect(
      SelectionHandle.defaultStyle,
      same(ios ? const MaterialSelectionHandleStyle.ios() : const MaterialSelectionHandleStyle.android()),
    );
    expect(tester.getSize(find.byType(SelectionHandle)), const Size(22, 11 * (math.sqrt2 + 1)));
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('桌面端默认隐藏，可以显式指定内置样式', (tester) async {
    await tester.pumpWidget(const Center(child: SelectionHandle()));
    expect(tester.getSize(find.byType(SelectionHandle)), Size.zero);
    await tester.pumpWidget(
      const Center(
        child: SelectionHandle(direction: .left, style: MaterialSelectionHandleStyle.android()),
      ),
    );
    expect(tester.getSize(find.byType(SelectionHandle)), const Size.square(22));
  }, variant: TargetPlatformVariant.desktop());

  for (final ios in [false, true]) {
    testWidgets('${ios ? "iOS" : "Android"} 独立放置左右句柄和居中把手，锚点与绘制尺寸一致', (tester) async {
      final style = ios ? const MaterialSelectionHandleStyle.ios() : const MaterialSelectionHandleStyle.android();
      const color = Color(0xffaa0011);
      await tester.pumpWidget(
        Center(
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              for (final direction in SelectionHandleDirection.values)
                SelectionHandle(
                  key: ValueKey(direction),
                  style: style,
                  direction: direction,
                  stemLength: 30,
                  color: color,
                ),
            ],
          ),
        ),
      );
      for (final direction in SelectionHandleDirection.values) {
        final handle = find.byKey(ValueKey(direction));
        final spec = style.build(tester.element(handle), direction: direction, color: color, stemLength: 30)!;
        expect(tester.getSize(handle), spec.size);
        expect(spec.anchor, switch (direction) {
          .center => const Offset(11, 0),
          .left => ios ? const Offset(6, 40.5) : const Offset(22, 0),
          .right => ios ? const Offset(6, 30) : Offset.zero,
        });
        if (direction != .center) {
          expect(spec.size, ios ? const Size(12, 40.5) : const Size.square(22));
          final painter = tester.renderObject(find.descendant(of: handle, matching: find.byType(CustomPaint)));
          if (ios) {
            expect(
              painter,
              paints
                ..rect(color: color)
                ..circle(color: color),
            );
          } else {
            expect(
              painter,
              paints
                ..circle(color: color)
                ..rect(color: color),
            );
          }
        }
      }
    });
  }
}
