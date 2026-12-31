import 'package:core_widgets/cores.dart' show EventEngin, PointerEventDetails;
import 'package:core_widgets/event.dart' show Event, EventConfig;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInput;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dispatcher_test_host.dart';

void main() {
  testWidgets('Down 中被父级取消的宿主不能被后续重复命中重新加入', (tester) async {
    final tree = DispatcherTestHost.chain(depth: 2);
    addTearDown(tree.dispose);
    final log = <String>[];
    tree.leafDispatcher.event = Event(
      onPointerDown: (_) => log.add('down'),
      onPointerCancel: (_) => log.add('cancel'),
      onPointerUp: (_) => log.add('up'),
    );
    tree.rootDispatcher.event = Event(
      onPointerDown: (_) => tree.leafDispatcher.cancel(),
      onPointerUp: (_) => log.add('parent-up'),
    );
    final path = [
      for (final i in [1, 0, 1]) BoxHitTestEntry(tree.nodes[i], Offset.zero),
    ];
    EventInput.dispatch(const PointerDownEvent(pointer: 1), path);
    EventInput.dispatch(const PointerUpEvent(pointer: 1), path);
    expect(log, ['down', 'cancel', 'parent-up']);
  });

  testWidgets('第一指 Down 回调同步送入第二指后，点击仍用各自的命中矩阵', (tester) async {
    final tree = DispatcherTestHost.chain();
    addTearDown(tree.dispose);
    final log = <(int, Offset)>[];
    const point = Offset(40, 40);
    final scaled = BoxHitTestResult()
      ..addWithPaintTransform(
        transform: Matrix4.diagonal3Values(2, 2, 1),
        position: point,
        hitTest: (result, p) {
          result.add(BoxHitTestEntry(tree.nodes.single, p));
          return true;
        },
      );
    final plain = [BoxHitTestEntry(tree.nodes.single, point)];
    late Iterable<HitTestEntry> second;
    tree.leafDispatcher.event = Event(
      onPointerDown: (e) {
        if (e.pointer == 1) EventInput.dispatch(const PointerDownEvent(pointer: 2, position: point), second);
      },
      onTapDown: (e) => log.add((e.pointer, e.localPosition)),
    );
    for (final scaleFirst in [true, false]) {
      final first = scaleFirst ? scaled.path : plain;
      second = scaleFirst ? plain : scaled.path;
      EventInput.dispatch(const PointerDownEvent(pointer: 1, position: point), first);
      EventInput.dispatch(const PointerUpEvent(pointer: 2, position: point), second);
      EventInput.dispatch(const PointerUpEvent(pointer: 1, position: point), first);
    }
    const half = Offset(20, 20);
    expect(log, [(2, point), (1, half), (2, half), (1, point)]);
  });

  for (final scaledFirst in [true, false]) {
    testWidgets('拖动回调内换指，部分消费仍按原指矩阵换算且可交回（scaledFirst=$scaledFirst）', (tester) async {
      final tree = DispatcherTestHost.chain();
      addTearDown(tree.dispose);
      const point = Offset(40, 40);
      final scaled = BoxHitTestResult()
        ..addWithPaintTransform(
          transform: Matrix4.diagonal3Values(2, 2, 1),
          position: point,
          hitTest: (result, p) {
            result.add(BoxHitTestEntry(tree.nodes.single, p));
            return true;
          },
        );
      final plain = [BoxHitTestEntry(tree.nodes.single, point)];
      final a = scaledFirst ? scaled.path : plain, b = scaledFirst ? plain : scaled.path;
      final one = TestPointer(1), two = TestPointer(2);
      final log = <(int, double, double, double)>[];
      var starts = 0, ends = 0;
      tree.leafDispatcher.event = Event(
        config: const EventConfig(dragStartDistance: 2),
        onHorizontalDragStart: (_) => starts++,
        onHorizontalDragUpdate: (e) {
          if (log.isEmpty) EventInput.dispatch(two.down(point), b);
          expect(e.consumePrimaryDelta(.horizontal, 4), 4);
          log.add((e.pointer, e.localDelta.dx, e.remainingDelta.dx, e.remainingLocalDelta.dx));
        },
        onHorizontalDragEnd: (_) => ends++,
      );
      EventInput.dispatch(one.down(point), a);
      EventInput.dispatch(one.move(const Offset(50, 40)), a);
      EventInput.dispatch(one.move(const Offset(62, 40)), a);
      EventInput.dispatch(two.move(const Offset(52, 40)), b);
      EventInput.dispatch(two.up(), b);
      EventInput.dispatch(one.move(const Offset(74, 40)), a);
      EventInput.dispatch(one.up(), a);
      final x = scaledFirst ? 2.0 : 1.0, y = scaledFirst ? 1.0 : 2.0;
      expect(log, [(1, 12 / x, 8, 8 / x), (2, 12 / y, 8, 8 / y), (1, 12 / x, 8, 8 / x)]);
      expect((starts, ends), (1, 1));
    });
  }

  for (final move in [false, true]) {
    testWidgets('边界查询同步禁用叶子，不能重复取消或吃掉父级点击（move=$move）', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final log = <String>[];
      final leaf = host.leafDispatcher;
      leaf.event = Event(onTapCancel: (_) => log.add('cancel'), onTap: (_) => log.add('child'));
      host.rootDispatcher.event = Event(onTap: (_) => log.add('parent'));
      leaf.hitBoundsContainsGlobal = (_) {
        leaf.disabled = true;
        return false;
      };
      host.dispatch(const PointerDownEvent(pointer: 1));
      if (move) host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(5, 0)));
      host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(5, 0)));
      expect(log, ['cancel', 'parent']);
      await tester.pump(const Duration(milliseconds: 100));
      expect(leaf.debugRetainedStates, isEmpty);
    });
  }

  testWidgets('移回时恢复按压同步禁用叶子，父路线仍在也不能补发叶子 TapDown', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final leaf = host.leafDispatcher;
    final counts = <int>[];
    var shown = 0, ups = 0;
    host.rootDispatcher.event = Event(onPointerUp: (_) => ups++);
    leaf.event = Event(onTapDown: (e) => counts.add(e.pointerCount));
    leaf.onTapChanged = (visible) {
      if (visible && ++shown == 2) leaf.disabled = true;
    };
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    host.dispatch(mouse.down(Offset(10, 10)));
    host.dispatch(mouse.move(Offset(300, 10)));
    host.dispatch(mouse.move(Offset(10, 10)));
    expect(leaf.pointerCount, 0);
    host.dispatch(mouse.up());
    expect(shown, 2);
    expect(counts, [1]);
    expect(ups, 1);
  });

  for (final drag in [false, true]) {
    testWidgets('Move 内撤掉中间层和替换父回调：不重发，保留默认决策和各层独立位移（drag=$drag）', (_) async {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      final calls = <String>[];
      host.rootDispatcher.event = Event(onPointerMove: (_) => calls.add('old'));
      host.dispatchers[1].event = Event(onPointerMove: (_) => calls.add('middle'));
      host.leafDispatcher.event = Event(
        config: const EventConfig(dragStartDistance: 2),
        onHorizontalDragStart: drag ? (_) => calls.add('start') : null,
        onPointerMove: (e) {
          calls.add('child');
          e.preventDefault();
          e.consumeAllDelta();
          host.dispatchers[1].disabled = true;
          host.rootDispatcher.event = Event(
            onPointerMove: (parent) {
              calls.add('parent');
              expect(parent.defaultPrevented, isTrue);
              expect(parent.pointerCount, 1);
              expect(parent.remainingDelta, const Offset(8, 3));
            },
          );
        },
      );
      host.dispatch(const PointerDownEvent(pointer: 1));
      host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(8, 3), delta: Offset(8, 3)));
      host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(8, 3)));
      expect(calls, ['child', if (drag) 'start', 'parent']);
    });
  }

  testWidgets('Move 回调抛错也会撤销消费权，父级仍收到自己的位移和默认决策', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    late PointerEventDetails saved;
    var received = false;
    host.leafDispatcher.event = Event(
      onPointerMove: (event) {
        saved = event;
        event.preventDefault();
        throw StateError('move');
      },
    );
    host.rootDispatcher.event = Event(
      onPointerMove: (event) {
        received = event.defaultPrevented && event.consumeAllDelta() == const Offset(4, 1);
      },
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(4, 1), delta: Offset(4, 1)));
    expect(tester.takeException(), isA<StateError>());
    expect(received, isTrue);
    expect(saved.eagerGesture(), isFalse);
    expect(saved.consumeAllDelta(), Offset.zero);
    expect(saved.remainingDelta, const Offset(4, 1));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(4, 1)));
  });

  testWidgets('原始 Up 里重用指针会结清旧拖拽，新按下可以独立起拖', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final log = <String>[];
    final leaf = host.leafDispatcher;
    leaf.event = Event(
      config: const EventConfig(dragStartDistance: 1),
      onDragStart: (e) => log.add('start ${e.globalX}'),
      onDragEnd: (_) => log.add('end'),
      onDragCancel: (_) => log.add('cancel'),
      onPointerUp: (e) {
        if (e.globalX == 5) host.dispatch(const PointerDownEvent(pointer: 1, position: Offset(20, 0)));
      },
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(5, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(5, 0)));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(25, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(25, 0)));
    expect(log, ['start 5.0', 'cancel', 'start 25.0', 'end']);
    expect(leaf.debugRetainedStates, isEmpty);
  });

  testWidgets('交接中的 Up 回调重按同号，原拖拽只回给仍按下的另一指', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final log = <String>[];
    host.leafDispatcher.event = Event(
      config: const EventConfig(dragStartDistance: 1),
      onPointerUp: (e) {
        if (e.pointer == 2 && e.globalX == 30) {
          host.dispatch(const PointerDownEvent(pointer: 2, position: Offset(100, 0)));
        }
      },
      onDragStart: (e) => log.add('start ${e.pointer}'),
      onDragUpdate: (e) => log.add('${e.pointer}:${e.delta.dx}'),
      onDragEnd: (e) => log.add('end ${e.pointer}:${e.dragOffset.dx}'),
      onDragCancel: (_) => log.add('cancel'),
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(5, 0)));
    host.dispatch(const PointerDownEvent(pointer: 2, position: Offset(20, 0)));
    host.dispatch(const PointerMoveEvent(pointer: 2, position: Offset(30, 0)));
    host.dispatch(const PointerUpEvent(pointer: 2, position: Offset(30, 0)));
    host.dispatch(const PointerMoveEvent(pointer: 2, position: Offset(103, 0)));
    host.dispatch(const PointerUpEvent(pointer: 2, position: Offset(103, 0)));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(9, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(10, 0)));
    expect(log, ['start 1', '2:10.0', '2:3.0', '1:4.0', 'end 1:18.0']);
    expect(host.leafDispatcher.debugRetainedStates, isEmpty);
  });

  testWidgets('取消回调再次重用指针，最晚一次按下生效且不吃到上一轮的释放', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final downs = <double>[], taps = <double>[];
    host.leafDispatcher.event = Event(
      config: const EventConfig(dragStartDistance: 1),
      onPointerDown: (e) => downs.add(e.globalX),
      onPointerUp: (e) {
        if (e.globalX == 5) host.dispatch(const PointerDownEvent(pointer: 1, position: Offset(20, 0)));
      },
      onDragStart: (_) {},
      onDragCancel: (_) => host.dispatch(const PointerDownEvent(pointer: 1, position: Offset(40, 0))),
      onTap: (e) => taps.add(e.globalX),
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(5, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(5, 0)));
    expect(downs, [0, 40]);
    expect(host.leafDispatcher.pressed, isTrue);
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(40, 0)));
    expect(taps, [40]);
    await tester.pump(const Duration(milliseconds: 100));
    expect(host.leafDispatcher.debugRetainedStates, isEmpty);
  });

  testWidgets('DragEnd 里重用编号，旧路线不得释放新一轮的样式反馈', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final feedback = <bool>[];
    final leaf = host.leafDispatcher;
    leaf.onTapChanged = feedback.add;
    leaf.event = Event(
      config: const EventConfig(dragStartDistance: 1),
      onDragEnd: (_) => host.dispatch(const PointerDownEvent(pointer: 1, kind: .mouse, position: Offset(50, 0))),
    );
    host.dispatch(const PointerDownEvent(pointer: 1, kind: .mouse));
    host.dispatch(const PointerMoveEvent(pointer: 1, kind: .mouse, position: Offset(25, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, kind: .mouse, position: Offset(25, 0)));
    expect(leaf.pressed, isTrue);
    expect(feedback, [true, false, true]);
    host.dispatch(const PointerUpEvent(pointer: 1, kind: .mouse, position: Offset(50, 0)));
    expect(feedback, [true, false, true, false]);
  });

  testWidgets('同号指针已开始另一轮，旧 Move 即使还在回调内也不能认领新路线', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    bool? claimed;
    final log = <String>[];
    host.rootDispatcher.event = Event(
      onPointerDown: (_) => log.add('down'),
      onPointerUp: (_) => log.add('up'),
      onPointerCancel: (_) => log.add('cancel'),
    );
    host.leafDispatcher.event = Event(
      onPointerMove: (e) {
        host.dispatch(PointerUpEvent(pointer: e.pointer));
        host.dispatch(PointerDownEvent(pointer: e.pointer, position: const Offset(18, 0)));
        claimed = e.eagerGesture();
      },
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(5, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(18, 0)));
    expect(claimed, isFalse);
    expect(log, ['down', 'up', 'down', 'up']);
  });

  for (final raw in [true, false]) {
    testWidgets('同指重入时先完成当笔父子消费，不吞未截断的移动（raw=$raw）', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      const config = EventConfig(dragStartDistance: 1);
      final child = <double>[], parent = <double>[];
      void next() {
        host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(30, 0)));
        host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(31, 0)));
      }

      host.leafDispatcher.event = Event(
        config: config,
        onPointerMove: raw
            ? (e) {
                if (e.globalX == 20) next();
              }
            : null,
        onDragUpdate: (e) {
          child.add(e.delta.dx);
          e.consumeDelta(const Offset(4, 0));
          if (!raw && e.globalX == 20) next();
        },
        onDragEnd: (e) => child.add(e.dragOffset.dx),
      );
      host.rootDispatcher.event = Event(
        config: config,
        onDragUpdate: (e) => parent.add(e.consumeAllDelta().dx),
        onDragEnd: (e) => parent.add(e.dragOffset.dx),
      );
      host.dispatch(const PointerDownEvent(pointer: 1));
      host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(10, 0)));
      host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(20, 0)));
      expect(child, [10, 10, 21]);
      expect(parent, [6, 6, 21]);
    });
  }

  testWidgets('取消中更新一轮按下再抬起，较早排队的按下不复活', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final downs = <double>[];
    host.leafDispatcher.event = Event(
      config: const EventConfig(dragStartDistance: 1),
      onPointerDown: (e) => downs.add(e.globalX),
      onDragCancel: (_) {
        host.dispatch(const PointerDownEvent(pointer: 1, position: Offset(40, 0)));
        host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(40, 0)));
      },
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(5, 0)));
    host.dispatch(const PointerDownEvent(pointer: 1, position: Offset(20, 0)));
    expect(downs, [0, 40]);
    expect(host.leafDispatcher.pointerCount, 0);
  });

  testWidgets('DragUpdate 内同步再移动一笔，内外位移各结算一次', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final offsets = <double>[];
    host.leafDispatcher.event = Event(
      config: const EventConfig(dragStartDistance: 1),
      onDragUpdate: (e) {
        offsets.add(e.delta.dx);
        if (e.globalX == 20) host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(30, 0)));
      },
      onDragEnd: (e) => offsets.add(e.dragOffset.dx),
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(10, 0)));
    host.dispatch(const PointerMoveEvent(pointer: 1, position: Offset(20, 0)));
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(31, 0)));
    expect(offsets, [10, 10, 21]);
  });

  for (final raw in [true, false]) {
    testWidgets('截断后同步抬手，外层只补最后移动点到 Up 的差值（raw=$raw）', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      const config = EventConfig(dragStartDistance: 1);
      final offsets = <double>[];
      void release() => host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(32, 0)));
      host.leafDispatcher.event = Event(
        config: config,
        onPointerMove: raw
            ? (e) {
                if (e.globalX != 30) return;
                e.stopPropagation();
                release();
              }
            : null,
        onDragUpdate: raw
            ? null
            : (e) {
                if (e.globalX != 30) return;
                e.stopPropagation();
                release();
              },
      );
      host.rootDispatcher.event = Event(
        config: config,
        onDragUpdate: (e) => offsets.add(e.delta.dx),
        onDragEnd: (e) => offsets.add(e.dragOffset.dx),
      );
      host.dispatch(const PointerDownEvent(pointer: 1));
      for (final x in [10.0, 20.0, 30.0]) {
        host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(x, 0)));
      }
      expect(offsets, [10, 12]);
      expect(host.rootDispatcher.dragging, isFalse);
    });
  }

  testWidgets('TapUp 内重用指针编号，旧路线不得派发后续 TapUp 和 Tap', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final log = <String>[];
    host.rootDispatcher.event = Event(onTapUp: (_) => log.add('parent up'), onTap: (_) => log.add('parent tap'));
    host.leafDispatcher.event = Event(
      onTapUp: (e) {
        log.add('child up');
        if (log.length == 1) host.dispatch(PointerDownEvent(pointer: e.pointer, position: const Offset(20, 20)));
      },
      onTap: (_) => log.add('child tap'),
    );
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerUpEvent(pointer: 1));
    expect(log, ['child up']);
    host.dispatch(const PointerUpEvent(pointer: 1, position: Offset(20, 20)));
    expect(log, ['child up', 'child up', 'parent up', 'child tap', 'parent tap']);
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('计算点击局部坐标时移除监听，不调用缓存的回调', (tester) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final leaf = host.leafDispatcher;
    leaf.event = Event(onTap: (_) => fail('旧点击'), onDoubleTap: (_) => fail('旧双击'));
    leaf.localPositionResolver = (box, position, details) {
      leaf.event = null;
      return position;
    };
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerUpEvent(pointer: 1));
    expect(leaf.event, isNull);
    expect(leaf.debugRetainedStates, isEmpty);
  });

  testWidgets('tapUp replacing event does not fire tap into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onTapUp: (event) {
          phases.add('old:tapUp');
          dispatcher.event = Event(onTap: (_) => phases.add('new:tap'));
        },
        onTap: (_) => phases.add('old:tap'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, <String>['old:tapUp']);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('pointerUp replacing event does not fire tap into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onPointerUp: (event) {
          phases.add('old:pointerUp');
          dispatcher.event = Event(onTapUp: (_) => phases.add('new:tapUp'), onTap: (_) => phases.add('new:tap'));
        },
        onTapUp: (_) => phases.add('old:tapUp'),
        onTap: (_) => phases.add('old:tap'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, <String>['old:pointerUp']);
    expect(dispatcher.pressVisible, isFalse);
  });

  testWidgets('pointerMove replacing event does not start drag or leave tap alive for replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        config: EventConfig(dragStartDistance: 3),
        onPointerMove: (event) {
          phases.add('old:pointerMove');
          dispatcher.event = Event(
            config: EventConfig(dragStartDistance: 3),
            onDragStart: (_) => phases.add('new:dragStart'),
            onTap: (_) => phases.add('new:tap'),
          );
        },
        onDragStart: (_) => phases.add('old:dragStart'),
        onTap: (_) => phases.add('old:tap'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 1, position: Offset(4, 0)), entry);

    expect(phases, <String>['old:pointerMove']);
    expect(dispatcher.pressVisible, isFalse);
  });

  testWidgets('撤掉声明时 PointerCancel 重新指定原声明：保留声明，仍结清原手势的 TapCancel', (_) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, .zero);
    final input = EventEngin(box, null);
    addTearDown(input.dispose);
    final calls = <String>[];
    late final Event original;
    original = Event(
      onPointerCancel: (_) {
        calls.add('pointer');
        input.event = original;
      },
      onTapCancel: (_) => calls.add('tap'),
    );
    input.event = original;
    input.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: .new(20, 20)), entry);
    input.event = null;

    expect(calls, ['pointer', 'tap']);
    expect(input.event, same(original));
    expect(input.pressVisible, isFalse);
    expect(input.debugRetainedStates, isEmpty);
  });

  testWidgets('pointerCancel replacing event does not fire cancel into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onPointerCancel: (event) {
          phases.add('old:pointerCancel');
          dispatcher.event = Event(onTapCancel: (_) => phases.add('new:tapCancel'));
        },
        onTapCancel: (_) => phases.add('old:tapCancel'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerCancelEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, <String>['old:pointerCancel']);
    expect(dispatcher.pressVisible, isFalse);
  });

  testWidgets('event removal cancel replacement does not emit panZoomEnd into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onTapCancel: (event) {
          phases.add('old:tapCancel');
          dispatcher.event = Event(onPointerPanZoomEnd: (_) => phases.add('new:pointerPanZoomEnd'));
        },
        onPointerPanZoomStart: (_) => phases.add('old:pointerPanZoomStart'),
        onPointerPanZoomEnd: (_) => phases.add('old:pointerPanZoomEnd'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset.zero), entry);
    dispatcher.dispatchTestPointer(const PointerPanZoomStartEvent(pointer: 2, position: Offset(20, 20)), entry);

    dispatcher.event = null;

    expect(phases, <String>['old:pointerPanZoomStart', 'old:tapCancel']);
    expect(dispatcher.event, isNotNull);
  });

  testWidgets('passive drag acceptance does not invoke tap cancel replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        config: EventConfig(dragStartDistance: 3),
        onTapCancel: (event) {
          phases.add('old:tapCancel');
          dispatcher.event = Event(
            config: EventConfig(dragStartDistance: 3),
            onDragStart: (_) => phases.add('new:dragStart'),
          );
        },
        onDragStart: (_) => phases.add('old:dragStart'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );

    expect(phases, <String>['old:dragStart']);
    dispatcher.dispatchTestPointer(PointerUpEvent(pointer: 1, position: Offset(4, 0)), entry);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('pointerDown replacing event rejects the pending longPress callback', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        config: EventConfig(longPressDelay: Duration(milliseconds: 20)),
        onPointerDown: (event) {
          phases.add('old:pointerDown');
          dispatcher.event = Event(
            config: EventConfig(longPressDelay: Duration(milliseconds: 20)),
            onLongPress: (_) => phases.add('new:longPress'),
          );
        },
        onLongPress: (_) => phases.add('old:longPress'),
      );
    addTearDown(dispatcher.dispose);

    _dispatch(dispatcher, entry, const PointerDownEvent(pointer: 1, position: Offset.zero));
    await tester.pump(const Duration(milliseconds: 40));

    expect(phases, <String>['old:pointerDown']);
  });

  testWidgets('drag cancel replacing event during scale takeover does not emit scaleStart', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        config: EventConfig(dragStartDistance: 3),
        onDragStart: (_) => phases.add('old:dragStart'),
        onDragCancel: (event) {
          phases.add('old:dragCancel');
          dispatcher.event = Event(onScaleStart: (_) => phases.add('new:scaleStart'));
        },
        onScaleStart: (_) => phases.add('old:scaleStart'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 2, position: Offset(100, 0)), entry);
    await tester.pump();
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(pointer: 2, position: Offset(160, 0), delta: Offset(60, 0)),
      entry,
    );

    expect(phases, <String>['old:dragStart', 'old:dragCancel']);
  });

  testWidgets('forward tapUp replacing event does not fire forwardTap into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onForwardTapDown: (_) => phases.add('old:forwardTapDown'),
        onForwardTapUp: (event) {
          phases.add('old:forwardTapUp');
          dispatcher.event = Event(onForwardTap: (_) => phases.add('new:forwardTap'));
        },
        onForwardTap: (_) => phases.add('old:forwardTap'),
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(
      const PointerDownEvent(
        pointer: 1,
        position: Offset(10, 10),
        kind: PointerDeviceKind.mouse,
        buttons: kForwardMouseButton,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset(10, 10), kind: PointerDeviceKind.mouse),
      entry,
    );

    expect(phases, <String>['old:forwardTapDown', 'old:forwardTapUp']);
  });

  testWidgets('secondary tapUp replacing event does not fire secondaryTap into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onSecondaryTapDown: (_) => phases.add('old:secondaryTapDown'),
        onSecondaryTapUp: (event) {
          phases.add('old:secondaryTapUp');
          dispatcher.event = Event(onSecondaryTap: (_) => phases.add('new:secondaryTap'));
        },
        onSecondaryTap: (_) => phases.add('old:secondaryTap'),
      );
    addTearDown(dispatcher.dispose);

    _dispatch(
      dispatcher,
      entry,
      const PointerDownEvent(
        pointer: 1,
        position: Offset(10, 10),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      ),
    );
    _dispatch(
      dispatcher,
      entry,
      const PointerUpEvent(pointer: 1, position: Offset(10, 10), kind: PointerDeviceKind.mouse),
    );

    expect(phases, <String>['old:secondaryTapDown', 'old:secondaryTapUp']);
  });

  testWidgets('tertiary tapUp replacing event does not fire tertiaryTap into replacement', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onTertiaryTapDown: (_) => phases.add('old:tertiaryTapDown'),
        onTertiaryTapUp: (event) {
          phases.add('old:tertiaryTapUp');
          dispatcher.event = Event(onTertiaryTap: (_) => phases.add('new:tertiaryTap'));
        },
        onTertiaryTap: (_) => phases.add('old:tertiaryTap'),
      );
    addTearDown(dispatcher.dispose);

    _dispatch(
      dispatcher,
      entry,
      const PointerDownEvent(
        pointer: 1,
        position: Offset(10, 10),
        kind: PointerDeviceKind.mouse,
        buttons: kTertiaryButton,
      ),
    );
    _dispatch(
      dispatcher,
      entry,
      const PointerUpEvent(pointer: 1, position: Offset(10, 10), kind: PointerDeviceKind.mouse),
    );

    expect(phases, <String>['old:tertiaryTapDown', 'old:tertiaryTapUp']);
  });

  testWidgets('scale update replacing event does not fire rotationUpdate into replacement', (_) async {
    final box = _attachedBox();

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onScaleStart: (_) => phases.add('old:scaleStart'),
        onScaleUpdate: (event) {
          phases.add('old:scaleUpdate');
          dispatcher.event = Event(onRotationUpdate: (_) => phases.add('new:rotationUpdate'));
        },
        onRotationUpdate: (_) => phases.add('old:rotationUpdate'),
      );
    addTearDown(dispatcher.dispose);

    final scale = DispatcherScaleGesture.start(
      dispatcher,
      BoxHitTestEntry(box, Offset.zero),
      focalPoint: const Offset(4, 0),
    );
    scale.moveTo(const Offset(4, 20));

    expect(phases, <String>['old:scaleStart', 'old:scaleUpdate']);
  });

  testWidgets('pointerMove no longer bubbles from child to parent', (tester) async {
    final pair = _attachedPair();

    var parentMoves = 0;
    var childMoves = 0;
    final childDispatcher = EventEngin(pair.child, null)
      ..localPositionResolver = (target, globalPosition, callback) {
        if (identical(target, pair.child)) return globalPosition / 2.0;
        if (identical(target, pair.parent)) return globalPosition;
        return target.globalToLocal(globalPosition);
      }
      ..event = Event(
        onPointerMove: (event) {
          childMoves++;
          event.consumeDelta(const Offset(4, 0));
        },
      );
    final parentDispatcher = EventEngin(pair.parent, null)
      ..event = Event(
        onPointerMove: (event) {
          parentMoves++;
        },
      );
    addTearDown(childDispatcher.dispose);
    addTearDown(parentDispatcher.dispose);

    const down = PointerDownEvent(pointer: 42, position: Offset(10, 20));
    childDispatcher.dispatchTestPointer(down, BoxHitTestEntry(pair.child, Offset.zero));
    parentDispatcher.dispatchTestPointer(down, BoxHitTestEntry(pair.parent, Offset.zero));
    childDispatcher.dispatchTestPointer(
      const PointerMoveEvent(pointer: 42, position: Offset(20, 20), delta: Offset(10, 0)),
      BoxHitTestEntry(pair.child, Offset.zero),
      includeAncestors: false,
    );

    expect(childMoves, 1);
    expect(parentMoves, 0, reason: 'high-frequency pointerMove must not bubble back into the scroll hot path');
    childDispatcher.dispose();
    parentDispatcher.dispose();
  });

  testWidgets('pointerPanZoomStart replacing event does not retarget the same start', (_) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onPointerPanZoomStart: (event) {
          phases.add('old:pointerPanZoomStart');
          dispatcher.event = Event(
            onPointerPanZoomStart: (_) => phases.add('new:pointerPanZoomStart'),
            onPointerPanZoomUpdate: (_) => phases.add('new:pointerPanZoomUpdate'),
          );
        },
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerPanZoomStartEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(
      const PointerPanZoomUpdateEvent(pointer: 1, position: Offset(20, 20), pan: Offset(0, 8), panDelta: Offset(0, 8)),
      entry,
    );
    dispatcher.dispatchTestPointer(const PointerPanZoomEndEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, <String>['old:pointerPanZoomStart', 'new:pointerPanZoomUpdate']);
  });

  testWidgets('pointerPanZoomUpdate replacing event does not retarget the same update', (_) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onPointerPanZoomUpdate: (event) {
          phases.add('old:pointerPanZoomUpdate');
          dispatcher.event = Event(onPointerPanZoomUpdate: (_) => phases.add('new:pointerPanZoomUpdate'));
        },
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerPanZoomStartEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(
      const PointerPanZoomUpdateEvent(pointer: 1, position: Offset(20, 20), pan: Offset(0, 8), panDelta: Offset(0, 8)),
      entry,
    );
    dispatcher.dispatchTestPointer(const PointerPanZoomEndEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, <String>['old:pointerPanZoomUpdate']);
  });

  testWidgets('pointerPanZoomEnd replacing event does not retarget the same end', (_) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    late final EventEngin dispatcher;
    final phases = <String>[];
    dispatcher = EventEngin(box, null)
      ..event = Event(
        onPointerPanZoomEnd: (event) {
          phases.add('old:pointerPanZoomEnd');
          dispatcher.event = Event(onPointerPanZoomEnd: (_) => phases.add('new:pointerPanZoomEnd'));
        },
      );
    addTearDown(dispatcher.dispose);

    dispatcher.dispatchTestPointer(const PointerPanZoomStartEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerPanZoomEndEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, <String>['old:pointerPanZoomEnd']);
  });
}

void _dispatch(EventEngin dispatcher, BoxHitTestEntry entry, PointerEvent event) {
  dispatcher.dispatchTestPointer(event, entry);
}

_EventTestBox _attachedBox() {
  final owner = PipelineOwner();
  final box = _EventTestBox();
  owner.rootNode = box;
  box.layout(BoxConstraints.tight(const Size(1000, 1000)));
  return box;
}

({_EventTestBox parent, _EventTestBox child}) _attachedPair() {
  final owner = PipelineOwner();
  final parent = _EventTestBox();
  final child = _EventTestBox();
  parent.child = child;
  owner.rootNode = parent;
  parent.layout(BoxConstraints.tight(const Size(1000, 1000)));
  return (parent: parent, child: child);
}

final class _EventTestBox extends RenderBox with RenderObjectWithChildMixin<RenderBox> {
  @override
  void performLayout() {
    final child = this.child;
    if (child != null) {
      child.layout(constraints, parentUsesSize: true);
    }
    size = constraints.constrain(const Size(100, 100));
  }
}
