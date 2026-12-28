import 'package:core_widgets/cores.dart' show ScrollDriver, Div, EventEngin, NoScrollbar, Scroll, Scrollbar;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as native show MouseRegion;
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

  testWidgets('鼠标拖出滑块不激活正文或相邻区域，松手后只恢复落点的悬停和光标', (tester) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    var enters = 0, other = 0;
    await mount(
      tester,
      Row(
        children: [
          Expanded(
            child: Scroll.single(
              controller: controller,
              scrollbar: const .new(alwaysVisible: true),
              child: SizedBox(
                height: 1000,
                child: Div(
                  event: .new(cursor: SystemMouseCursors.click, onPointerEnter: (_) => enters++),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: native.MouseRegion(cursor: SystemMouseCursors.text, onEnter: (_) => other++),
          ),
        ],
      ),
    );
    final bounds = tester.getRect(bar);
    final thumb = bounds.topRight + const Offset(-3, 10);
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    final tracker = tester.binding.mouseTracker;
    await mouse.addPointer(location: thumb);
    await mouse.down(thumb);
    for (final point in [bounds.center, bounds.centerRight + const Offset(20, 0), bounds.center]) {
      await mouse.moveTo(point);
      await tester.pump();
      expect((enters, other), (0, 0));
      expect(tracker.debugDeviceActiveCursor(1), MouseCursor.uncontrolled);
    }
    expect(controller.offset, closeTo(450, .01));
    await mouse.up();
    await tester.pump();
    expect((enters, other), (1, 0));
    expect(tracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
  });

  testWidgets('独立根下长按滑块后拖出条带及取消都不带动外层 Scroll', (tester) async {
    final inner = ScrollDriver(), outer = ScrollDriver();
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
              event: .new(onPointerDown: (_) => downs++),
              child: Scroll.single(
                controller: inner,
                scrollbar: const .new(alwaysVisible: true),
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
    await tester.pump(kLongPressTimeout);
    await drag.moveBy(const .new(-90, -40));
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
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    var taps = 0;
    Future<void> show(Scrollbar config) => mount(
      tester,
      Scroll.single(
        controller: controller,
        scrollbar: config,
        child: SizedBox(
          height: 1000,
          child: Div(event: .new(onTap: (_) => taps++)),
        ),
      ),
    );
    await show(const .new(activeThickness: 10));
    final painter = tester.widget<CustomPaint>(bar).foregroundPainter! as ScrollbarPainter;
    final thumb = tester.getTopRight(bar) + const Offset(-3, 16);
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: .zero);
    await mouse.moveTo(thumb);
    await tester.pumpAndSettle();
    expect(painter.fadeoutOpacityAnimation.value, 1);
    expect(painter.thickness, 10);
    final replies = <bool>[];
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: thumb,
        kind: .mouse,
        scrollDelta: const .new(0, 40),
        onRespond: ({required bool allowPlatformDefault}) => replies.add(allowPlatformDefault),
      ),
    );
    await tester.pumpAndSettle();
    expect(replies, [false]);
    expect(controller.offset, closeTo(40, .01));
    await show(const .new(alwaysVisible: true, interactive: false));
    await mouse.down(thumb);
    await mouse.up();
    await tester.pump();
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
