import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/style/internal/benchmark_probe.dart';
import 'package:core_widgets/src/events/dispatcher.dart' show EventDispatcher;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import '../../support/layout.dart';
import '../cores/div/support/dispatcher_test_host.dart';
import '../cores/div/support/widget_test_host.dart';

void main() {
  setUp(() {
    EventDispatcher.debugReset();
    BenchmarkProbe.reset();
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('仅 onTap 挂载与点击不分配无关状态：$kind', (tester) async {
      final counts = <int>[];
      Div buildDiv() => Div(
        style: eventTestDefaultStyle,
        event: Event(onTap: (event) => counts.add(event.tapCount)),
      );

      await pumpEventDiv(tester, buildDiv());
      final render = tester.renderObject<RenderBox>(find.byType(Div));
      final dispatcher = EventDispatcher.of(render)!;
      expect(BenchmarkProbe.eventDispatcherInstantiateCount, 1);
      expect(BenchmarkProbe.eventPressStateInstantiateCount, 0);
      _expectNoOptionalAllocations();
      expect(dispatcher.debugRetainedStates, isEmpty);

      final gesture = await tester.createGesture(kind: kind);
      addTearDown(gesture.removePointer);
      await gesture.down(Offset(30, 30));
      expect(dispatcher.isTapPressed, isTrue);
      expect(BenchmarkProbe.eventPressStateInstantiateCount, 1);
      await gesture.moveBy(Offset(3, 0));
      await gesture.up();
      await tester.pump(Duration(milliseconds: 200));

      expect(counts, [1]);
      expect(dispatcher.isTapPressed, isFalse);
      expect(dispatcher.debugRetainedStates, isEmpty);
      _expectNoOptionalAllocations();

      await pumpEventDiv(tester, buildDiv());
      expect(EventDispatcher.of(tester.renderObject<RenderBox>(find.byType(Div))), same(dispatcher));
      expect(BenchmarkProbe.eventDispatcherInstantiateCount, 1);
      expect(BenchmarkProbe.eventPressStateInstantiateCount, 1);
      _expectNoOptionalAllocations();
    });
  }

  testWidgets('悬停、滚轮与结束的指针路线不滞留输入事件', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final phases = <String>[];
    host.rootDispatcher.event = Event(
      onPointerHover: (_) => phases.add('pointerHover'),
      onPointerSignal: (_) => phases.add('pointerSignal'),
      onPointerMove: (_) => phases.add('pointerMove'),
    );
    host.leafDispatcher.event = Event(
      onTap: (_) => phases.add('tap'),
      onPointerHover: (_) => phases.add('pointerHover'),
    );

    host.dispatch(PointerHoverEvent(position: Offset(30, 30), kind: PointerDeviceKind.mouse));
    host.dispatch(PointerScrollEvent(position: Offset(30, 30), scrollDelta: Offset(0, 20)));
    expect(phases, ['pointerHover', 'pointerHover', 'pointerSignal']);
    for (final dispatcher in host.dispatchers) {
      expect(dispatcher.debugRetainedStates, isEmpty);
    }

    host.dispatch(PointerDownEvent(pointer: 1, position: Offset(30, 30)));
    host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(32, 30), delta: Offset(2, 0)));
    expect(host.rootDispatcher.debugRetainedStates, contains('input'));
    host.dispatch(PointerUpEvent(pointer: 1, position: Offset(32, 30)));
    await tester.pump(Duration(milliseconds: 200));
    expect(phases.last, 'tap');
    for (final dispatcher in host.dispatchers) {
      expect(dispatcher.debugRetainedStates, isEmpty);
    }

    // 成员中途离开路线时同样释放，不等指针抬起。
    host.dispatch(PointerDownEvent(pointer: 2, position: Offset(30, 30)));
    expect(host.leafDispatcher.debugRetainedStates, contains('input'));
    host.leafDispatcher.event = null;
    expect(host.leafDispatcher.debugRetainedStates, isEmpty);
    host.dispatch(PointerUpEvent(pointer: 2, position: Offset(30, 30)));
    await tester.pump(Duration(milliseconds: 200));
    expect(host.rootDispatcher.debugRetainedStates, isEmpty);
  });

  testWidgets('禁用容器时只结清持有活动输入的分支', (tester) async {
    var cancels = 0;
    var taps = 0;
    var doubles = 0;
    Widget tree({required bool disabled}) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(
          disabled: disabled,
          child: Column(
            children: [
              for (var index = 0; index < 50; index++)
                Div(
                  style: Style(width: 100, height: 10, bgColor: Color(0xFF00FF00)),
                  event: index == 0
                      ? Event(
                          config: EventConfig(ignoreDoubleTapDelay: false),
                          onTap: (_) => taps++,
                          onDoubleTap: (_) => doubles++,
                        )
                      : Event(onTap: (_) => taps++, onTapCancel: (_) => cancels++),
                ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpWidget(tree(disabled: false));
    expect(EventDispatcher.debugRetainingHostCount, 0);

    // 没有活动输入：五十个带事件的子节点一个都不访问。
    await tester.pumpWidget(tree(disabled: true));
    expect(BenchmarkProbe.eventTerminateVisitCount, 0);
    await tester.pumpWidget(tree(disabled: false));

    // 在途指针：只沿容器、布局、按下的子节点这一条分支结清。
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.down(Offset(30, 35));
    await tester.pumpWidget(tree(disabled: true));
    expect(cancels, 1);
    expect(BenchmarkProbe.eventTerminateVisitCount, 3);
    await gesture.up();
    await tester.pumpWidget(tree(disabled: false));
    expect(taps, 0);
    expect(EventDispatcher.debugRetainingHostCount, 0);

    // 路线已结束、仍在连击窗口内等待的延后单击同样被结清。
    await gesture.down(Offset(30, 5));
    await gesture.up();
    expect(EventDispatcher.debugRetainingHostCount, 1);
    BenchmarkProbe.reset();
    await tester.pumpWidget(tree(disabled: true));
    expect(BenchmarkProbe.eventTerminateVisitCount, 3);
    expect(EventDispatcher.debugRetainingHostCount, 0);
    await tester.pump(Duration(milliseconds: 400));
    expect(taps, 0);
    expect(doubles, 0);
  });

  testWidgets('未启用键盘激活且未监听重复时，按键只派发原始事件且不分配键盘状态', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final calls = <String>[];
    await pumpEventDiv(
      tester,
      Div(
        focusNode: node,
        style: eventTestDefaultStyle,
        event: Event(
          onTap: (_) => calls.add('tap'),
          onKeyDown: (_) => calls.add('down'),
          onKeyUp: (_) => calls.add('up'),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyDownEvent(key);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyUpEvent(key);
    }
    expect(calls, ['down', 'up', 'down', 'up']);
    expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 0);
    expect(EventDispatcher.debugRetainingHostCount, 0);
  });

  testWidgets('按钮键盘激活按需分配状态，切回普通点击后释放', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    var taps = 0;
    await pumpEventDiv(
      tester,
      Div(
        focusNode: node,
        style: eventTestDefaultStyle,
        event: Event(
          config: const EventConfig(keyboardActivation: .button),
          onTap: (_) => taps++,
        ),
      ),
    );
    final dispatcher = EventDispatcher.of(tester.renderObject<RenderBox>(find.byType(Div)))!;
    node.requestFocus();
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 0);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(dispatcher.isTapPressed, isTrue);
    expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump(Duration(milliseconds: 200));
    expect(taps, 1);
    expect(dispatcher.isTapPressed, isFalse);

    await pumpEventDiv(
      tester,
      Div(
        style: eventTestDefaultStyle,
        event: Event(onTap: (_) => taps++),
      ),
    );
    expect(EventDispatcher.of(tester.renderObject<RenderBox>(find.byType(Div))), same(dispatcher));
    expect(dispatcher.debugRetainedStates, isNot(contains('keyboard')));
    expect(BenchmarkProbe.eventTapSequenceInstantiateCount, 0);
    expect(BenchmarkProbe.eventScaleStateInstantiateCount, 0);
    expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 0);
    await tester.tapAt(Offset(30, 30));
    await tester.pump(Duration(milliseconds: 200));
    expect(taps, 2);
  });

  testWidgets('双击按需创建连击窗口，移除连击声明后恢复独立单击', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    var doubles = 0;
    final counts = <int>[];
    final dispatcher = host.leafDispatcher..event = Event(onDoubleTap: (_) => doubles++);
    expect(BenchmarkProbe.eventTapSequenceInstantiateCount, 0);

    for (var index = 0; index < 2; index++) {
      host.tap(
        pointer: index + 1,
        position: Offset(30, 30),
        downTime: Duration(milliseconds: index * 60),
        upTime: Duration(milliseconds: index * 60 + 16),
      );
    }
    expect(doubles, 1);
    expect(BenchmarkProbe.eventTapSequenceInstantiateCount, greaterThan(0));

    host.tap(
      pointer: 3,
      position: Offset(30, 30),
      downTime: Duration(milliseconds: 160),
      upTime: Duration(milliseconds: 176),
    );
    expect(dispatcher.debugRetainedStates, contains('tapSequence'));
    dispatcher.event = Event(onTap: (event) => counts.add(event.tapCount));
    expect(dispatcher.debugRetainedStates, isNot(contains('tapSequence')));
    host.tap(
      pointer: 4,
      position: Offset(30, 30),
      downTime: Duration(milliseconds: 220),
      upTime: Duration(milliseconds: 236),
    );
    await tester.pump(Duration(milliseconds: 400));
    expect(counts, [1]);
    expect(doubles, 1);
    expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 0);
    expect(BenchmarkProbe.eventScaleStateInstantiateCount, 0);
    expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 0);
  });

  testWidgets('双指缩放按需创建状态，移除能力后不影响普通点击', (tester) async {
    final host = DispatcherTestHost.chain(size: Size(400, 200));
    addTearDown(host.dispose);
    final phases = <String>[];
    final scales = <double>[];
    var taps = 0;
    final dispatcher = host.leafDispatcher
      ..event = Event(
        onScaleStart: (_) => phases.add('scaleStart'),
        onScaleUpdate: (event) {
          phases.add('scaleUpdate');
          scales.add(event.scale);
        },
        onScaleEnd: (_) => phases.add('scaleEnd'),
      );
    expect(BenchmarkProbe.eventScaleStateInstantiateCount, 0);
    host.dispatch(PointerDownEvent(pointer: 1, position: Offset(100, 100)));
    host.dispatch(PointerDownEvent(pointer: 2, position: Offset(200, 100)));
    expect(phases, isEmpty);
    host.dispatch(PointerMoveEvent(pointer: 2, position: Offset(260, 100), delta: Offset(60, 0)));
    host.dispatch(PointerMoveEvent(pointer: 2, position: Offset(300, 100), delta: Offset(40, 0)));
    host.dispatch(PointerUpEvent(pointer: 1, position: Offset(100, 100)));
    host.dispatch(PointerUpEvent(pointer: 2, position: Offset(300, 100)));

    expect(phases, ['scaleStart', 'scaleUpdate', 'scaleEnd']);
    expect(scales.single, closeTo(1.25, 1e-9));
    expect(BenchmarkProbe.eventScaleStateInstantiateCount, greaterThan(0));
    dispatcher.event = Event(onTap: (_) => taps++);
    expect(dispatcher.debugRetainedStates, isNot(contains('scale')));
    host.tap(pointer: 3, downTime: Duration.zero, upTime: Duration(milliseconds: 16), position: Offset(30, 30));
    await tester.pump(Duration(milliseconds: 200));
    expect(taps, 1);
    expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 0);
    expect(BenchmarkProbe.eventTapSequenceInstantiateCount, 0);
  });

  testWidgets('实际拖动创建速度采样并保留非零结束速度', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    Velocity? released;
    var starts = 0;
    host.leafDispatcher.event = Event(
      config: EventConfig(dragStartDistance: 3),
      onHorizontalDragStart: (_) => starts++,
      onHorizontalDragEnd: (event) => released = event.velocity,
    );
    expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 0);
    host.dispatch(PointerDownEvent(pointer: 1, position: Offset(20, 20)));
    for (var index = 1; index <= 3; index++) {
      host.dispatch(
        PointerMoveEvent(
          pointer: 1,
          position: Offset(20.0 + index * 20, 20),
          delta: Offset(20, 0),
          timeStamp: Duration(milliseconds: index * 16),
        ),
      );
    }
    host.dispatch(PointerUpEvent(pointer: 1, position: Offset(80, 20), timeStamp: Duration(milliseconds: 50)));
    expect(starts, 1);
    expect(released, isNotNull);
    expect(released!.pixelsPerSecond.dx, greaterThan(0));
    expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 1);
    expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 0);
    expect(BenchmarkProbe.eventTapSequenceInstantiateCount, 0);
    expect(BenchmarkProbe.eventScaleStateInstantiateCount, 0);
    await tester.pump(Duration(milliseconds: 200));
  });

  testWidgets('路线只为宿主声明的手势创建点击、拖拽、缩放参与对象', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final dispatcher = host.leafDispatcher;
    final phases = <String>[];
    var pointer = 0;
    // 每次走完一条越过起拖距离的完整路线，返回点击、拖拽、缩放参与对象的创建次数。
    List<int> stroke(Event event) {
      dispatcher.event = event;
      BenchmarkProbe.reset();
      phases.clear();
      pointer++;
      host.dispatch(PointerDownEvent(pointer: pointer, position: Offset(20, 20)));
      for (var index = 1; index <= 3; index++) {
        host.dispatch(
          PointerMoveEvent(
            pointer: pointer,
            position: Offset(20.0 + index * 20, 20),
            delta: Offset(20, 0),
            timeStamp: Duration(milliseconds: index * 16),
          ),
        );
      }
      host.dispatch(PointerUpEvent(pointer: pointer, position: Offset(80, 20), timeStamp: Duration(milliseconds: 50)));
      return [
        BenchmarkProbe.eventRouteTapsInstantiateCount,
        BenchmarkProbe.eventRouteDragsInstantiateCount,
        BenchmarkProbe.eventRouteScalesInstantiateCount,
      ];
    }

    expect(
      stroke(
        Event(
          onPointerDown: (_) => phases.add('pointerDown'),
          onPointerMove: (_) => phases.add('pointerMove'),
          onPointerUp: (_) => phases.add('pointerUp'),
        ),
      ),
      [0, 0, 0],
    );
    expect(phases, ['pointerDown', 'pointerMove', 'pointerMove', 'pointerMove', 'pointerUp']);
    expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 0);

    expect(
      stroke(
        Event(
          onTapDown: (_) => phases.add('tapDown'),
          onTapUp: (_) => phases.add('tapUp'),
          onTap: (_) => phases.add('tap'),
          config: EventConfig(tapCancelDistance: 100),
        ),
      ),
      [1, 0, 0],
    );
    expect(phases, ['tapDown', 'tapUp', 'tap']);
    expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 0);

    expect(
      stroke(
        Event(onHorizontalDragStart: (_) => phases.add('dragStart'), onHorizontalDragEnd: (_) => phases.add('dragEnd')),
      ),
      [0, 1, 0],
    );
    expect(phases, ['dragStart', 'dragEnd']);

    expect(stroke(Event(onScaleStart: (_) => phases.add('scaleStart'), onScaleEnd: (_) => phases.add('scaleEnd'))), [
      0,
      0,
      1,
    ]);
    expect(phases, ['scaleStart', 'scaleEnd']);

    expect(
      stroke(
        Event(
          onTap: (_) => phases.add('tap'),
          onHorizontalDragStart: (_) => phases.add('dragStart'),
          onScaleStart: (_) => phases.add('scaleStart'),
        ),
      ),
      [1, 1, 1],
    );
    await tester.pump(Duration(milliseconds: 200));
    expect(dispatcher.debugRetainedStates, isEmpty);
  });

  testWidgets('按住途中补上拖拽声明时才为路线创建拖拽参与对象', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final dispatcher = host.leafDispatcher;
    final phases = <String>[];
    dispatcher.event = Event(
      onTapDown: (_) => phases.add('tapDown'),
      onTapCancel: (_) => phases.add('tapCancel'),
      config: EventConfig(tapCancelDistance: 100),
    );
    host.dispatch(PointerDownEvent(pointer: 1, position: Offset(20, 20)));
    expect(BenchmarkProbe.eventRouteTapsInstantiateCount, 1);
    expect(BenchmarkProbe.eventRouteDragsInstantiateCount, 0);

    dispatcher.event = Event(
      onTapDown: (_) => phases.add('tapDown'),
      onTapCancel: (_) => phases.add('tapCancel'),
      config: EventConfig(tapCancelDistance: 100),
      onHorizontalDragStart: (_) => phases.add('dragStart'),
      onHorizontalDragEnd: (_) => phases.add('dragEnd'),
    );
    expect(BenchmarkProbe.eventRouteDragsInstantiateCount, 1);
    for (var index = 1; index <= 3; index++) {
      host.dispatch(
        PointerMoveEvent(
          pointer: 1,
          position: Offset(20.0 + index * 20, 20),
          delta: Offset(20, 0),
          timeStamp: Duration(milliseconds: index * 16),
        ),
      );
    }
    host.dispatch(PointerUpEvent(pointer: 1, position: Offset(80, 20), timeStamp: Duration(milliseconds: 50)));

    expect(phases, ['tapDown', 'dragStart', 'dragEnd']);
    expect(BenchmarkProbe.eventRouteTapsInstantiateCount, 1);
    expect(BenchmarkProbe.eventRouteDragsInstantiateCount, 1);
    expect(BenchmarkProbe.eventRouteScalesInstantiateCount, 0);
    await tester.pump(Duration(milliseconds: 200));
    expect(dispatcher.debugRetainedStates, isEmpty);
  });
}

void _expectNoOptionalAllocations() {
  expect(BenchmarkProbe.eventTapSequenceInstantiateCount, 0);
  expect(BenchmarkProbe.eventKeyboardStateInstantiateCount, 0);
  expect(BenchmarkProbe.eventScaleStateInstantiateCount, 0);
  expect(BenchmarkProbe.eventVelocityBufferInstantiateCount, 0);
}
