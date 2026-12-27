import 'package:core_widgets/cores.dart' show ScrollDriver;
import 'package:core_widgets/cores.dart' show Div, EventEngin, Scroll;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  const point = Offset(80, 250);

  Future<ScrollDriver> mount(WidgetTester tester, {Event? childEvent}) async {
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      EventEngin.root(
        child: Directionality(
          textDirection: .ltr,
          child: Scroll(
            controller: controller,
            scrollBehavior: const ScrollBehavior().copyWith(overscroll: false, scrollbars: false),
            physics: .clamp,
            children: [SizedBox(height: 1800, child: Div(event: childEvent))],
          ),
        ),
      ),
    );
    return controller;
  }

  Future<void> wheel(WidgetTester tester, List<bool> replies, double delta, {int device = 1}) async {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        device: device,
        kind: .mouse,
        position: point,
        scrollDelta: Offset(0, delta),
        onRespond: ({required bool allowPlatformDefault}) => replies.add(allowPlatformDefault),
      ),
    );
  }

  testWidgets('独立根只滚动内层未消费的余额，触摸首帧和后续移动均只处理一次', (tester) async {
    final routed = <PointerEvent>[];
    final route = routed.add;
    tester.binding.pointerRouter.addGlobalRoute(route);
    addTearDown(() => tester.binding.pointerRouter.removeGlobalRoute(route));
    final controller = await mount(
      tester,
      childEvent: Event(behavior: .opaque, onPointerSignal: (e) => e.consumePrimaryDelta(.vertical, 12)),
    );
    final replies = <bool>[];
    await wheel(tester, replies, 72);
    await tester.pump();
    expect(replies, [false]);
    expect(controller.offset, 60);

    final drag = await tester.startGesture(point);
    await drag.moveBy(const Offset(0, -30));
    expect(controller.offset, 90);
    await drag.moveBy(const Offset(0, -20));
    await drag.up();
    expect(controller.offset, 110);
    expect(routed, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根的滚轮边界锁按设备隔离，499ms 续期、500ms 释放，每格只应答一次', (tester) async {
    final controller = await mount(tester);
    final replies = <bool>[];
    await wheel(tester, replies, 3000);
    expect(controller.offset, controller.position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 499));
    await wheel(tester, replies, 20);
    await wheel(tester, replies, 20, device: 2);
    expect(replies, [false, false, true]);
    await tester.pump(const Duration(milliseconds: 500));
    await wheel(tester, replies, 20);
    expect(replies, [false, false, true, true]);
    expect(controller.offset, controller.position.maxScrollExtent);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
