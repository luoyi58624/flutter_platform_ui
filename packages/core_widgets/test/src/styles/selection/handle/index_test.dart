import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('各平台句柄图形可以独立布局，绘制尺寸、颜色和锚点与选区一致', (tester) async {
    final builder = const SelectionStyle().handleBuilder!;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    const color = Color(0xffaa0011);
    for (final direction in SelectionHandleDirection.values) {
      late SelectionHandleSpec spec;
      await tester.pumpWidget(
        Center(
          child: Builder(
            builder: (context) {
              spec = builder(context, direction: direction, color: color, stemLength: 30)!;
              return spec.child;
            },
          ),
        ),
      );
      final handle = find.byWidget(spec.child);
      expect(tester.getSize(handle), spec.size);
      expect(spec.anchor, switch (direction) {
        .center => const Offset(11, 0),
        .left => ios ? const Offset(6, 40.5) : const Offset(22, 0),
        .right => ios ? const Offset(6, 30) : Offset.zero,
      });
      final painter = tester.renderObject(handle);
      if (ios && direction != .center) {
        expect(spec.size, const Size(12, 40.5));
        expect(
          painter,
          paints
            ..rect(color: color)
            ..circle(color: color),
        );
      } else {
        expect(spec.size, direction == .center ? const Size(22, 11 * (math.sqrt2 + 1)) : const Size.square(22));
        expect(
          painter,
          paints
            ..circle(color: color)
            ..rect(color: color),
        );
      }
    }
  }, variant: TargetPlatformVariant.all());
}
