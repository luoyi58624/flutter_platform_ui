import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';

Widget _app(ScrollController controller) => Directionality(
  textDirection: TextDirection.ltr,
  child: ScrollConfiguration(
    behavior: ScrollBehavior().copyWith(scrollbars: false, overscroll: false),
    child: Div(
      style: Style(alignment: Alignment.center),
      child: Div(
        style: Style(width: 300, height: 400),
        child: Scroll.sliver(
          key: ValueKey('smooth-scroll'),
          controller: controller,
          physics: ClampingScrollPhysics(),
          slivers: [SliverToBoxAdapter(child: Div(style: Style(height: 1800)))],
        ),
      ),
    ),
  ),
);

Future<void> _wheel(WidgetTester tester, double delta, {int ms = 0}) => tester.sendEventToBinding(
  PointerScrollEvent(
    position: tester.getCenter(find.byKey(ValueKey('smooth-scroll'))),
    scrollDelta: Offset(0, delta),
    timeStamp: Duration(milliseconds: ms),
  ),
);

void main() {
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);
  testWidgets('嵌套的官方子列表不误用 ScrollHostPosition', (tester) async {
    final outer = ScrollController();
    final inner = ScrollController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Div(
          style: Style(height: 400),
          child: Scroll(
            controller: outer,
            children: [
              Div(
                style: Style(height: 240),
                child: Scrollable(
                  controller: inner,
                  viewportBuilder: (_, offset) => Viewport(
                    offset: offset,
                    slivers: [
                      MountedSliver(
                        itemCount: 50,
                        itemBuilder: (context, index) => Div(style: Style(height: 36), child: Text('Row $index')),
                      ),
                    ],
                  ),
                ),
              ),
              Div(style: Style(height: 500)),
            ],
          ),
        ),
      ),
    );
    expect(inner.position, isNot(isA<ScrollHostPosition>()));
    expect(outer.position, isA<ScrollHostPosition>());
  });

  testWidgets('Windows 默认滚轮在真实位置上逐帧变化并累积连滚目标', (tester) async {
    final controller = ScrollController(initialScrollOffset: 140);
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    expect(controller.position, isA<ScrollHostPosition>());
    expect(controller.offset, closeTo(140, 0.01));

    await _wheel(tester, 120);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 16));
    expect(controller.offset, inExclusiveRange(140, 260));

    await _wheel(tester, 120, ms: 50);
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(440, 0.01));
  }, variant: windows);

  testWidgets('Android 的滚轮直接更新位置', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 120);
    await tester.pump();
    expect(controller.offset, closeTo(120, 0.01));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('滚轮动画进行中 jumpTo 接管活动，不允许旧目标回写', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(controller));
    await _wheel(tester, 400);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 16));
    expect(controller.offset, inExclusiveRange(0, 400));
    controller.jumpTo(800);
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(800, 0.01));
  }, variant: windows);
}
