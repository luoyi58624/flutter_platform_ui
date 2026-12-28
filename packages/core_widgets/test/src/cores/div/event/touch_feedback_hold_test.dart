import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dispatcher_test_host.dart';
import '../support/widget_test_host.dart';

void main() {
  DispatcherTestHost host({
    Duration delayTouchDown = Duration.zero,
    Duration delayTouchUp = const Duration(milliseconds: 100),
    EventHandler? onTap,
    EventHandler? onTapUp,
  }) {
    final result = DispatcherTestHost.chain();
    addTearDown(result.dispose);
    result.leafDispatcher.event = Event(
      config: EventConfig(delayTouchDown: delayTouchDown, delayTouchUp: delayTouchUp),

      onTap: onTap ?? (_) {},
      onTapUp: onTapUp,
    );
    return result;
  }

  testWidgets('按住超过最短反馈时间后抬起立即恢复', (tester) async {
    final target = host();
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 150));
    expect(target.leafDispatcher.pressVisible, isTrue);
    target.dispatch(PointerUpEvent(pointer: 1));
    expect(target.leafDispatcher.pressVisible, isFalse);
  });

  testWidgets('按下等待与最短反馈共用最初按下时刻，没有拖拽也遵循配置', (tester) async {
    var taps = 0;
    final target = host(
      delayTouchDown: Duration(milliseconds: 40),
      delayTouchUp: Duration(milliseconds: 100),
      onTap: (_) => taps++,
    );
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 39));
    expect(target.leafDispatcher.pressVisible, isFalse);
    await tester.pump(Duration(milliseconds: 1));
    expect(target.leafDispatcher.pressVisible, isTrue);
    await tester.pump(Duration(milliseconds: 10));
    target.dispatch(PointerUpEvent(pointer: 1));
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 49));
    expect(target.leafDispatcher.pressVisible, isTrue);
    await tester.pump(Duration(milliseconds: 1));
    expect(target.leafDispatcher.pressVisible, isFalse);
  });

  testWidgets('未达到按下延迟的轻触不在抬手后补播', (tester) async {
    var taps = 0;
    final target = host(delayTouchDown: Duration(milliseconds: 40), onTap: (_) => taps++);
    final changes = <bool>[];
    target.leafDispatcher.onTapChanged = changes.add;
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 20));
    target.dispatch(PointerUpEvent(pointer: 1));
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 200));
    expect(changes, isEmpty);
  });

  testWidgets('连续轻触会取消旧计时，并从第二次按下重新计算', (tester) async {
    var taps = 0;
    final target = host(onTap: (_) => taps++);
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 20));
    target.dispatch(PointerUpEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 30));
    target.dispatch(PointerDownEvent(pointer: 2));
    await tester.pump(Duration(milliseconds: 20));
    target.dispatch(PointerUpEvent(pointer: 2));
    await tester.pump(Duration(milliseconds: 30));
    expect(target.leafDispatcher.pressVisible, isTrue, reason: '第一次反馈的截止时刻不能清理第二次反馈');
    await tester.pump(Duration(milliseconds: 49));
    expect(target.leafDispatcher.pressVisible, isTrue);
    await tester.pump(Duration(milliseconds: 1));
    expect(target.leafDispatcher.pressVisible, isFalse);
    expect(taps, 2);
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.stylus, PointerDeviceKind.invertedStylus]) {
    testWidgets('$kind 不使用触摸的进入延迟或抬手保留', (tester) async {
      final target = host(delayTouchDown: Duration(milliseconds: 50), delayTouchUp: Duration(milliseconds: 200));
      target.dispatch(PointerDownEvent(pointer: 1, kind: kind));
      expect(target.leafDispatcher.pressVisible, isTrue);
      target.dispatch(PointerUpEvent(pointer: 1, kind: kind));
      expect(target.leafDispatcher.pressVisible, isFalse);
    });
  }

  for (final next in [1, 2]) {
    testWidgets('取消按压的回调内重新按下，旧清理不熄灭新触点的反馈（pointer=$next）', (tester) async {
      final target = host();
      final dispatcher = target.leafDispatcher;
      final changes = <bool>[];
      dispatcher.onTapChanged = (visible) {
        changes.add(visible);
        if (changes.length == 2) target.dispatch(PointerDownEvent(pointer: next));
      };
      target.dispatch(PointerDownEvent(pointer: 1));
      dispatcher.cancel();
      expect(changes, [true, false, true]);
      expect(dispatcher.pointerCount, 1);
      expect(dispatcher.pressVisible, isTrue);
      target.dispatch(PointerUpEvent(pointer: next));
      await tester.pump(Duration(milliseconds: 99));
      expect(dispatcher.pressVisible, isTrue);
      await tester.pump(Duration(milliseconds: 1));
      expect(changes, [true, false, true, false]);
    });
  }

  for (final released in [false, true]) {
    for (final terminal in ['cancel', 'disable', 'removeEvent', 'detach', 'dispose']) {
      testWidgets('$terminal 立即清理${released ? '已抬起保留' : '按住'}的反馈且没有迟到回调', (tester) async {
        final target = host();
        final dispatcher = target.leafDispatcher;
        target.dispatch(PointerDownEvent(pointer: 1));
        await tester.pump(Duration(milliseconds: 20));
        if (released) target.dispatch(PointerUpEvent(pointer: 1));
        expect(dispatcher.pressVisible, isTrue);
        switch (terminal) {
          case 'cancel':
            dispatcher.cancel();
          case 'disable':
            target.setDisabled(true);
          case 'removeEvent':
            dispatcher.event = null;
          case 'detach':
            dispatcher.detach();
          case 'dispose':
            dispatcher.dispose();
        }
        expect(dispatcher.pressVisible, isFalse);
        await tester.pump(Duration(milliseconds: 200));
        expect(dispatcher.pressVisible, isFalse);
      });
    }
  }

  testWidgets('配置更新作用于下一次按下，不打断已保留的反馈', (tester) async {
    final target = host();
    final dispatcher = target.leafDispatcher;
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 20));
    target.dispatch(PointerUpEvent(pointer: 1));
    dispatcher.event = dispatcher.event!.copyWith(
      config: (dispatcher.event!.config ?? const EventConfig()).copyWith(delayTouchUp: Duration(milliseconds: 200)),
    );
    await tester.pump(Duration(milliseconds: 80));
    expect(dispatcher.pressVisible, isFalse);
    target.dispatch(PointerDownEvent(pointer: 2));
    target.dispatch(PointerUpEvent(pointer: 2));
    await tester.pump(Duration(milliseconds: 199));
    expect(dispatcher.pressVisible, isTrue);
    await tester.pump(Duration(milliseconds: 1));
    expect(dispatcher.pressVisible, isFalse);
  });

  testWidgets('能滚动时只等按压色，按下和点击照常派发；短列表和显式零延迟立即反馈', (tester) async {
    final key = UniqueKey();
    final log = <String>[];
    Future<RenderDiv> mount(double height, {Duration? delay}) async {
      await pumpEventDiv(
        tester,
        Div(
          style: const .new(width: 200, height: 200),
          child: Scroll.single(
            child: Div(
              key: key,
              style: .new(
                width: 200,
                height: height,
                onTap: const .new(bgColor: .new(0xff008800)),
              ),
              event: .new(
                config: .new(delayTouchDown: delay),
                onPointerDown: (_) => log.add('down'),
                onTapDown: (_) => log.add('tapDown'),
                onTap: (_) => log.add('tap'),
              ),
            ),
          ),
        ),
      );
      return tester.renderObject<RenderDiv>(find.byKey(key));
    }

    final row = await mount(600);
    final tap = await tester.startGesture(const .new(50, 50));
    expect(log, ['down', 'tapDown']);
    await tester.pump(const .new(milliseconds: 40));
    expect(row.eventInput!.pressVisible, isFalse);
    await tap.up();
    expect(log, ['down', 'tapDown', 'tap']);
    expect(row.eventInput!.pressVisible, isTrue);
    await tester.pump(const .new(milliseconds: 60));
    expect(row.eventInput!.pressVisible, isFalse);

    for (final (height, delay) in [(600.0, Duration.zero), (100.0, null)]) {
      final immediate = await mount(height, delay: delay);
      final touch = await tester.startGesture(const .new(50, 50));
      expect(immediate.eventInput!.pressVisible, isTrue);
      await touch.cancel();
    }
  });

  testWidgets('纯 onTap 样式无需事件声明也能保留轻触，滚动接管立即清理', (tester) async {
    final key = UniqueKey();
    await pumpEventDiv(
      tester,
      Div(
        style: Style(width: 200, height: 200),
        child: Scroll(
          children: [
            Div(
              key: key,
              style: Style(
                width: 200,
                height: 600,
                bgColor: Color(0xff00ff00),
                onTap: Style(bgColor: Color(0xffff0000)),
              ),
            ),
          ],
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final first = await tester.startGesture(Offset(50, 100));
    await tester.pump(Duration(milliseconds: 20));
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xff00ff00));
    await first.up();
    await tester.pump();
    expect(render.committedResolvedStyle.box.bgColor, Color(0xffff0000));
    await tester.pump(Duration(milliseconds: 80));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xff00ff00));
    final second = await tester.startGesture(Offset(50, 100));
    await tester.pump(kPressTimeout);
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xffff0000));
    await second.moveBy(Offset(0, -60));
    await second.moveBy(Offset(0, -30));
    await tester.pump();
    expect(render.committedResolvedStyle.box.bgColor, Color(0xff00ff00));
    await second.cancel();
    await tester.pumpAndSettle();
  });
}
