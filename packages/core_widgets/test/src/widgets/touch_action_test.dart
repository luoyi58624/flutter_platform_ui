import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();

  Widget actions(List<int> calls, {bool decorate = false, bool mouse = false, ValueChanged<Offset?>? track}) {
    Widget item(int i) {
      final action = Div(
        style: const .new(width: 64, height: 44, onTap: .new(opacity: .5)),
        event: Event(onTap: (_) => calls.add(i)),
      );
      if (!decorate) return action;
      return Div(
        event: Event(behavior: .deferToChild, onTapDown: (_) {}),
        child: Stack(children: [action]),
      );
    }

    return Directionality(
      textDirection: .ltr,
      child: Center(
        child: TouchActionScope(
          allowMouseDrag: mouse,
          onPositionChanged: track,
          child: Row(
            mainAxisSize: .min,
            children: [for (var i = 0; i < 3; i++) TouchAction(key: ValueKey(i), enabled: i != 2, child: item(i))],
          ),
        ),
      ),
    );
  }

  testWidgets('鼠标滑选按需启用；位置随按下和移动变化，松手或取消后清空', (tester) async {
    final calls = <int>[];
    final positions = <Offset?>[];
    Offset center(int i) => tester.getCenter(find.byKey(ValueKey(i)));
    await tester.pumpWidget(actions(calls, track: positions.add));
    await tester.tapAt(center(0), kind: .mouse);
    expect(positions, isEmpty);
    expect(calls, [0]);
    await tester.pumpWidget(actions(calls, mouse: true, track: positions.add));
    final drag = await tester.startGesture(center(0), kind: .mouse);
    await drag.moveTo(center(1));
    expect(positions, [center(0), center(1)]);
    expect(calls, [0]);
    await drag.up();
    expect(positions.last, isNull);
    expect(calls, [0, 1]);
    final touch = await tester.startGesture(center(1));
    await touch.cancel();
    expect(positions.last, isNull);
    expect(calls, [0, 1]);
  });

  testWidgets('无需按键单独配置，滑选组的按压跟手且松手即恢复', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(actions(calls));
    final item = find.descendant(of: find.byKey(const ValueKey(0)), matching: find.byType(Div));
    final input = EventEngin.of(tester.renderObject(item))!;
    final gesture = await tester.startGesture(tester.getCenter(item));
    expect(input.pressVisible, isTrue);
    await gesture.up();
    expect(calls, [0]);
    expect(input.pressVisible, isFalse);
    expect(input.debugRetainedStates, isEmpty);
  });

  testWidgets('透明事件层和 Stack 内的操作项仍能滑选，松手只执行当前项一次', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(actions(calls, decorate: true));
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(0))));
    await gesture.moveTo(tester.getCenter(find.byKey(const ValueKey(1))));
    expect(calls, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, [1]);
  });

  testWidgets('滑到禁用项松手或取消手势都不执行此前选中的操作', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(actions(calls));
    Offset center(int i) => tester.getCenter(find.byKey(ValueKey(i)));
    final first = await tester.startGesture(center(0));
    await first.moveTo(center(1));
    await first.moveTo(center(2));
    await first.up();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);

    final second = await tester.startGesture(center(0));
    await second.moveTo(center(1));
    await second.cancel();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });

  testWidgets('独立根：轻点和跨项后回到原项分别只激活一次，移出组松手不激活', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(EventEngin.root(child: actions(calls)));
    Offset center(int i) => tester.getCenter(find.byKey(ValueKey(i)));
    await tester.tapAt(center(0));
    await tester.pump(const Duration(milliseconds: 150));
    expect(calls, [0]);

    final first = await tester.startGesture(center(0));
    await first.moveTo(center(1));
    await first.moveTo(center(0));
    expect(calls, [0]);
    await first.up();
    expect(calls, [0, 0]);

    final second = await tester.startGesture(center(0));
    await second.moveTo(center(1));
    await second.moveTo(Offset.zero);
    await second.up();
    expect(calls, [0, 0]);
  });

  Future<GlobalKey<ScrollState>> mountList(WidgetTester tester, List<int> calls, {bool prevent = false}) async {
    final controller = GlobalKey<ScrollState>();
    await tester.pumpWidget(
      EventEngin.root(
        child: Directionality(
          textDirection: .ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              height: 180,
              child: TouchActionScope(
                scrollKey: controller,
                child: Scroll(
                  key: controller,
                  physics: .clamp,
                  scrollBehavior: const ScrollBehavior().copyWith(overscroll: false, scrollbars: false),
                  children: [
                    for (var i = 0; i < 10; i++)
                      TouchAction(
                        key: ValueKey(i),
                        child: Div(
                          style: const Style(height: 60),
                          event: Event(
                            onTap: (_) => calls.add(i),
                            onLongPress: prevent ? (e) => e.preventDefault() : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return controller;
  }

  testWidgets('独立根：可滚动时先拖动只滚动，长按超时也不接管', (tester) async {
    final calls = <int>[];
    final controller = await mountList(tester, calls);
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(2))));
    await gesture.moveBy(const Offset(0, -32));
    await gesture.moveBy(const Offset(0, -32));
    expect(controller.currentState!.offset, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 550));
    await gesture.up();
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根：长按后滑选独占，停在边缘自动滚动并命中滚动后的项', (tester) async {
    final calls = <int>[];
    final controller = await mountList(tester, calls);
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(0))));
    await tester.pump(const Duration(milliseconds: 501));
    await gesture.moveTo(tester.getCenter(find.byKey(const ValueKey(1))));
    expect(controller.currentState!.offset, 0);
    final edge = tester.getBottomLeft(find.byType(TouchActionScope)) + const Offset(100, -4);
    await gesture.moveTo(edge);
    await tester.pump();
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(controller.currentState!.offset, greaterThan(4));
    expect(calls, isEmpty);
    final selected = (176 + controller.currentState!.offset) ~/ 60;
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, [selected]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根：内层拒绝长按时不接管，第二指也不能继承第一指的滑选', (tester) async {
    final calls = <int>[];
    await mountList(tester, calls, prevent: true);
    final first = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(0))));
    await tester.pump(const Duration(milliseconds: 501));
    await first.moveTo(tester.getCenter(find.byKey(const ValueKey(1))));
    await first.up();
    expect(calls, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());

    await mountList(tester, calls);
    final primary = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(1))));
    final other = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey(0))));
    await primary.cancel();
    await tester.pump(const Duration(milliseconds: 501));
    await other.up();
    expect(calls, [0]);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
