import 'package:core_widgets/cores.dart' show Div, EventEngin, PointerEventDetails;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInput, EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  const point = Offset(40, 40);

  testWidgets('观察在命中之后，按指针先于全局，查询和别的视图不通知，空白按下也通知', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      EventEngin.root(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: 100,
            child: Div(
              event: Event(
                onPointerDown: (e) {
                  e.stopPropagation();
                  log.add('hit');
                },
              ),
            ),
          ),
        ),
      ),
    );
    final view = tester.view.viewId;
    void watch(String label, int viewId, [int? pointer]) {
      addTearDown(
        EventEngin.observe(
          (e) {
            if (e is PointerDownEvent) log.add(label);
          },
          viewId: viewId,
          pointer: pointer,
        ),
      );
    }

    watch('global', view);
    watch('other', view + 1);
    watch('pointer', view, 15);
    tester.hitTestOnBinding(point);
    expect(log, isEmpty);
    await tester.tapAt(point, pointer: 15);
    expect(log, ['hit', 'pointer', 'global']);
    log.clear();
    await tester.tapAt(const Offset(200, 100), pointer: 16);
    expect(log, ['global']);
  });

  testWidgets('派发中注销立即生效，新订阅从下笔起生效，同一回调重挂不复活旧登记', (tester) async {
    final view = tester.view.viewId;
    final seen = <PointerEvent>[];
    final callback = seen.add;
    late VoidCallback stop;
    await tester.pumpWidget(
      EventEngin.root(
        child: Div(
          event: Event(
            onPointerDown: (_) {
              stop();
              stop();
              stop = EventEngin.observe(callback, viewId: view);
            },
          ),
        ),
      ),
    );
    stop = EventEngin.observe(callback, viewId: view);
    addTearDown(() => stop());
    final first = await tester.startGesture(point);
    expect(seen.whereType<PointerDownEvent>(), isEmpty);
    await first.moveBy(const Offset(3, 4));
    expect(seen.whereType<PointerMoveEvent>(), hasLength(1));
    stop();
    await first.up();
    expect(seen.whereType<PointerUpEvent>(), isEmpty);
  });

  testWidgets('观察者只能兜底未消费的滚轮，一次应答，后续观察者与异步代码不能再消费', (tester) async {
    final replies = <bool>[], eligible = <bool>[];
    PointerEventDetails? saved;
    await tester.pumpWidget(
      EventEngin.root(
        child: Div(
          event: Event(
            onPointerSignal: (e) {
              if (e.delta.dy == 10) e.consumePrimaryDelta(.vertical, 2);
              if (e.delta.dy == 20) e.preventDefault();
            },
          ),
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      addTearDown(
        EventEngin.observe((e) {
          if (e is! PointerScrollEvent) return;
          final signal = EventInput.activeSignal(e);
          eligible.add(signal != null);
          if (signal != null && e.scrollDelta.dy == 30) {
            saved = signal;
            signal.consumePrimaryDelta(.vertical, 3);
          }
        }, viewId: tester.view.viewId),
      );
    }
    for (final dy in [10.0, 20.0, 30.0, 40.0]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: point,
          scrollDelta: Offset(0, dy),
          onRespond: ({required bool allowPlatformDefault}) => replies.add(allowPlatformDefault),
        ),
      );
    }
    expect(eligible, [false, false, false, false, true, false, true, true]);
    expect(replies, [false, false, false, true]);
    expect(saved!.remainingDelta, const Offset(0, 27));
    expect(saved!.consumeAllDelta(), Offset.zero);
  });

  testWidgets('设备移除及根退场均为未结束的实际指针补发一次取消', (tester) async {
    final cancelled = <int>[];
    await tester.pumpWidget(
      EventEngin.root(
        child: Div(event: Event(onPointerDown: (_) {})),
      ),
    );
    final view = tester.view.viewId;
    addTearDown(
      EventEngin.observe((e) {
        if (e is PointerCancelEvent) cancelled.add(e.pointer);
      }, viewId: view),
    );
    for (final id in [11, 12]) {
      tester.binding.dispatchEvent(
        PointerDownEvent(pointer: id, device: id, position: point, viewId: view),
        tester.hitTestOnBinding(point),
      );
    }
    tester.binding.dispatchEvent(PointerRemovedEvent(device: 11, viewId: view), null);
    expect(cancelled, [11]);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(cancelled, [11, 12]);
  });

  testWidgets('未接管的视图沿原入口交付一次，重复注销后不再收到事件', (tester) async {
    await tester.pumpWidget(Div(event: Event(onPointerDown: (_) {})));
    var calls = 0;
    final stop = EventEngin.observe((e) {
      if (e is PointerDownEvent) calls++;
    }, viewId: tester.view.viewId);
    await tester.tapAt(point);
    expect(calls, 1);
    stop();
    stop();
    await tester.tapAt(point);
    expect(calls, 1);
  });
}
