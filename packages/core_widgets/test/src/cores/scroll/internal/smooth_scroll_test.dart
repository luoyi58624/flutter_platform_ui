import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

Widget _app(ScrollDriver controller) => Directionality(
  textDirection: .ltr,
  child: ScrollConfiguration(
    behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
    child: Div(
      style: .new(alignment: .center),
      child: Div(
        style: .new(width: 300, height: 400),
        child: Scroll.virtual(
          key: ValueKey('smooth-scroll'),
          controller: controller,
          physics: .clamp,
          segments: [SizedBox(child: Div(style: .new(height: 1800)))],
        ),
      ),
    ),
  ),
);

Future<void> _wheel(WidgetTester tester, double delta, {int ms = 0}) => tester.sendEventToBinding(
  PointerScrollEvent(
    position: tester.getCenter(find.byKey(ValueKey('smooth-scroll'))),
    scrollDelta: .new(0, delta),
    timeStamp: .new(milliseconds: ms),
  ),
);

void main() {
  final windows = TargetPlatformVariant.only(.windows);
  testWidgets('嵌套的官方子列表不误用 ScrollHostPosition', (tester) async {
    final outer = ScrollDriver();
    final inner = ScrollController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Div(
          style: .new(height: 400),
          child: Scroll(
            controller: outer,
            children: [
              Div(
                style: .new(height: 240),
                child: Scrollable(
                  controller: inner,
                  viewportBuilder: (_, offset) => Viewport(
                    offset: offset,
                    slivers: [
                      MountedSliver(
                        itemCount: 50,
                        itemBuilder: (context, index) => Div(style: .new(height: 36), child: Text('Row $index')),
                      ),
                    ],
                  ),
                ),
              ),
              Div(style: .new(height: 500)),
            ],
          ),
        ),
      ),
    );
    expect(inner.position, isNot(isA<ScrollHostPosition>()));
    expect(outer.position, isA<ScrollHostPosition>());
  });

  testWidgets('Windows 默认滚轮在真实位置上逐帧变化并累积连滚目标', (tester) async {
    final controller = ScrollDriver(initialPixels: 140);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    expect(controller.position, isA<ScrollHostPosition>());
    expect(controller.offset, closeTo(140, 0.01));

    await _wheel(tester, 120);
    await tester.pump();
    await tester.pump(.new(milliseconds: 16));
    expect(controller.offset, inExclusiveRange(140, 260));

    await _wheel(tester, 120, ms: 50);
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(440, 0.01));
  }, variant: windows);

  testWidgets('Android 的滚轮直接更新位置', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 120);
    await tester.pump();
    expect(controller.offset, closeTo(120, 0.01));
  }, variant: TargetPlatformVariant.only(.android));

  testWidgets('滚轮动画进行中 jumpTo 接管活动，不允许旧目标回写', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 400);
    await tester.pump();
    await tester.pump(.new(milliseconds: 16));
    expect(controller.offset, inExclusiveRange(0, 400));
    controller.jumpTo(800);
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(800, 0.01));
  }, variant: windows);
}
