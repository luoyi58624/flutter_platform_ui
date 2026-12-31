import 'package:core_widgets/cores.dart' show Div, EventEngin, NoScrollbar, Scroll, Scrollbar;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  final bar = find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is ScrollbarPainter);

  Future<void> mount(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      EventEngin.root(
        child: Directionality(
          textDirection: .ltr,
          child: Center(child: SizedBox(width: 240, height: 200, child: child)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('独立根下的条带按下即独占，拖出条带及取消都不带动外层 Scroll', (tester) async {
    final inner = ScrollController(), outer = ScrollController();
    addTearDown(inner.dispose);
    addTearDown(outer.dispose);
    var downs = 0;
    await mount(
      tester,
      Scroll(
        controller: outer,
        scrollbar: const NoScrollbar(),
        children: [
          SizedBox(
            height: 200,
            child: Div(
              event: Event(onPointerDown: (_) => downs++),
              child: Scroll.single(
                controller: inner,
                scrollbar: const Scrollbar(alwaysVisible: true),
                child: const SizedBox(height: 1000),
              ),
            ),
          ),
          const SizedBox(height: 1000),
        ],
      ),
    );
    inner.jumpTo(400);
    await tester.pump();
    final drag = await tester.startGesture(tester.getRect(bar).centerRight - const Offset(3, 0));
    expect(downs, 0);
    await drag.moveBy(const Offset(-90, -40));
    expect(inner.offset, closeTo(200, .01));
    expect(outer.offset, 0);
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(inner.position.isScrollingNotifier.value, isFalse);
    expect(outer.offset, 0);
    await tester.tapAt(tester.getCenter(bar));
    expect(downs, 1, reason: '正文命中仍可向外传播');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根悬停唤出轨道，滚轮仅应答一次，禁用后滑块让出正文点击', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    var taps = 0;
    Future<void> show(Scrollbar config) => mount(
      tester,
      Scroll.single(
        controller: controller,
        scrollbar: config,
        child: SizedBox(
          height: 1000,
          child: Div(event: Event(onTap: (_) => taps++)),
        ),
      ),
    );
    await show(const Scrollbar(activeThickness: 10));
    final painter = tester.widget<CustomPaint>(bar).foregroundPainter! as ScrollbarPainter;
    final thumb = tester.getTopRight(bar) + const Offset(-3, 16);
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(thumb);
    await tester.pumpAndSettle();
    expect(painter.fadeoutOpacityAnimation.value, 1);
    expect(painter.thickness, 10);
    final replies = <bool>[];
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: thumb,
        kind: .mouse,
        scrollDelta: const Offset(0, 40),
        onRespond: ({required bool allowPlatformDefault}) => replies.add(allowPlatformDefault),
      ),
    );
    await tester.pumpAndSettle();
    expect(replies, [false]);
    expect(controller.offset, closeTo(40, .01));
    await show(const Scrollbar(alwaysVisible: true, interactive: false));
    await mouse.down(thumb);
    await mouse.up();
    await tester.pump();
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
