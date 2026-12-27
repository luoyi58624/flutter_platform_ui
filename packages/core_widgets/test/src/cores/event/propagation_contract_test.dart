import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import '../div/support/dispatcher_test_host.dart';
import '../div/support/el_test_app.dart';
import '../div/support/widget_test_host.dart';

void main() {
  setUp(EventEngin.debugReset);

  testWidgets('取消回调收到 Flutter 原始输入，内外层各自独立收尾', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.leafDispatcher.event = Event(
      onPointerCancel: (event) {
        calls.add('child.pointerCancel');
        expect(event.pointer, 1);
      },
      onTapCancel: (event) {
        calls.add('child.tapCancel');
        expect(event, isA<PointerCancelEvent>());
        expect(event?.pointer, 1);
      },
    );
    host.rootDispatcher.event = Event(
      onPointerCancel: (_) => calls.add('parent.pointerCancel'),
      onTapCancel: (_) => calls.add('parent.tapCancel'),
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerCancelEvent(pointer: 1));
    expect(calls, ['child.pointerCancel', 'parent.pointerCancel', 'child.tapCancel', 'parent.tapCancel']);
    expect(host.rootDispatcher.pressVisible, isFalse);
  });

  testWidgets('ROUTE-2: raw down stop blocks the whole ancestor pointer interaction', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final childPhases = <String>[];
    final parentPhases = <String>[];

    host.rootDispatcher.event = Event(
      onPointerDown: (_) => parentPhases.add('pointerDown'),
      onTapDown: (_) => parentPhases.add('tapDown'),
      onPointerUp: (_) => parentPhases.add('pointerUp'),
      onTapUp: (_) => parentPhases.add('tapUp'),
      onTap: (_) => parentPhases.add('tap'),
    );
    host.leafDispatcher.event = Event(
      onPointerDown: (event) {
        childPhases.add('pointerDown');
        event.stopPropagation();
      },
      onTapDown: (_) => childPhases.add('tapDown'),
      onPointerUp: (_) => childPhases.add('pointerUp'),
      onTapUp: (_) => childPhases.add('tapUp'),
      onTap: (_) => childPhases.add('tap'),
    );

    host.tap(pointer: 11, downTime: Duration.zero, upTime: const Duration(milliseconds: 16));

    expect(childPhases, ['pointerDown', 'tapDown', 'pointerUp', 'tapUp', 'tap']);
    expect(parentPhases, isEmpty, reason: 'PointerDown stop 后祖先失去整个 pointer 序列及其派生交互');
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('ROUTE-3A: TapDown stop blocks the ancestor Tap continuation', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final childPhases = <String>[];
    final parentPhases = <String>[];

    host.rootDispatcher.event = Event(
      onPointerDown: (_) => parentPhases.add('pointerDown'),
      onTapDown: (_) => parentPhases.add('tapDown'),
      onPointerUp: (_) => parentPhases.add('pointerUp'),
      onTapUp: (_) => parentPhases.add('tapUp'),
      onTap: (_) => parentPhases.add('tap'),
    );
    host.leafDispatcher.event = Event(
      onTapDown: (event) {
        childPhases.add('tapDown');
        event.stopPropagation();
      },
      onTapUp: (_) => childPhases.add('tapUp'),
      onTap: (_) => childPhases.add('tap'),
    );

    host.tap(pointer: 12, downTime: Duration.zero, upTime: const Duration(milliseconds: 16));

    expect(childPhases, ['tapDown', 'tapUp', 'tap']);
    expect(parentPhases, ['pointerDown', 'pointerUp'], reason: 'TapDown stop 只截断祖先 Tap 家族，raw Pointer 仍正常投递');
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('同一盒子两指独立：截断不因监听换形复活，未截断的另一指可以补入点击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.leafDispatcher.event = Event(
      onTapDown: (e) {
        if (e.pointer == 1) e.stopPropagation();
      },
    );
    host.rootDispatcher.event = Event(onPointerDown: (_) {});
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerDownEvent(pointer: 2));
    host.rootDispatcher.event = Event(
      onPointerUp: (e) => calls.add('raw:${e.pointer}'),
      onTapUp: (e) => calls.add('up:${e.pointer}'),
      onTap: (e) => calls.add('tap:${e.pointer}'),
    );
    host.dispatch(const PointerUpEvent(pointer: 1));
    host.dispatch(const PointerUpEvent(pointer: 2));
    expect(calls, ['raw:1', 'raw:2', 'up:2', 'tap:2']);
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('已撤销的点击重新声明后只兑现配对的 TapUp，不能补发 Tap', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final calls = <String>[];
    final event = Event(onTapUp: (_) => calls.add('up'), onTap: (_) => calls.add('tap'));
    host.leafDispatcher.event = event;
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.leafDispatcher.event = Event(onPointerMove: (_) {});
    host.leafDispatcher.event = event;
    host.dispatch(const PointerUpEvent(pointer: 1));
    expect(calls, ['up']);
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('ROUTE-3A-LONG: TapDown stop also blocks ancestor LongPress and Cancel', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final parentPhases = <String>[];
    host.rootDispatcher.event = Event(
      config: EventConfig(longPressDelay: Duration(milliseconds: 20)),
      onLongPress: (_) => parentPhases.add('longPress'),
      onTapCancel: (_) => parentPhases.add('tapCancel'),
    );
    host.leafDispatcher.event = Event(onTapDown: (event) => event.stopPropagation());

    host.dispatch(const PointerDownEvent(pointer: 13, position: Offset.zero, buttons: kPrimaryButton));
    await tester.pump(const Duration(milliseconds: 30));
    host.dispatch(const PointerUpEvent(pointer: 13, position: Offset.zero));

    expect(parentPhases, isEmpty, reason: 'TapDown 截断后祖先不得再进入 LongPress，也不得收到 Tap 取消通知');
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('ROUTE-3B: TapUp stop blocks the ancestor TapUp and later Tap', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final childPhases = <String>[];
    final parentPhases = <String>[];

    host.rootDispatcher.event = Event(
      onPointerDown: (_) => parentPhases.add('pointerDown'),
      onTapDown: (_) => parentPhases.add('tapDown'),
      onTapCancel: (_) => parentPhases.add('tapCancel'),
      onPointerUp: (_) => parentPhases.add('pointerUp'),
      onTapUp: (_) => parentPhases.add('tapUp'),
      onTap: (_) => parentPhases.add('tap'),
    );
    host.leafDispatcher.event = Event(
      onTapDown: (_) => childPhases.add('tapDown'),
      onTapUp: (event) {
        childPhases.add('tapUp');
        event.stopPropagation();
      },
      onTap: (_) => childPhases.add('tap'),
    );

    host.tap(pointer: 13, downTime: Duration.zero, upTime: const Duration(milliseconds: 16));

    expect(childPhases, ['tapDown', 'tapUp', 'tap']);
    expect(parentPhases, [
      'pointerDown',
      'tapDown',
      'pointerUp',
      'tapCancel',
    ], reason: 'TapUp stop 后祖先不能继续收到同一 Tap 家族的 Tap');
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('中层 DragDown 截断并同步移除自身，保留后代拖拽及祖先点击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 3);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onDragStart: (_) => calls.add('outerDrag'),
      onTap: (_) => calls.add('outerTap'),
    );
    host.dispatchers[1].event = Event(
      onDragDown: (event) {
        event.stopPropagation();
        host.dispatchers[1].event = null;
      },
    );
    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onDragStart: (_) => calls.add('innerDrag'),
    );
    host.dispatch(PointerDownEvent(pointer: 1));
    host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(4, 0), delta: Offset(4, 0)));
    host.dispatch(PointerUpEvent(pointer: 1, position: Offset(4, 0)));
    await tester.pump(Duration(milliseconds: 100));
    expect(calls, ['innerDrag', 'outerTap']);
  });

  testWidgets('ROUTE-3C: DragDown stop blocks only the ancestor Drag family', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final childPhases = <String>[];
    final parentPhases = <String>[];

    host.rootDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onPointerDown: (_) => parentPhases.add('pointerDown'),
      onTapDown: (_) => parentPhases.add('tapDown'),
      onTapUp: (_) => parentPhases.add('tapUp'),
      onTap: (_) => parentPhases.add('tap'),
      onDragDown: (_) => parentPhases.add('dragDown'),
      onDragStart: (_) => parentPhases.add('dragStart'),
      onDragUpdate: (_) => parentPhases.add('dragUpdate'),
      onDragEnd: (_) => parentPhases.add('dragEnd'),
    );
    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onTapDown: (_) => childPhases.add('tapDown'),
      onTapUp: (_) => childPhases.add('tapUp'),
      onTap: (_) => childPhases.add('tap'),
      onDragDown: (event) {
        childPhases.add('dragDown');
        event.stopPropagation();
      },
      onDragStart: (_) => childPhases.add('dragStart'),
      onDragUpdate: (_) => childPhases.add('dragUpdate'),
      onDragEnd: (_) => childPhases.add('dragEnd'),
    );

    host.dispatch(const PointerDownEvent(pointer: 14, position: Offset.zero, buttons: kPrimaryButton));
    host.dispatch(
      const PointerMoveEvent(
        pointer: 14,
        position: Offset(10, 0),
        delta: Offset(10, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 16),
      ),
    );
    host.dispatch(
      const PointerMoveEvent(
        pointer: 14,
        position: Offset(20, 0),
        delta: Offset(10, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 32),
      ),
    );
    host.dispatch(const PointerUpEvent(pointer: 14, position: Offset(20, 0), timeStamp: Duration(milliseconds: 48)));

    expect(parentPhases, ['pointerDown', 'tapDown', 'tapUp', 'tap']);
    expect(
      childPhases,
      containsAllInOrder(['dragDown', 'tapDown', 'dragStart', 'dragUpdate', 'dragEnd', 'tapUp', 'tap']),
    );
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('ROUTE-COORD-1: localPosition matches the tapped offset inside the target', (tester) async {
    TapEventDetails? captured;
    await pumpEventDiv(
      tester,
      Div(
        style: eventTestDefaultStyle,
        event: .new(onTap: (event) => captured = event),
      ),
    );

    await tester.tapAt(const Offset(35, 70));
    await tester.pump();

    expect(captured!.localPosition.dx, closeTo(35, 0.001));
    expect(captured!.localPosition.dy, closeTo(70, 0.001));
  });

  testWidgets('ROUTE-COORD-2: localPosition removes ancestor padding while globalPosition stays global', (
    tester,
  ) async {
    TapEventDetails? captured;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TestInsets(
          padding: const EdgeInsets.fromLTRB(30, 40, 0, 0),
          child: TestFrame(
            alignment: Alignment.topLeft,
            child: Div(
              style: eventTestDefaultStyle,
              event: .new(onTap: (event) => captured = event),
            ),
          ),
        ),
      ),
    );

    await tester.tapAt(const Offset(80, 90));
    await tester.pump();

    expect(captured!.globalPosition, const Offset(80, 90));
    expect(captured!.localPosition.dx, closeTo(50, 0.001));
    expect(captured!.localPosition.dy, closeTo(50, 0.001));
  });

  testWidgets('截断 TapDown 不得短暂点亮祖先，移除自身或换监听也不能补收 TapUp', (tester) async {
    for (final removeSelf in [false, true]) {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final calls = <String>[];
      final parent = Event(onTapUp: (_) => calls.add('up'), onTap: (_) => calls.add('tap'));
      host.rootDispatcher.onTapChanged = (_) => calls.add('pressed');
      host.rootDispatcher.event = removeSelf
          ? parent
          : Event(config: EventConfig(delayTouchDown: Duration(milliseconds: 50)));
      host.leafDispatcher.event = Event(
        onTapDown: (event) {
          event.stopPropagation();
          if (removeSelf) host.leafDispatcher.event = null;
        },
      );

      final pointer = removeSelf ? 2 : 1;
      host.dispatch(PointerDownEvent(pointer: pointer));
      await tester.pump(Duration(milliseconds: 60));
      if (!removeSelf) host.rootDispatcher.event = parent;
      host.dispatch(PointerUpEvent(pointer: pointer));
      await tester.pump(Duration(milliseconds: 100));
      expect(calls, isEmpty, reason: 'removeSelf=$removeSelf');
    }
  });

  for (final outside in [false, true]) {
    testWidgets('TapCancel 独立送达每个参与者一次，出界=$outside', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final calls = <String>[];
      host.rootDispatcher.event = Event(onTapCancel: (_) => calls.add('outer'));
      host.leafDispatcher.event = Event(onTapCancel: (_) => calls.add('inner'));
      host.dispatch(PointerDownEvent(pointer: 1));
      if (outside) {
        host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(250, 0), delta: Offset(250, 0)));
      }
      host.dispatch(PointerCancelEvent(pointer: 1));
      expect(calls, ['inner', 'outer']);
      expect(host.rootDispatcher.pressVisible, isFalse);
      expect(host.leafDispatcher.pressVisible, isFalse);
    });
  }

  for (final fromChild in [true, false]) {
    testWidgets('松手时${fromChild ? '子节点 TapUp' : '按压反馈'}同步更换祖先监听，释放按压且不把旧抬起交给新监听', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final parent = host.rootDispatcher;
      final calls = <String>[];
      void replace() => parent.event = Event(onTapUp: (_) => calls.add('new'));
      parent.event = Event(onTapDown: (_) {}, onTapUp: (_) => calls.add('old'));
      parent.onTapChanged = (pressed) {
        if (!pressed && !fromChild) replace();
      };
      host.leafDispatcher.event = Event(onTapUp: fromChild ? (_) => replace() : null);
      host.dispatch(PointerDownEvent(pointer: 1, kind: .mouse));
      expect(parent.pressVisible, isTrue);
      host.dispatch(PointerUpEvent(pointer: 1, kind: .mouse));
      expect(parent.pressVisible, isFalse);
      expect(calls, isEmpty);
    });
  }

  for (final raw in [true, false]) {
    testWidgets('最后一次 ${raw ? 'PointerMove' : 'DragUpdate'} 被截断，DragEnd 只补实际松手位移', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final updates = <double>[];
      final ends = <double>[];
      void stop(MotionEventDetails event) {
        if (event.globalX == 30) event.stopPropagation();
      }

      host.leafDispatcher.event = Event(onPointerMove: raw ? stop : null, onDragUpdate: raw ? null : stop);
      host.rootDispatcher.event = Event(
        config: EventConfig(dragStartDistance: 3),
        onDragUpdate: (event) => updates.add(event.delta.dx),
        onDragEnd: (event) => ends.add(event.dragOffset.dx),
      );
      for (final pointer in [1, 2]) {
        host.dispatch(PointerDownEvent(pointer: pointer, kind: .mouse));
        for (final x in [10.0, 20.0, 30.0]) {
          host.dispatch(PointerMoveEvent(pointer: pointer, kind: .mouse, position: Offset(x, 0), delta: Offset(10, 0)));
        }
        host.dispatch(PointerUpEvent(pointer: pointer, kind: .mouse, position: Offset(pointer == 1 ? 30 : 32, 0)));
      }
      expect(updates, [10.0, 10.0]);
      expect(ends, [10.0, 12.0]);
    });
  }

  testWidgets('截断原始移动时祖先不能出界、起拖或更新，下一次移动可继续', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final calls = <String>[];
    host.rootDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onPointerMove: (_) => calls.add('pointerMove'),
      onTapCancel: (_) => calls.add('tapCancel'),
      onDragStart: (_) => calls.add('dragStart'),
      onDragUpdate: (_) => calls.add('dragUpdate'),
      onDragEnd: (_) => calls.add('dragEnd'),
    );
    host.leafDispatcher.event = Event(
      onPointerMove: (event) {
        if (event.globalX == 250 || event.globalX == 30) event.stopPropagation();
      },
    );
    host.dispatch(PointerDownEvent(pointer: 1, kind: .mouse));
    void move(double x) => host.dispatch(PointerMoveEvent(pointer: 1, kind: .mouse, position: Offset(x, 0)));
    move(250);
    expect(calls, isEmpty);
    expect(host.rootDispatcher.pressVisible, isTrue);
    move(20);
    expect(calls, ['pointerMove', 'dragStart']);
    calls.clear();
    move(30);
    expect(calls, isEmpty);
    move(40);
    host.dispatch(PointerUpEvent(pointer: 1, kind: .mouse, position: Offset(40, 0)));
    expect(calls, ['pointerMove', 'dragUpdate', 'dragEnd']);
  });

  testWidgets('拦截 PointerUp 时祖先只收取消，内层仍按顺序完成点击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final outer = <String>[];
    final inner = <String>[];
    host.rootDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onPointerUp: (_) => outer.add('pointerUp'),
      onPointerCancel: (_) => outer.add('pointerCancel'),
      onTapDown: (_) => outer.add('tapDown'),
      onTapUp: (_) => outer.add('tapUp'),
      onTap: (_) => outer.add('tap'),
      onTapCancel: (_) => outer.add('tapCancel'),
      onDragStart: (_) => outer.add('dragStart'),
      onDragEnd: (_) => outer.add('dragEnd'),
      onDragCancel: (_) => outer.add('dragCancel'),
    );
    host.leafDispatcher.event = Event(
      onPointerUp: (event) => event.stopPropagation(),
      onTapUp: (_) => inner.add('tapUp'),
      onTap: (_) => inner.add('tap'),
    );
    host.dispatch(PointerDownEvent(pointer: 1, kind: .mouse));
    host.dispatch(PointerMoveEvent(pointer: 1, kind: .mouse, position: Offset(6, 0)));
    host.dispatch(PointerUpEvent(pointer: 1, kind: .mouse, position: Offset(6, 0)));
    expect(outer, ['tapDown', 'dragStart', 'pointerCancel', 'tapCancel', 'dragCancel']);
    expect(inner, ['tapUp', 'tap']);
    expect(host.rootDispatcher.pressVisible, isFalse);
  });

  testWidgets('双击、三击按下截断后，祖先不能在松手时补收对应连击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final outer = <String>[];
    final inner = <String>[];
    host.rootDispatcher.event = Event(
      onTapUp: (_) => outer.add('tapUp'),
      onDoubleTap: (_) => outer.add('doubleTap'),
      onTripleTap: (_) => outer.add('tripleTap'),
    );
    host.leafDispatcher.event = Event(
      config: EventConfig(ignoreDoubleTapDelay: true),
      onTap: (_) => inner.add('tap'),
      onDoubleTapDown: (event) => event.stopPropagation(),
      onTripleTapDown: (event) => event.stopPropagation(),
      onDoubleTap: (_) => inner.add('doubleTap'),
      onTripleTap: (_) => inner.add('tripleTap'),
    );
    for (var i = 1; i <= 3; i++) {
      host.tap(pointer: i, kind: .mouse, downTime: Duration.zero, upTime: Duration.zero);
    }
    expect(outer, ['tapUp', 'tapUp', 'tapUp']);
    expect(inner, ['tap', 'doubleTap', 'tap', 'tripleTap', 'tap']);
  });

  testWidgets('右键按下截断只影响本次右键，松手截断也阻止外层最终点击', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final outer = <String>[];
    final inner = <String>[];
    String? stop;
    void record(String label, EventDetails event) {
      inner.add(label);
      if (label == stop) event.stopPropagation();
    }

    host.rootDispatcher.event = Event(
      onSecondaryTapDown: (_) => outer.add('secondaryTapDown'),
      onSecondaryTapUp: (_) => outer.add('secondaryTapUp'),
      onSecondaryTap: (_) => outer.add('secondaryTap'),
    );
    host.leafDispatcher.event = Event(
      onSecondaryTapDown: (e) => record('secondaryTapDown', e),
      onSecondaryTapUp: (e) => record('secondaryTapUp', e),
      onSecondaryTap: (e) => record('secondaryTap', e),
    );
    final phases = ['secondaryTapDown', 'secondaryTapUp', 'secondaryTap'];
    for (final (index, phase) in [...phases, null].indexed) {
      stop = phase;
      inner.clear();
      outer.clear();
      host.dispatch(PointerDownEvent(pointer: index + 1, kind: .mouse, buttons: kSecondaryButton));
      host.dispatch(PointerUpEvent(pointer: index + 1, kind: .mouse));
      expect(inner, phases);
      expect(outer, phases.take(index).toList());
      expect(host.rootDispatcher.pressVisible, isFalse);
    }
  });

  group('Mouse button semantic routing', () {
    testWidgets('nested right click bubbles the secondary tap chain', (tester) async {
      var childPointerDowns = 0;
      var parentPointerDowns = 0;
      final childPhases = <String>[];
      final parentPhases = <String>[];

      await pumpEventDiv(
        tester,
        Div(
          style: const Style(width: 100, height: 100),
          event: .new(
            onPointerDown: (_) => parentPointerDowns++,
            onSecondaryTapDown: (_) => parentPhases.add('secondaryTapDown'),
            onSecondaryTapUp: (_) => parentPhases.add('secondaryTapUp'),
            onSecondaryTap: (_) => parentPhases.add('secondaryTap'),
          ),
          child: Div(
            style: const Style(width: 40, height: 40),
            event: .new(
              onPointerDown: (_) => childPointerDowns++,
              onSecondaryTapDown: (_) => childPhases.add('secondaryTapDown'),
              onSecondaryTapUp: (_) => childPhases.add('secondaryTapUp'),
              onSecondaryTap: (_) => childPhases.add('secondaryTap'),
            ),
          ),
        ),
      );

      await clickPointerButtonAt(tester, const Offset(20, 20), kSecondaryButton, pointer: 7);
      await tester.pump();

      expect(childPointerDowns, 1);
      expect(parentPointerDowns, 1, reason: 'raw onPointerDown still bubbles like a normal pointer event');
      expect(childPhases, ['secondaryTapDown', 'secondaryTapUp', 'secondaryTap']);
      expect(parentPhases, childPhases);
    });

    testWidgets('nested middle click bubbles the tertiary tap chain', (tester) async {
      var childPointerDowns = 0;
      var parentPointerDowns = 0;
      final childPhases = <String>[];
      final parentPhases = <String>[];

      await pumpEventDiv(
        tester,
        Div(
          style: const Style(width: 100, height: 100),
          event: .new(
            onPointerDown: (_) => parentPointerDowns++,
            onTertiaryTapDown: (_) => parentPhases.add('tertiaryTapDown'),
            onTertiaryTapUp: (_) => parentPhases.add('tertiaryTapUp'),
            onTertiaryTap: (_) => parentPhases.add('tertiaryTap'),
          ),
          child: Div(
            style: const Style(width: 40, height: 40),
            event: .new(
              onPointerDown: (_) => childPointerDowns++,
              onTertiaryTapDown: (_) => childPhases.add('tertiaryTapDown'),
              onTertiaryTapUp: (_) => childPhases.add('tertiaryTapUp'),
              onTertiaryTap: (_) => childPhases.add('tertiaryTap'),
            ),
          ),
        ),
      );

      await clickPointerButtonAt(tester, const Offset(20, 20), kTertiaryButton, pointer: 7);
      await tester.pump();

      expect(childPointerDowns, 1);
      expect(parentPointerDowns, 1, reason: 'raw onPointerDown still bubbles like a normal pointer event');
      expect(childPhases, ['tertiaryTapDown', 'tertiaryTapUp', 'tertiaryTap']);
      expect(parentPhases, childPhases);
    });

    testWidgets('nested forward and back buttons bubble the side-button chain', (tester) async {
      Future<void> expectBoth({
        required int button,
        required String down,
        required String up,
        required String tap,
      }) async {
        var childPointerDowns = 0;
        var parentPointerDowns = 0;
        final childPhases = <String>[];
        final parentPhases = <String>[];

        await pumpEventDiv(
          tester,
          Div(
            style: const Style(width: 100, height: 100),
            event: .new(
              onPointerDown: (_) => parentPointerDowns++,
              onForwardTapDown: (_) => parentPhases.add('forwardTapDown'),
              onForwardTapUp: (_) => parentPhases.add('forwardTapUp'),
              onForwardTap: (_) => parentPhases.add('forwardTap'),
              onBackTapDown: (_) => parentPhases.add('backTapDown'),
              onBackTapUp: (_) => parentPhases.add('backTapUp'),
              onBackTap: (_) => parentPhases.add('backTap'),
            ),
            child: Div(
              style: const Style(width: 40, height: 40),
              event: .new(
                onPointerDown: (_) => childPointerDowns++,
                onForwardTapDown: (_) => childPhases.add('forwardTapDown'),
                onForwardTapUp: (_) => childPhases.add('forwardTapUp'),
                onForwardTap: (_) => childPhases.add('forwardTap'),
                onBackTapDown: (_) => childPhases.add('backTapDown'),
                onBackTapUp: (_) => childPhases.add('backTapUp'),
                onBackTap: (_) => childPhases.add('backTap'),
              ),
            ),
          ),
        );

        await clickPointerButtonAt(tester, const Offset(20, 20), button, pointer: 7);
        await tester.pump();

        expect(childPointerDowns, 1);
        expect(parentPointerDowns, 1, reason: 'raw onPointerDown still bubbles like a normal pointer event');
        expect(childPhases, [down, up, tap]);
        expect(parentPhases, childPhases);
      }

      await expectBoth(button: kForwardMouseButton, down: 'forwardTapDown', up: 'forwardTapUp', tap: 'forwardTap');
      await expectBoth(button: kBackMouseButton, down: 'backTapDown', up: 'backTapUp', tap: 'backTap');
    });

    testWidgets('PointerDown stop blocks every ancestor mouse-button semantic family', (tester) async {
      var childPointerDowns = 0;
      var parentPointerDowns = 0;
      final parentPhases = <String>[];

      await pumpEventDiv(
        tester,
        Div(
          style: const Style(width: 100, height: 100),
          event: .new(
            onPointerDown: (_) => parentPointerDowns++,
            onSecondaryTapDown: (_) => parentPhases.add('secondaryTapDown'),
            onSecondaryTapUp: (_) => parentPhases.add('secondaryTapUp'),
            onSecondaryTap: (_) => parentPhases.add('secondaryTap'),
            onTertiaryTapDown: (_) => parentPhases.add('tertiaryTapDown'),
            onTertiaryTapUp: (_) => parentPhases.add('tertiaryTapUp'),
            onTertiaryTap: (_) => parentPhases.add('tertiaryTap'),
            onForwardTapDown: (_) => parentPhases.add('forwardTapDown'),
            onForwardTapUp: (_) => parentPhases.add('forwardTapUp'),
            onForwardTap: (_) => parentPhases.add('forwardTap'),
            onBackTapDown: (_) => parentPhases.add('backTapDown'),
            onBackTapUp: (_) => parentPhases.add('backTapUp'),
            onBackTap: (_) => parentPhases.add('backTap'),
          ),
          child: Div(
            style: const Style(width: 40, height: 40),
            event: .new(
              onPointerDown: (event) {
                childPointerDowns++;
                event.stopPropagation();
              },
            ),
          ),
        ),
      );

      for (final button in <int>[kSecondaryButton, kTertiaryButton, kForwardMouseButton, kBackMouseButton]) {
        await clickPointerButtonAt(tester, const Offset(20, 20), button, pointer: 20 + childPointerDowns);
      }
      await tester.pump();

      expect(childPointerDowns, 4);
      expect(parentPointerDowns, 0);
      expect(parentPhases, isEmpty, reason: 'PointerDown stop 后祖先不得继续派生任何鼠标按键语义');
    });
  });

  group('Pointer events', () {
    testWidgets('down / move / up each fire with raw event', (tester) async {
      final captured = <String, Object?>{};
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(
            onPointerDown: (e) => captured['pointerDown'] = e.originalEvent,
            onPointerMove: (e) => captured['pointerMove'] = e.originalEvent,
            onPointerUp: (e) => captured['pointerUp'] = e.originalEvent,
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(10, 10));
      await gesture.moveBy(const Offset(5, 5));
      await gesture.up();
      await tester.pump();
      expect(captured['pointerDown'], isA<PointerDownEvent>());
      expect(captured['pointerMove'], isA<PointerMoveEvent>());
      expect(captured['pointerUp'], isA<PointerUpEvent>());
    });

    testWidgets('move callback exposes non-zero delta', (tester) async {
      Offset? delta;
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(onPointerMove: (e) => delta ??= e.delta),
        ),
      );
      final gesture = await tester.startGesture(const Offset(10, 10));
      await gesture.moveBy(const Offset(3, 4));
      await gesture.up();
      await tester.pump();
      expect(delta, isNotNull);
      expect(delta!.dx, closeTo(3, 0.001));
      expect(delta!.dy, closeTo(4, 0.001));
    });
  });

  group('Pointer signal', () {
    testWidgets('wheel scroll triggers onPointerSignal', (tester) async {
      var signals = 0;
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(onPointerSignal: (_) => signals++),
        ),
      );
      final pointer = TestPointer(9, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(const Offset(50, 50)));
      await tester.sendEventToBinding(
        PointerScrollEvent(position: const Offset(50, 50), scrollDelta: const Offset(0, 10)),
      );
      await tester.pump();
      expect(signals, 1);
    });
  });

  group('Mouse Enter / Exit', () {
    testWidgets('hover into Div fires onPointerEnter', (tester) async {
      var enters = 0;
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(onPointerEnter: (_) => enters++),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(() => gesture.removePointer());
      await gesture.addPointer(location: const Offset(-10, -10));
      await tester.pump();
      await gesture.moveTo(const Offset(50, 50));
      await tester.pump();
      expect(enters, greaterThanOrEqualTo(1));
    });

    testWidgets('hover out of Div fires onPointerExit', (tester) async {
      var exits = 0;
      await pumpEventDiv(
        tester,
        Div(
          style: eventTestDefaultStyle,
          event: .new(onPointerExit: (_) => exits++),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(() => gesture.removePointer());
      await gesture.addPointer(location: const Offset(50, 50));
      await tester.pump();
      await gesture.moveTo(const Offset(500, 500));
      await tester.pump();
      expect(exits, greaterThanOrEqualTo(1));
    });
  });

  group('Bubble along RenderObject parent chain', () {
    testWidgets('child event bubbles to attached parent dispatcher', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);

      var parentCount = 0;
      var childCount = 0;
      host.rootDispatcher.event = .new(onFocus: (_) => parentCount++);
      host.leafDispatcher.event = .new(onFocus: (_) => childCount++);

      host.leafDispatcher.notifyFocusChanged(true);

      expect(childCount, 1);
      expect(parentCount, 1);
    });

    testWidgets('stopPropagation in child handler prevents parent dispatch', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);

      var parentCount = 0;
      var childCount = 0;
      host.rootDispatcher.event = .new(onFocus: (_) => parentCount++);
      host.leafDispatcher.event = .new(
        onFocus: (e) {
          childCount++;
          e.stopPropagation();
        },
      );

      host.leafDispatcher.notifyFocusChanged(true);

      expect(childCount, 1);
      expect(parentCount, 0);
    });

    testWidgets('bubbled focus does not suppress later direct parent focus', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);

      var parentCount = 0;
      var childCount = 0;
      host.rootDispatcher.event = .new(onFocus: (_) => parentCount++);
      host.leafDispatcher.event = .new(
        onFocus: (e) {
          childCount++;
          e.stopPropagation();
        },
      );

      host.leafDispatcher.notifyFocusChanged(true);
      host.rootDispatcher.notifyFocusChanged(true);

      expect(childCount, 1);
      expect(parentCount, 1);
    });

    testWidgets('parent without matching handler is skipped but bubble continues', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);

      var parentBlur = 0;
      var childFocus = 0;
      host.rootDispatcher.event = .new(onBlur: (_) => parentBlur++);
      host.leafDispatcher.event = .new(onFocus: (_) => childFocus++);

      host.leafDispatcher.notifyFocusChanged(true);

      expect(childFocus, 1);
      // parent only listens for blur, not focus
      expect(parentBlur, 0);
    });

    testWidgets('localPosition is rewritten per bubble hop', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);

      Offset? parentLocal;
      Offset? childLocal;
      host.rootDispatcher.event = .new(onFocus: (e) => parentLocal = e.localPosition);
      host.leafDispatcher.event = .new(onFocus: (e) => childLocal = e.localPosition);

      host.leafDispatcher.notifyFocusChanged(true);

      expect(childLocal, isNotNull);
      expect(parentLocal, isNotNull);
    });

    testWidgets('bubbled pointer marker does not suppress later parent pointer after event rewiring', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);

      var parentHovers = 0;
      var childHovers = 0;
      host.rootDispatcher.event = .new(onPointerDown: (_) {});
      host.leafDispatcher.event = .new(onPointerHover: (_) => childHovers++);

      const childHover = PointerHoverEvent(pointer: 1, position: Offset(4, 5));
      host.directLeaf(childHover);
      expect(childHovers, 1);

      host.rootDispatcher.event = .new(onPointerHover: (_) => parentHovers++);

      const parentHover = PointerHoverEvent(pointer: 1, position: Offset(8, 9));
      host.directRoot(parentHover);

      expect(parentHovers, 1);
    });

    testWidgets('descendant tap stopPropagation does not affect parent tapUp', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final parentPhases = <String>[];
      final childPhases = <String>[];
      host.rootDispatcher.event = .new(
        onPointerDown: (_) => parentPhases.add('pointerDown'),
        onTapDown: (_) => parentPhases.add('tapDown'),
        onPointerUp: (_) => parentPhases.add('pointerUp'),
        onTapUp: (_) => parentPhases.add('tapUp'),
        onTap: (_) => parentPhases.add('tap'),
      );
      host.leafDispatcher.event = .new(
        onTapDown: (_) => childPhases.add('tapDown'),
        onTapUp: (_) => childPhases.add('tapUp'),
        onTap: (event) {
          childPhases.add('tap');
          event.stopPropagation();
        },
      );

      const down = PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero);
      const up = PointerUpEvent(pointer: 1, position: Offset.zero, timeStamp: Duration(milliseconds: 16));

      host.dispatch(down);
      host.dispatch(up);

      expect(childPhases, ['tapDown', 'tapUp', 'tap']);
      expect(parentPhases, [
        'pointerDown',
        'tapDown',
        'pointerUp',
        'tapUp',
      ], reason: 'tap.stopPropagation is too late to affect ancestor tapUp');
      // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
      await tester.pump(Duration(milliseconds: 100));
    });

    testWidgets('PointerMove 和 DragUpdate 沿实际命中路径各送达一次', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      var parentPointerMoves = 0;
      var parentDragStarts = 0;
      var parentDragUpdates = 0;
      var childPointerMoves = 0;
      var childDragStarts = 0;
      var childDragUpdates = 0;
      host.rootDispatcher.event = .new(
        config: EventConfig(dragStartDistance: 3),
        onPointerMove: (_) => parentPointerMoves++,
        onDragStart: (_) => parentDragStarts++,
        onDragUpdate: (_) => parentDragUpdates++,
      );
      host.leafDispatcher.event = .new(
        config: EventConfig(dragStartDistance: 3),
        onPointerMove: (_) => childPointerMoves++,
        onDragStart: (_) => childDragStarts++,
        onDragUpdate: (_) => childDragUpdates++,
      );

      const down = PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero);
      const move = PointerMoveEvent(
        pointer: 1,
        position: Offset(20, 0),
        delta: Offset(20, 0),
        timeStamp: Duration(milliseconds: 16),
      );

      host.dispatch(down);
      host.directLeaf(move);
      expect(parentPointerMoves, 0, reason: 'pointerMove 仅由命中入口处理，不沿语义父链冒泡');
      host.directRoot(move);
      dispatchTestPointerInput(move);
      expect(childPointerMoves, 1);
      expect(parentPointerMoves, 1, reason: '祖先自己的命中输入独立于冒泡');
      expect(childDragStarts, 1);
      expect(parentDragStarts, 1, reason: '同一物理输入的冒泡和直接命中不能重复Start');
      expect(childDragUpdates, 0, reason: 'the first accepted move fires dragStart only');
      expect(parentDragUpdates, 0);

      const update = PointerMoveEvent(
        pointer: 1,
        position: Offset(28, 0),
        delta: Offset(8, 0),
        timeStamp: Duration(milliseconds: 32),
      );
      host.directLeaf(update);
      expect(parentPointerMoves, 1, reason: '高频raw输入不会替祖先制造命中投递');
      host.directRoot(update);
      dispatchTestPointerInput(update);
      expect(childPointerMoves, 2);
      expect(parentPointerMoves, 2);
      expect(childDragUpdates, 1);
      expect(parentDragUpdates, 1, reason: '祖先通过自己的真实命中路径接收更新');
      host.dispose();
    });

    testWidgets('pointerMove stopPropagation suppresses ancestor direct hit-test delivery', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      var parentPointerMoves = 0;
      var childPointerMoves = 0;
      host.rootDispatcher.event = .new(onPointerMove: (_) => parentPointerMoves++);
      host.leafDispatcher.event = .new(
        onPointerMove: (event) {
          childPointerMoves++;
          event.stopPropagation();
        },
      );

      const down = PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero);
      const move = PointerMoveEvent(
        pointer: 1,
        position: Offset(20, 0),
        delta: Offset(20, 0),
        timeStamp: Duration(milliseconds: 16),
      );
      host.dispatch(down);
      host.dispatch(move);

      expect(childPointerMoves, 1);
      expect(parentPointerMoves, 0, reason: 'explicit stopPropagation still owns this high-frequency frame');
    });

    testWidgets('中层截断 DragStart 后，内层和中层继续拖拽，外层不再参与', (tester) async {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      final calls = <String>[];
      for (final (index, dispatcher) in host.dispatchers.indexed) {
        dispatcher.event = Event(
          config: EventConfig(dragStartDistance: 3),
          onDragStart: (event) {
            calls.add('start $index');
            if (index == 1) event.stopPropagation();
          },
          onDragUpdate: (_) => calls.add('update $index'),
          onDragEnd: (_) => calls.add('end $index'),
          onDragCancel: (_) => calls.add('cancel $index'),
        );
      }
      host.dispatch(PointerDownEvent(pointer: 1));
      host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(20, 0), delta: Offset(20, 0)));
      host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(28, 0), delta: Offset(8, 0)));
      host.dispatch(PointerUpEvent(pointer: 1, position: Offset(28, 0)));
      expect(calls, ['start 2', 'start 1', 'update 2', 'update 1', 'end 2', 'end 1']);
    });

    test('3 层冒泡：child fire → parent + grandparent 各一次', () {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      final gpD = host.dispatchers[0];
      final pD = host.dispatchers[1];
      final cD = host.dispatchers[2];

      var gp = 0;
      var p = 0;
      var c = 0;
      gpD.event = .new(onFocus: (_) => gp++);
      pD.event = .new(onFocus: (_) => p++);
      cD.event = .new(onFocus: (_) => c++);

      cD.notifyFocusChanged(true);

      expect(c, 1);
      expect(p, 1);
      expect(gp, 1);
    });

    test('中层 handler 内 stopPropagation 阻断祖父', () {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      final gpD = host.dispatchers[0];
      final pD = host.dispatchers[1];
      final cD = host.dispatchers[2];

      var gp = 0;
      var p = 0;
      var c = 0;
      gpD.event = .new(onFocus: (_) => gp++);
      pD.event = .new(
        onFocus: (e) {
          p++;
          e.stopPropagation();
        },
      );
      cD.event = .new(onFocus: (_) => c++);

      cD.notifyFocusChanged(true);

      expect(c, 1);
      expect(p, 1);
      expect(gp, 0);
    });
  });

  group('Div event risk coverage', () {
    testWidgets('nested Div tap bubbles to parent exactly once', (tester) async {
      var childTaps = 0;
      var parentTaps = 0;

      await pumpEventDiv(
        tester,
        Div(
          style: const Style(width: 100, height: 100),
          event: .new(onTap: (_) => parentTaps++),
          child: Div(
            style: const Style(width: 40, height: 40),
            event: .new(onTap: (_) => childTaps++),
          ),
        ),
      );

      await tester.tapAt(const Offset(20, 20));
      await tester.pump();

      expect(childTaps, 1);
      expect(parentTaps, 1, reason: '父级只能收到一次子级冒泡，不能再被 Flutter hit-test 路径重复触发。');
    });

    testWidgets('child stopPropagation prevents parent tap in real Div tree', (tester) async {
      var childTaps = 0;
      var parentTaps = 0;

      await pumpEventDiv(
        tester,
        Div(
          style: const Style(width: 100, height: 100),
          event: .new(onTap: (_) => parentTaps++),
          child: Div(
            style: const Style(width: 40, height: 40),
            event: .new(
              onTap: (e) {
                childTaps++;
                e.stopPropagation();
              },
            ),
          ),
        ),
      );

      await tester.tapAt(const Offset(20, 20));
      await tester.pump();

      expect(childTaps, 1);
      expect(parentTaps, 0);
    });

    testWidgets('ROUTE-FOCUS-1: Tab enters nested targets after their focusable ancestor', (tester) async {
      final outer = FocusNode(debugLabel: 'outer');
      final inner1 = FocusNode(debugLabel: 'inner-1');
      final inner2 = FocusNode(debugLabel: 'inner-2');
      final next = FocusNode(debugLabel: 'next');
      addTearDown(outer.dispose);
      addTearDown(inner1.dispose);
      addTearDown(inner2.dispose);
      addTearDown(next.dispose);

      await tester.pumpWidget(
        ElTestApp(
          home: ElTestScaffold(
            body: FocusTraversalGroup(
              child: TestFrame(
                alignment: Alignment.topLeft,
                child: Column(
                  children: <Widget>[
                    Div(
                      style: const Style(width: 220, height: 110, bgColor: Color(0xFFCCCCCC)),
                      focusNode: outer,
                      child: Row(
                        children: <Widget>[
                          Div(style: eventTestDefaultStyle, focusNode: inner1),
                          Div(style: eventTestDefaultStyle, focusNode: inner2),
                        ],
                      ),
                    ),
                    Div(style: eventTestDefaultStyle, focusNode: next),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      outer.requestFocus();
      await tester.pump();
      expect(outer.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(inner1.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(inner2.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(next.hasPrimaryFocus, isTrue);
    });
  });
}
