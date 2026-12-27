import 'package:core_widgets/cores.dart' show DragEventDetails, EventEngin;
import 'package:core_widgets/event.dart';
import 'package:flutter/painting.dart' show Axis, Offset;
import 'package:flutter_test/flutter_test.dart';

import '../div/support/dispatcher_test_host.dart';

void main() {
  setUp(EventEngin.debugReset);
  const config = EventConfig(dragStartDistance: 3);

  testWidgets('原始移动同形更新祖先阈值，待命者只能借最近就绪的显式阈值', (_) async {
    final tree = DispatcherTestHost.chain(depth: 4);
    addTearDown(tree.dispose);
    final starts = <int>[];
    Event target(int i, double? distance) => Event(
      config: EventConfig(dragStartDistance: distance),
      onPointerMove: i == 2 ? (_) => tree.dispatchers[1].event = target(1, 3) : null,
      onDragStart: (_) => starts.add(i),
    );
    for (var i = 0; i < 4; i++) {
      tree.dispatchers[i].event = target(i, i == 0 ? null : 100);
    }
    final finger = TestPointer();
    tree.dispatch(finger.down(Offset.zero));
    tree.dispatch(finger.move(const Offset(40, 0)));
    tree.dispatch(finger.cancel());
    expect(starts, [2, 1, 0]);
  });

  testWidgets('内层借阈值起拖后同步调高外层阈值，后续候选不得沿用旧结果', (_) async {
    final tree = DispatcherTestHost.chain(depth: 4);
    addTearDown(tree.dispose);
    final starts = <int>[];
    Event target(int i, double distance) => Event(
      config: EventConfig(dragStartDistance: distance),
      onDragStart: (_) {
        starts.add(i);
        if (i == 3) tree.rootDispatcher.event = target(0, 100);
      },
    );
    for (var i = 0; i < 4; i++) {
      tree.dispatchers[i].event = target(i, i == 0 ? 3 : 100);
    }
    final finger = TestPointer();
    tree.dispatch(finger.down(Offset.zero));
    tree.dispatch(finger.move(const Offset(5, 0)));
    tree.dispatch(finger.cancel());
    expect(starts, [3]);
  });

  for (final sign in [1.0, -1.0]) {
    testWidgets('已起拖内层消费后，待命父级和祖先轻扫只接力剩余位移 ($sign)', (_) async {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      const waiting = EventConfig(tapCancelDistance: 2, dragStartDistance: 100);
      final ledger = <(Offset, Offset, Offset)>[];
      final used = <Offset>[];
      host.leafDispatcher.event = Event(
        config: config,
        onDragUpdate: (e) => used.add(e.consumeDelta(Offset(4 * sign, -1))),
      );
      host.dispatchers[1].event = Event(
        config: waiting,
        onDragUpdate: (e) {
          ledger.add((e.delta, e.remainingDelta, e.remainingLocalDelta));
          used.add(e.consumeDelta(Offset(2 * sign, -1)));
        },
      );
      host.rootDispatcher.localPositionResolver = (_, position, _) => position * 2;
      host.rootDispatcher.event = Event(
        config: waiting,
        onDragUpdate: (e) {
          ledger.add((e.delta, e.remainingDelta, e.remainingLocalDelta));
          used.add(e.consumeAllDelta());
        },
      );
      final finger = TestPointer();
      final total = Offset(8 * sign, -4);
      host.dispatch(finger.down(Offset.zero));
      host.dispatch(finger.move(Offset(4 * sign, -2), timeStamp: const Duration(milliseconds: 4)));
      host.dispatch(finger.move(total, timeStamp: const Duration(milliseconds: 8)));
      host.dispatch(finger.up(timeStamp: const Duration(milliseconds: 12)));
      expect(used.reduce((a, b) => a + b), total);
      expect(ledger, [
        (total, Offset(4 * sign, -3), Offset(4 * sign, -3)),
        (total, Offset(2 * sign, -2), Offset(4 * sign, -4)),
      ]);
    });
  }

  for (final stop in [false, true]) {
    testWidgets('内层显式大阈值尚在待命，外层已消费的移动也不能在轻扫时重用（截断=$stop）', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final used = <double>[];
      host.leafDispatcher.event = Event(
        config: const EventConfig(dragStartDistance: 100),
        onDragUpdate: (e) => used.add(e.consumeAllDelta().dx),
      );
      host.rootDispatcher.event = Event(
        onDragUpdate: (e) {
          used.add(e.consumeAllDelta().dx);
          if (stop) e.stopPropagation();
        },
      );
      final finger = TestPointer();
      host.dispatch(finger.down(Offset.zero));
      host.dispatch(finger.move(Offset(40, 0), timeStamp: const Duration(milliseconds: 4)));
      host.dispatch(finger.move(Offset(48, 0), timeStamp: const Duration(milliseconds: 8)));
      host.dispatch(finger.up(timeStamp: const Duration(milliseconds: 12)));
      expect(used, [8.0, 40.0]);
    });
  }

  for (final inside in [true, false]) {
    testWidgets('消费后同步退出的${inside ? "子" : "父"}节点不能让待命方追回已用位移', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final active = inside ? host.leafDispatcher : host.rootDispatcher;
      final waiting = inside ? host.rootDispatcher : host.leafDispatcher;
      final used = <double>[];
      waiting.event = Event(
        config: const EventConfig(dragStartDistance: 100),
        onDragUpdate: (e) => used.add(e.consumeAllDelta().dx),
      );
      active.event = Event(
        onDragUpdate: (e) {
          used.add(e.consumeAllDelta().dx);
          active.event = null;
        },
      );
      final finger = TestPointer();
      host.dispatch(finger.down(Offset.zero));
      host.dispatch(finger.move(Offset(40, 0), timeStamp: const Duration(milliseconds: 4)));
      host.dispatch(finger.move(Offset(48, 0), timeStamp: const Duration(milliseconds: 8)));
      host.dispatch(finger.up(timeStamp: const Duration(milliseconds: 12)));
      expect(used, [8.0, 40.0]);
    });
  }

  testWidgets('接棒后从自由拖改为横拖，原触点可以依新声明再次起拖', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final log = <Object>[];
    host.leafDispatcher.event = Event(
      config: config,
      onDragStart: (_) => log.add('pan'),
      onDragCancel: (_) => log.add('cancel'),
    );
    final a = TestPointer(1), b = TestPointer(2);
    host.dispatch(a.down(Offset(10, 10)));
    host.dispatch(a.move(Offset(15, 10)));
    host.dispatch(b.down(Offset(50, 10)));
    host.leafDispatcher.event = Event(
      config: config,
      onHorizontalDragStart: (_) => log.add('horizontal'),
      onHorizontalDragUpdate: (e) => log.add(e.delta),
      onHorizontalDragEnd: (_) => log.add('end'),
    );
    host.dispatch(b.up());
    host.dispatch(a.move(Offset(20, 10)));
    host.dispatch(a.move(Offset(22, 10)));
    host.dispatch(a.up());
    expect(log, ['pan', 'cancel', 'horizontal', Offset(2, 0), 'end']);
  });

  testWidgets('最新待命触点已锁纵轴，横拖交还给上一根兼容触点', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final log = <Object>[];
    host.leafDispatcher.event = Event(config: config, onVerticalDragUpdate: (_) {});
    host.rootDispatcher.event = Event(
      config: config,
      onHorizontalDragStart: (_) => log.add('start'),
      onHorizontalDragUpdate: (e) => log.add(e.delta),
      onHorizontalDragEnd: (_) => log.add('end'),
    );
    final a = TestPointer(1), b = TestPointer(2), c = TestPointer(3);
    host.dispatch(a.down(Offset(10, 10)));
    host.dispatch(b.down(Offset(20, 20)));
    host.dispatch(c.down(Offset(30, 30)));
    host.dispatch(c.move(Offset(30, 40)));
    host.dispatch(a.move(Offset(20, 10)));
    host.dispatch(a.up());
    host.dispatch(b.move(Offset(21, 20)));
    expect(log, ['start', Offset(1, 0)]);
    host.dispatch(b.up());
    host.dispatch(c.up());
    expect(log, ['start', Offset(1, 0), 'end']);
  });

  for (final axis in Axis.values) {
    testWidgets('自由拖拽经过 ${axis.name} 宿主再到自由拖拽，两轴消费分别守恒', (_) async {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      Offset vector(double primary, double cross) =>
          axis == Axis.horizontal ? Offset(primary, cross) : Offset(cross, primary);

      final received = <(Offset, Offset, Offset)>[];
      final used = <Offset>[];
      late DragEventDetails saved;
      host.leafDispatcher.localPositionResolver = (_, position, _) => position * 2;
      host.leafDispatcher.event = Event(
        config: config,
        onDragUpdate: (e) {
          saved = e;
          received.add((e.delta, e.remainingDelta, e.remainingLocalDelta));
          // 非有限分量不能吞掉另一轴的有效请求，反向请求也不能增加余额。
          used.add(e.consumeDelta(vector(-4, 3)));
          used.add(e.consumeDelta(vector(double.infinity, -5)));
          used.add(e.consumeDelta(vector(8, double.nan)));
        },
      );

      void consumeAxis(DragEventDetails e) {
        received.add((e.delta, e.remainingDelta, e.remainingLocalDelta));
        // 仍在派发同一笔输入，但内层的写权限已随内层回调结束。
        used.add(saved.consumeAllDelta());
        used.add(vector(e.consumePrimaryDelta(axis, 2), 0));
      }

      host.dispatchers[1].event = axis == Axis.horizontal
          ? Event(config: config, onHorizontalDragUpdate: consumeAxis)
          : Event(config: config, onVerticalDragUpdate: consumeAxis);
      host.rootDispatcher.event = Event(
        config: config,
        onDragUpdate: (e) {
          received.add((e.delta, e.remainingDelta, e.remainingLocalDelta));
          used.add(e.consumeAllDelta());
        },
      );

      final pointer = TestPointer();
      const origin = Offset(80, 80);
      final start = origin + vector(5, 0);
      final delta = vector(12, -40);
      host.dispatch(pointer.down(origin));
      host.dispatch(pointer.move(start));
      host.dispatch(pointer.move(start + delta));
      host.dispatch(pointer.up());

      expect(received, [
        (delta, delta, delta * 2),
        (vector(12, 0), vector(4, 0), vector(4, 0)),
        (delta, vector(2, -35), vector(2, -35)),
      ]);
      expect(used, [Offset.zero, vector(0, -5), vector(8, 0), Offset.zero, vector(2, 0), vector(2, -35)]);
      expect(used.reduce((a, b) => a + b), delta);

      // 外层耗尽余额、路线关闭后，内层仍可读自己最后的快照，不能再次消费。
      expect(saved.consumeDelta(delta), Offset.zero);
      expect(saved.consumePrimaryDelta(axis, 1), 0);
      expect(saved.remainingDelta, vector(4, -35));
      expect(saved.remainingLocalDelta, vector(8, -70));
      expect(saved.remainingPrimaryDelta(axis), 4);
      expect(saved.dragOffset, delta);
    });
  }

  for (final stationaryMove in [false, true]) {
    testWidgets('首指接回拖拽后${stationaryMove ? '原地更新再' : '立即'}抬起，累计位移连续、速度归零', (_) async {
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      final starts = <int>[];
      final updates = <(int, Offset, Offset)>[];
      final ends = <DragEventDetails>[];
      final cancels = <int>[];
      host.leafDispatcher.event = Event(
        config: config,
        onDragStart: (e) => starts.add(e.pointer),
        onDragUpdate: (e) => updates.add((e.pointer, e.delta, e.dragOffset)),
        onDragEnd: ends.add,
        onDragCancel: (e) => cancels.add(e.pointer),
      );

      final first = TestPointer(1);
      final second = TestPointer(2);
      const standby = Offset(65, 10);
      Duration ms(int value) => Duration(milliseconds: value);
      host.dispatch(first.down(const Offset(10, 10)));
      host.dispatch(first.move(const Offset(15, 10), timeStamp: ms(2)));
      host.dispatch(first.move(const Offset(25, 10), timeStamp: ms(4)));
      host.dispatch(second.down(const Offset(100, 50), timeStamp: ms(5)));
      // 首指暂不驱动拖拽，移动只能刷新接回时的坐标，不能计入累计位移或释放速度。
      host.dispatch(first.move(standby, timeStamp: ms(6)));
      host.dispatch(second.move(const Offset(102, 53), timeStamp: ms(8)));
      host.dispatch(second.up(timeStamp: ms(10)));
      expect(ends, isEmpty);
      expect(updates, [(1, const Offset(10, 0), const Offset(10, 0)), (2, const Offset(2, 3), const Offset(12, 3))]);
      if (stationaryMove) host.dispatch(first.move(standby, timeStamp: ms(11)));
      host.dispatch(first.up(timeStamp: ms(12)));

      expect(starts, [1]);
      expect(cancels, isEmpty);
      expect(ends.single.pointer, 1);
      expect(ends.single.globalPosition, standby);
      expect(ends.single.dragOffset, const Offset(12, 3));
      expect(ends.single.velocity.pixelsPerSecond, Offset.zero);
    });
  }

  testWidgets('三指接力中待命指先退出、驱动指取消，首指接回父子拖拽且不补算待命位移', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final starts = <int>[], cancels = <int>[], updates = <(int, double, double)>[];
    final ends = <DragEventDetails>[];
    for (final target in host.dispatchers) {
      target.event = Event(
        config: config,
        onHorizontalDragStart: (e) => starts.add(e.pointer),
        onHorizontalDragUpdate: (e) {
          final consumed = target == host.leafDispatcher
              ? e.consumePrimaryDelta(.horizontal, 2)
              : e.consumeAllDelta().dx;
          updates.add((e.pointer, consumed, e.dragOffset.dx));
        },
        onHorizontalDragEnd: ends.add,
        onHorizontalDragCancel: (e) => cancels.add(e.pointer),
      );
    }

    final first = TestPointer(1), second = TestPointer(2), third = TestPointer(3);
    host.dispatch(first.down(const Offset(10, 10)));
    host.dispatch(first.move(const Offset(15, 10)));
    host.dispatch(first.move(const Offset(20, 10)));
    host.dispatch(second.down(const Offset(50, 20)));
    host.dispatch(second.move(const Offset(54, 20)));
    host.dispatch(third.down(const Offset(70, 30)));
    host.dispatch(first.move(const Offset(35, 10)));
    host.dispatch(second.up());
    host.dispatch(third.move(const Offset(73, 30)));
    host.dispatch(third.cancel());
    expect(ends, isEmpty);
    host.dispatch(first.move(const Offset(41, 10)));
    host.dispatch(first.up());

    expect(starts, [1, 1]);
    expect(cancels, isEmpty);
    expect(updates, [
      (1, 2.0, 5.0),
      (1, 3.0, 5.0),
      (2, 2.0, 9.0),
      (2, 2.0, 9.0),
      (3, 2.0, 12.0),
      (3, 1.0, 12.0),
      (1, 2.0, 18.0),
      (1, 4.0, 18.0),
    ]);
    expect(ends.map((e) => (e.pointer, e.dragOffset.dx)), [(1, 18.0), (1, 18.0)]);
  });
}
