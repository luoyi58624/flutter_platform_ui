import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInput;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dispatcher_test_host.dart';
import '../support/widget_test_host.dart';

void main() {
  DispatcherTestHost host({bool scroll = false, EventHandler? onTap}) {
    final result = DispatcherTestHost.chain(depth: scroll ? 2 : 1);
    addTearDown(result.dispose);
    if (scroll) result.rootDispatcher.event = const .new(onDragDown: EventInput.deferChildPress);
    result.leafDispatcher.event = .new(onTap: onTap ?? (_) {});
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

  testWidgets('非滚动区立即点亮，轻触的最短反馈仍从按下起算', (tester) async {
    var taps = 0;
    final target = host(onTap: (_) => taps++);
    target.dispatch(PointerDownEvent(pointer: 1));
    expect(target.leafDispatcher.pressVisible, isTrue);
    await tester.pump(const .new(milliseconds: 50));
    target.dispatch(PointerUpEvent(pointer: 1));
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 49));
    expect(target.leafDispatcher.pressVisible, isTrue);
    await tester.pump(Duration(milliseconds: 1));
    expect(target.leafDispatcher.pressVisible, isFalse);
  });

  testWidgets('滚动区再次按下会收起上次轻点，不让旧反馈干扰本次预按压', (tester) async {
    var taps = 0;
    final target = host(scroll: true, onTap: (_) => taps++);
    final changes = <bool>[];
    target.leafDispatcher.onTapChanged = changes.add;
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 20));
    target.dispatch(PointerUpEvent(pointer: 1));
    expect(taps, 1);
    expect(changes, [true]);
    target.dispatch(const PointerDownEvent(pointer: 2));
    expect(changes, [true, false]);
    await tester.pump(const .new(milliseconds: 99));
    expect(changes, [true, false]);
    await tester.pump(const .new(milliseconds: 1));
    expect(changes, [true, false, true]);
    target.dispatch(const PointerCancelEvent(pointer: 2));
    expect(changes, [true, false, true, false]);
    expect(taps, 1);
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
      final target = host(scroll: true);
      target.leafDispatcher.onTapChanged = (_) {};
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

  testWidgets('滚动区轻点后立即禁用，清除保留的反馈与登记', (tester) async {
    final target = host(scroll: true);
    final dispatcher = target.leafDispatcher;
    final changes = <bool>[];
    dispatcher.onTapChanged = changes.add;
    target.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 20));
    target.dispatch(PointerUpEvent(pointer: 1));
    expect(changes, [true]);
    target.setDisabled(true);
    expect(changes, [true, false]);
    expect(dispatcher.debugRetainedStates, isEmpty);
    await tester.pump(kPressTimeout);
    expect(changes, [true, false]);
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
    await first.up();
    await tester.pump();
    expect(render.committedResolvedStyle.box.bgColor, Color(0xffff0000));
    await tester.pump(Duration(milliseconds: 80));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xff00ff00));
    final second = await tester.startGesture(Offset(50, 100));
    await tester.pump(Duration(milliseconds: 10));
    await second.moveBy(Offset(0, -60));
    await second.moveBy(Offset(0, -30));
    await tester.pump();
    expect(render.committedResolvedStyle.box.bgColor, Color(0xff00ff00));
    await second.cancel();
    await tester.pumpAndSettle();
  });
}
