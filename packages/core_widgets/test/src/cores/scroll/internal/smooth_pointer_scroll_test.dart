import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ScrollState> mount(WidgetTester tester) async {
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
    return controller.currentState!;
  }

  Future<void> wheel(WidgetTester tester, double delta) => tester.sendEventToBinding(
    PointerScrollEvent(position: tester.getCenter(find.byType(Scroll)), scrollDelta: .new(0, delta)),
  );

  for (final platform in TargetPlatform.values) {
    testWidgets('仅 Windows 启用平滑滚轮 · ${platform.name}', (tester) async {
      final state = await mount(tester);
      await wheel(tester, 120);
      expect(state.offset, platform == .windows ? 0 : 120);
      await tester.pumpAndSettle();
      expect(state.offset, closeTo(120, .01));
    }, variant: TargetPlatformVariant.only(platform));
  }

  testWidgets('滚轮大步长平滑滚动，触控板小步长立即生效', (tester) async {
    final state = await mount(tester);
    await wheel(tester, 120);
    expect(state.offset, 0);
    await tester.pumpAndSettle();
    expect(state.offset, closeTo(120, .01));
    await wheel(tester, 5);
    expect(state.offset, closeTo(125, .01));
    await tester.pump(const .new(milliseconds: 100));
  }, variant: TargetPlatformVariant.only(.windows));
}
