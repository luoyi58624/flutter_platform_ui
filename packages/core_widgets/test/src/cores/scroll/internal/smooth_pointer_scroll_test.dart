import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/scroll/internal/smooth_pointer_scroll.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final platform in TargetPlatform.values) {
    testWidgets('仅 Windows 启用平滑滚轮 · ${platform.name}', (tester) async {
      expect(SmoothPointerScrollController.isSupported, platform == TargetPlatform.windows);
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('滚轮大步长平滑滚动，触控板小步长立即生效', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Scrollable(
          controller: controller,
          viewportBuilder: (_, offset) => Viewport(
            offset: offset,
            slivers: [const SliverToBoxAdapter(child: Div(style: Style(height: 2000)))],
          ),
        ),
      ),
    );
    final smooth = SmoothPointerScrollController(controller.position as ScrollPositionWithSingleContext);
    addTearDown(smooth.dispose);
    smooth.applyPointerScroll(const PointerScrollEvent(scrollDelta: Offset(0, 120)), 120);
    expect(controller.offset, 0);
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(120, .01));
    smooth.applyPointerScroll(const PointerScrollEvent(scrollDelta: Offset(0, 5)), 5);
    expect(controller.offset, closeTo(125, .01));
    await tester.pump(const Duration(milliseconds: 100));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
