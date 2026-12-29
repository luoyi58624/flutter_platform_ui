import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/scroll.dart' show ScrollInternals;
import 'package:core_widgets/src/cores/scroll/position.dart' show SmoothPointerScrollController;
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final platform in TargetPlatform.values) {
    testWidgets('仅 Windows 启用平滑滚轮 · ${platform.name}', (tester) async {
      expect(SmoothPointerScrollController.isSupported, platform == .windows);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('滚轮大步长平滑滚动，触控板小步长立即生效', (tester) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Scroll(
          key: controller,
          children: [const Div(style: .new(height: 2000))],
        ),
      ),
    );
    final smooth = SmoothPointerScrollController(controller.currentState!.position);
    addTearDown(smooth.dispose);
    smooth.applyPointerScroll(const .new(scrollDelta: .new(0, 120)), 120);
    expect(controller.currentState!.offset, 0);
    await tester.pumpAndSettle();
    expect(controller.currentState!.offset, closeTo(120, .01));
    smooth.applyPointerScroll(const .new(scrollDelta: .new(0, 5)), 5);
    expect(controller.currentState!.offset, closeTo(125, .01));
    await tester.pump(const .new(milliseconds: 100));
  }, variant: TargetPlatformVariant.only(.windows));
}
