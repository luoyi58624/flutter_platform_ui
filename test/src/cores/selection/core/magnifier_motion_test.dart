import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';

MagnifierInfo _info(double x, double y, {double width = 100}) => MagnifierInfo(
  globalGesturePosition: Offset(x, y),
  caretRect: Rect.fromLTWH(x, y, 2, 20),
  currentLineBoundaries: Rect.fromLTWH(x, y, width, 20),
  fieldBounds: Rect.fromLTWH(0, 0, width, 400),
);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform首帧定位、按轴平滑、连续目标续接并在隐藏后重置', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final input = ValueNotifier<MagnifierInfo?>(_info(0, 0));
      addTearDown(input.dispose);
      MagnifierInfo? shown;
      await tester.pumpWidget(
        ValueListenableBuilder<MagnifierInfo?>(
          valueListenable: input,
          builder: (context, info, _) => SelectionMagnifierMotion(
            info: info,
            duration: Duration(milliseconds: platform == TargetPlatform.iOS ? 45 : 100),
            curve: platform == TargetPlatform.iOS ? Curves.linear : Curves.easeOut,
            trackHorizontal: platform == TargetPlatform.iOS,
            builder: (context, info) {
              shown = info;
              return const Div(style: Style(width: 0, height: 0));
            },
          ),
        ),
      );
      expect(shown!.globalGesturePosition, Offset.zero);

      input.value = _info(100, 100, width: 180);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final middle = shown!.globalGesturePosition;
      expect(middle.dy, inExclusiveRange(0, 100));
      expect(middle.dx, platform == TargetPlatform.android ? 100 : inExclusiveRange(0, 100));
      expect(shown!.currentLineBoundaries.width, 180);
      expect(shown!.fieldBounds.width, 180);

      // 只更新尺寸，不能把原本即将完成的跟随重新计时。
      input.value = _info(100, 100, width: 200);
      await tester.pump();
      expect(shown!.globalGesturePosition, middle);
      await tester.pump(Duration(milliseconds: platform == TargetPlatform.android ? 80 : 25));
      expect(shown!.globalGesturePosition, const Offset(100, 100));
      expect(shown!.currentLineBoundaries.width, 200);

      input.value = _info(200, 200);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final moving = shown!.globalGesturePosition;
      input.value = _info(300, 300);
      await tester.pump();
      expect(shown!.globalGesturePosition.dy, closeTo(moving.dy, 0.001));
      expect(shown!.globalGesturePosition.dx, platform == TargetPlatform.android ? 300 : closeTo(moving.dx, 0.001));
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown!.globalGesturePosition, const Offset(300, 300));

      input.value = null;
      await tester.pump();
      expect(shown, isNull);
      input.value = _info(800, 700);
      await tester.pump();
      expect(shown!.globalGesturePosition, const Offset(800, 700));
      expect(tester.takeException(), isNull);
    });
  }
}
