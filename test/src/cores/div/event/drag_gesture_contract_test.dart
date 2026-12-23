import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import '../support/view_test_api.dart';

import '../support/dispatcher_test_host.dart';
import '../support/widget_test_host.dart';

void main() {
  setUp(EventDispatcher.debugReset);

  group('Drag', () {
    testWidgets('onDragDown 在按下时触发且单独声明不会启动 Drag 生命周期', (_) async {
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      final phases = <String>[];
      Object? originalEvent;
      host.leafDispatcher.event = ElEvent(
        onDragDown: (event) {
          phases.add('dragDown');
          originalEvent = event.originalEvent;
        },
      );

      const down = PointerDownEvent(pointer: 70, position: Offset(12, 16), buttons: kPrimaryButton);
      host.dispatch(down);
      host.dispatch(
        const PointerMoveEvent(pointer: 70, position: Offset(80, 16), delta: Offset(68, 0), buttons: kPrimaryButton),
      );
      host.dispatch(const PointerUpEvent(pointer: 70, position: Offset(80, 16)));

      expect(phases, ['dragDown']);
      expect(originalEvent, same(down));
    });

    testWidgets('phases are start → update+ → end', (tester) async {
      // 用 createGesture 分步驱动：第 1 个 moveBy 让拖拽状态跨过 hit slop
      // 进入 accepted（仅 fire onStart，无 onUpdate），第 2 个 moveBy 在 accepted
      // state 触发 onUpdate。这是 onlyAcceptDragOnThreshold=true 后的精确语义。
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onDragStart: (_) => phases.add('dragStart'),
            onDragUpdate: (_) => phases.add('dragUpdate'),
            onDragEnd: (_) => phases.add('dragEnd'),
          ),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await gesture.moveBy(const Offset(40, 0)); // 跨 PanSlop=36 → accept + onStart
      await gesture.moveBy(const Offset(20, 0)); // accepted state → onUpdate
      await gesture.up();
      await tester.pumpAndSettle();
      expect(phases.first, 'dragStart');
      expect(phases.last, 'dragEnd');
      expect(phases.where((p) => p == 'dragUpdate').length, greaterThanOrEqualTo(1));
    });

    testWidgets('onDragUpdate exposes non-zero delta and growing dragOffset', (tester) async {
      final deltas = <Offset>[];
      final offsets = <Offset>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onDragStart: (_) {},
            onDragUpdate: (e) {
              deltas.add(e.delta);
              offsets.add(e.dragOffset);
            },
            onDragEnd: (_) {},
          ),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await gesture.moveBy(const Offset(40, 0)); // cross slop → accept
      await gesture.moveBy(const Offset(20, 0)); // onUpdate fire
      await gesture.moveBy(const Offset(20, 0)); // 再 fire onUpdate
      await gesture.up();
      await tester.pumpAndSettle();
      expect(deltas, isNotEmpty);
      expect(deltas.any((d) => d.dx != 0), isTrue);
      expect(offsets.last.dx, greaterThan(0));
    });

    testWidgets('onDragStart exposes direction inferred after threshold', (tester) async {
      final directions = <AxisDirection?>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onVerticalDragStart: (e) => directions.add(e.dragDirection),
            onVerticalDragUpdate: (e) => directions.add(e.dragDirection),
            onVerticalDragEnd: (_) {},
          ),
        ),
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await gesture.moveBy(const Offset(0, -40));
      await gesture.moveBy(const Offset(0, -20));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(directions, isNotEmpty);
      expect(directions.every((direction) => direction == AxisDirection.up), isTrue);
    });

    testWidgets('onDragEnd carries non-zero velocity for fast drag', (tester) async {
      Velocity? captured;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onDragStart: (_) {}, onDragUpdate: (_) {}, onDragEnd: (e) => captured = e.velocity),
        ),
      );
      await tester.fling(find.byType(ElView), const Offset(60, 0), 1000);
      await tester.pumpAndSettle();
      expect(captured, isNotNull);
      expect(captured!.pixelsPerSecond.dx, isNot(0));
    });

    testWidgets('slow dragEnd below native min fling velocity reports zero velocity', (tester) async {
      Velocity? captured;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onDragStart: (_) {}, onDragUpdate: (_) {}, onDragEnd: (e) => captured = e.velocity),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.pixelsPerSecond, Offset.zero);
    });

    testWidgets('free drag dragEnd primaryVelocity is null', (tester) async {
      ElDragEventDetails? captured;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onDragStart: (_) {}, onDragUpdate: (_) {}, onDragEnd: (e) => captured = e),
        ),
      );

      await tester.fling(find.byType(ElView), const Offset(60, 20), 1000);
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.velocity.pixelsPerSecond.distance, greaterThan(0));
      expect(captured!.primaryVelocity, isNull);
    });

    testWidgets('onVerticalDrag* 时纯水平拖不触发 dragStart', (tester) async {
      // bug 1（轴向拖拽未生效）回归：启用垂直拖拽后，
      // 纯水平拖不应被识别。
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onVerticalDragStart: (_) => phases.add('dragStart'),
            onVerticalDragUpdate: (_) => phases.add('dragUpdate'),
            onVerticalDragEnd: (_) => phases.add('dragEnd'),
          ),
        ),
      );
      await tester.drag(find.byType(ElView), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(phases, isEmpty);
    });

    testWidgets('onVerticalDrag* 时垂直拖正常触发完整阶段', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onVerticalDragStart: (_) => phases.add('dragStart'),
            onVerticalDragUpdate: (_) => phases.add('dragUpdate'),
            onVerticalDragEnd: (_) => phases.add('dragEnd'),
          ),
        ),
      );
      await tester.drag(find.byType(ElView), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(phases.first, 'dragStart');
      expect(phases.last, 'dragEnd');
    });

    testWidgets('同一 pointer 已公开纵向 DragStart 后不得补启动横向 DragStart', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final phases = <String>[];
      host.rootDispatcher.event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onVerticalDragStart: (_) => phases.add('root-v-start'),
        onVerticalDragUpdate: (_) => phases.add('root-v-update'),
        onVerticalDragEnd: (_) => phases.add('root-v-end'),
      );
      host.leafDispatcher.event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onHorizontalDragStart: (_) => phases.add('leaf-h-start'),
        onHorizontalDragUpdate: (_) => phases.add('leaf-h-update'),
        onHorizontalDragEnd: (_) => phases.add('leaf-h-end'),
      );

      // 带速度抬手：此时总位移已转为横向，松手补发也必须遵守纵向锁定。
      final pointer = TestPointer(171);
      host.dispatch(pointer.down(Offset.zero));
      host.dispatch(pointer.move(const Offset(0, 10), timeStamp: const Duration(milliseconds: 8)));
      host.dispatch(pointer.move(const Offset(10, 10), timeStamp: const Duration(milliseconds: 16)));
      host.dispatch(pointer.move(const Offset(20, 10), timeStamp: const Duration(milliseconds: 24)));
      host.dispatch(pointer.up(timeStamp: const Duration(milliseconds: 32)));

      expect(phases, containsAllInOrder(<String>['root-v-start', 'root-v-end']));
      expect(phases, isNot(contains('leaf-h-start')), reason: '纵向 Drag 已公开后，同一 pointer 不得再补启动横向 Drag');
    });

    testWidgets('轴向锁不限制仍可补发轻扫的自由拖拽', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final updates = <ElDragEventDetails>[];
      host.leafDispatcher.event = ElEvent(config: ElEventConfig(dragStartDistance: 3), onHorizontalDragStart: (_) {});
      host.rootDispatcher.event = ElEvent(config: ElEventConfig(dragStartDistance: 100), onDragUpdate: updates.add);
      final pointer = TestPointer();
      host.dispatch(pointer.down(Offset.zero));
      host.dispatch(pointer.move(const Offset(10, 0), timeStamp: const Duration(milliseconds: 8)));
      host.dispatch(pointer.move(const Offset(10, 20), timeStamp: const Duration(milliseconds: 16)));
      expect(updates, isEmpty);
      host.dispatch(pointer.up(timeStamp: const Duration(milliseconds: 24)));
      expect(updates.single.dragAxis, isNull);
      expect(updates.single.delta, const Offset(10, 20));
    });

    testWidgets('onVerticalDrag* reports primaryVelocity and removes cross-axis velocity', (tester) async {
      ElDragEventDetails? captured;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onVerticalDragStart: (_) {},
            onVerticalDragUpdate: (_) {},
            onVerticalDragEnd: (e) => captured = e,
          ),
        ),
      );

      await tester.fling(find.byType(ElView), const Offset(40, 80), 1000);
      await tester.pumpAndSettle();

      expect(captured, isNotNull);
      expect(captured!.velocity.pixelsPerSecond.dx, 0);
      expect(captured!.velocity.pixelsPerSecond.dy, isNot(0));
      expect(captured!.primaryVelocity, captured!.velocity.pixelsPerSecond.dy);
    });

    testWidgets('onVerticalDrag* removes cross-axis dragUpdate delta', (tester) async {
      final updates = <ElDragEventDetails>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onVerticalDragStart: (_) {}, onVerticalDragUpdate: updates.add, onVerticalDragEnd: (_) {}),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      await gesture.moveBy(const Offset(12, 20));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(updates, hasLength(1));
      expect(updates.single.delta, const Offset(0, 20));
      expect(updates.single.localDelta, const Offset(0, 20));
      expect(updates.single.dragOffset.dx, 0);
      expect(updates.single.dragOffset.dy, greaterThan(0));
    });

    testWidgets('双轴组同挂:水平锥内的浅角拖拽激活水平组并锁轴', (tester) async {
      final horizontalPhases = <String>[];
      final verticalPhases = <String>[];
      final updates = <ElDragEventDetails>[];
      Axis? startAxis;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            // pinned 锥角:测试断言接线不断言默认手感值。

            onVerticalDragStart: (_) => verticalPhases.add('dragStart'),
            onVerticalDragUpdate: (_) => verticalPhases.add('dragUpdate'),
            onVerticalDragEnd: (_) => verticalPhases.add('dragEnd'),
            onHorizontalDragStart: (e) {
              horizontalPhases.add('dragStart');
              startAxis = e.dragAxis;
            },
            onHorizontalDragUpdate: (e) {
              horizontalPhases.add('dragUpdate');
              updates.add(e);
            },
            onHorizontalDragEnd: (_) => horizontalPhases.add('dragEnd'),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      // atan2(20, 60) ≈ 0.32 rad,落在 ±0.5 水平捕获锥内;2D 距离 63 过双轴
      // 水平阈(pan slop)。
      await gesture.moveBy(const Offset(60, 20));
      await tester.pump();
      // 锁轴后交叉轴分量被投影丢弃。
      await gesture.moveBy(const Offset(30, 10));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(horizontalPhases.first, 'dragStart');
      expect(horizontalPhases.last, 'dragEnd');
      expect(startAxis, Axis.horizontal);
      expect(verticalPhases, isEmpty);
      expect(updates.single.delta, const Offset(30, 0));
      expect(updates.single.dragOffset.dy, 0);
    });

    testWidgets('默认双轴判定以 45° 对半分且边界优先横向', (tester) async {
      final starts = <(Axis, AxisDirection?)>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onVerticalDragStart: (e) => starts.add((Axis.vertical, e.dragDirection)),
            onVerticalDragUpdate: (_) {},
            onVerticalDragEnd: (_) {},
            onHorizontalDragStart: (e) => starts.add((Axis.horizontal, e.dragDirection)),
            onHorizontalDragUpdate: (_) {},
            onHorizontalDragEnd: (_) {},
          ),
        ),
      );

      Future<void> drag(Offset offset) async {
        final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
        await gesture.down(tester.getCenter(find.byType(ElView)));
        await gesture.moveBy(offset);
        await gesture.up();
        await tester.pump();
      }

      await drag(const Offset(80, 46)); // 约 30°：横向
      await drag(const Offset(-80, -46));
      await drag(const Offset(80, 80)); // 45°：边界优先横向，避免误触关闭
      await drag(const Offset(-80, -80));
      await drag(const Offset(46, 80)); // 约 60°：垂直
      await drag(const Offset(-46, -80));

      expect(starts, <(Axis, AxisDirection?)>[
        (Axis.horizontal, AxisDirection.right),
        (Axis.horizontal, AxisDirection.left),
        (Axis.horizontal, AxisDirection.right),
        (Axis.horizontal, AxisDirection.left),
        (Axis.vertical, AxisDirection.down),
        (Axis.vertical, AxisDirection.up),
      ]);
    });

    testWidgets('默认单轴组按累计 45° 意图等待并允许转向后激活', (tester) async {
      final verticalStarts = <AxisDirection?>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(dragStartDistance: 0),
            onVerticalDragStart: (e) => verticalStarts.add(e.dragDirection),
            onVerticalDragUpdate: (_) {},
            onVerticalDragEnd: (_) {},
          ),
        ),
      );
      final vertical = await tester.createGesture(kind: PointerDeviceKind.touch);
      await vertical.down(tester.getCenter(find.byType(ElView)));
      await vertical.moveBy(const Offset(12, 10));
      expect(verticalStarts, isEmpty, reason: '横向占优的小步不能提前公开垂直 DragStart');
      await vertical.moveBy(const Offset(0, 10));
      expect(verticalStarts, <AxisDirection?>[AxisDirection.down]);
      await vertical.up();
      await tester.pump();

      final horizontalStarts = <AxisDirection?>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(dragStartDistance: 0),
            onHorizontalDragStart: (e) => horizontalStarts.add(e.dragDirection),
            onHorizontalDragUpdate: (_) {},
            onHorizontalDragEnd: (_) {},
          ),
        ),
      );
      final horizontal = await tester.createGesture(kind: PointerDeviceKind.touch);
      await horizontal.down(tester.getCenter(find.byType(ElView)));
      await horizontal.moveBy(const Offset(10, 12));
      expect(horizontalStarts, isEmpty, reason: '垂直占优的小步不能提前公开水平 DragStart');
      await horizontal.moveBy(const Offset(10, 0));
      expect(horizontalStarts, <AxisDirection?>[AxisDirection.right]);
      await horizontal.up();
      await tester.pump();
    });

    testWidgets('单轴未过启动距离的轻扫救援同样遵守默认 45° 意图', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(dragStartDistance: 1000),
            onVerticalDragStart: (_) => phases.add('dragStart'),
            onVerticalDragUpdate: (_) {},
            onVerticalDragEnd: (_) => phases.add('dragEnd'),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(ElView));
      final horizontal = await tester.createGesture(kind: PointerDeviceKind.touch);
      await horizontal.down(center, timeStamp: Duration.zero);
      await horizontal.moveBy(const Offset(50, 10), timeStamp: const Duration(milliseconds: 10));
      await horizontal.moveBy(const Offset(50, 10), timeStamp: const Duration(milliseconds: 20));
      await horizontal.up(timeStamp: const Duration(milliseconds: 24));
      expect(phases, isEmpty, reason: '横向占优的短促轻扫不能被救援成垂直 fling');

      final vertical = await tester.createGesture(kind: PointerDeviceKind.touch);
      await vertical.down(center, timeStamp: const Duration(milliseconds: 100));
      await vertical.moveBy(const Offset(10, 50), timeStamp: const Duration(milliseconds: 110));
      await vertical.moveBy(const Offset(10, 50), timeStamp: const Duration(milliseconds: 120));
      await vertical.up(timeStamp: const Duration(milliseconds: 124));
      expect(phases, ['dragStart', 'dragEnd']);
      await tester.pump();
    });

    testWidgets('双轴组同挂:胜出水平轴启动阈为 pan slop,垂直仍 hit slop', (tester) async {
      final horizontalPhases = <String>[];
      final verticalPhases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onVerticalDragStart: (_) => verticalPhases.add('dragStart'),
            onVerticalDragUpdate: (_) {},
            onVerticalDragEnd: (_) {},
            onHorizontalDragStart: (_) => horizontalPhases.add('dragStart'),
            onHorizontalDragUpdate: (_) {},
            onHorizontalDragEnd: (_) {},
          ),
        ),
      );

      // 阈值从设备口径现算(测试环境 hit slop 18 / pan slop 36),不写字面值。
      final hitSlop = computeHitSlop(PointerDeviceKind.touch, null);
      final panSlop = computePanSlop(PointerDeviceKind.touch, null);

      // 纯水平起手(方向恒在水平锥内,与锥角取值无关):越过 hit slop 但未及
      // pan slop → 不激活——水平比垂直需要更长的确认距离(误触横滚防线)。
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await gesture.moveBy(Offset(hitSlop + 2, 0));
      await tester.pump();
      expect(horizontalPhases, isEmpty);

      // 继续水平推进越过 pan slop → 激活水平组。
      await gesture.moveBy(Offset(panSlop - hitSlop, 0));
      await tester.pump();
      expect(horizontalPhases, ['dragStart']);
      expect(verticalPhases, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();

      // 纯垂直起手:越过 hit slop 即激活——垂直阈不受水平差异化影响。
      final gesture2 = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture2.down(tester.getCenter(find.byType(ElView)));
      await gesture2.moveBy(Offset(0, hitSlop + 2));
      await tester.pump();
      expect(verticalPhases, ['dragStart']);
      await gesture2.up();
      await tester.pumpAndSettle();
    });

    testWidgets('单水平轴组:启动阈仍为 hit slop,不受双轴水平差异化影响', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onHorizontalDragStart: (_) => phases.add('dragStart'),
            onHorizontalDragUpdate: (_) {},
            onHorizontalDragEnd: (_) {},
          ),
        ),
      );

      final hitSlop = computeHitSlop(PointerDeviceKind.touch, null);
      final gesture = await tester.createGesture(kind: PointerDeviceKind.touch);
      await gesture.down(tester.getCenter(find.byType(ElView)));
      await gesture.moveBy(Offset(hitSlop + 2, 0));
      await tester.pump();
      expect(phases, ['dragStart']);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('dragStartDistance 大于拖动距离时不触发', (tester) async {
      // bug 1（dragStartDistance 未生效）回归：gestureSettings.touchSlop=200
      // 让拖拽状态在 200px 之内不接受拖动。
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(dragStartDistance: 200),
            onDragStart: (_) => phases.add('dragStart'),
            onDragUpdate: (_) => phases.add('dragUpdate'),
            onDragEnd: (_) => phases.add('dragEnd'),
          ),
        ),
      );
      await tester.drag(find.byType(ElView), const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(phases, isEmpty);
    });
  });

  group('Drag chain coordination', () {
    for (final axis in <Axis?>[null, Axis.horizontal, Axis.vertical]) {
      testWidgets('$axis 截断 DragEnd 后外层依次收到 DragCancel，下一轮正常结束', (tester) async {
        final host = DispatcherTestHost.chain(depth: 3);
        addTearDown(host.dispose);
        addTearDown(DragPointerLock.debugReset);
        final calls = <(int, String)>[];
        var stop = true;
        for (var level = 0; level < host.dispatchers.length; level++) {
          void cancel(PointerEvent input) {
            expect(input, anyOf(isA<PointerUpEvent>(), isA<PointerCancelEvent>()));
            calls.add((level, 'dragCancel'));
          }

          void end(ElDragEventDetails event) {
            expect(event.dragAxis, axis);
            calls.add((level, 'dragEnd'));
            if (stop && level == 2) event.stopPropagation();
          }

          host.dispatchers[level].event = switch (axis) {
            null => ElEvent(onDragEnd: end, onDragCancel: cancel),
            Axis.horizontal => ElEvent(onHorizontalDragEnd: end, onHorizontalDragCancel: cancel),
            Axis.vertical => ElEvent(onVerticalDragEnd: end, onVerticalDragCancel: cancel),
          };
        }

        final point = axis == Axis.vertical ? Offset(0, 50) : Offset(50, 0);
        for (final (pointer, cancel) in [(10, false), (11, true), (12, false)]) {
          host.dispatch(PointerDownEvent(pointer: pointer));
          host.dispatch(PointerMoveEvent(pointer: pointer, position: point, delta: point));
          expect(host.rootDispatcher.debugRetainedStates, contains('drag'));
          DragPointerLock.claim(host.nodes.first);
          host.dispatch(
            cancel
                ? PointerCancelEvent(pointer: pointer, position: point)
                : PointerUpEvent(pointer: pointer, position: point),
          );
          final inner = cancel ? 'dragCancel' : 'dragEnd';
          final outer = stop ? 'dragCancel' : inner;
          expect(calls, [(2, inner), (1, outer), (0, outer)]);
          expect(DragPointerLock.isActive, isFalse);
          for (final dispatcher in host.dispatchers) {
            expect(dispatcher.debugRetainedStates, isNot(contains('drag')));
          }
          calls.clear();
          stop = false;
          await tester.pump();
        }
      });
    }

    testWidgets('未起拖时，轻扫也不能在松手时补回被截断的原始移动', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final offsets = <double>[];
      host.leafDispatcher.event = ElEvent(
        onPointerMove: (event) {
          if (event.globalX == 4) event.stopPropagation();
        },
      );
      host.rootDispatcher.event = ElEvent(
        config: ElEventConfig(tapCancelDistance: 2, dragStartDistance: 100),
        onDragUpdate: (event) => offsets.add(event.delta.dx),
        onDragEnd: (event) => offsets.add(event.dragOffset.dx),
      );
      for (final pointer in [1, 2]) {
        host.dispatch(PointerDownEvent(pointer: pointer));
        for (final x in [4.0, if (pointer == 2) 8.0]) {
          host.dispatch(
            PointerMoveEvent(
              pointer: pointer,
              position: Offset(x, 0),
              delta: Offset(4, 0),
              timeStamp: Duration(milliseconds: x.toInt()),
            ),
          );
        }
        host.dispatch(
          PointerUpEvent(pointer: pointer, position: Offset(4.0 * pointer, 0), timeStamp: Duration(milliseconds: 12)),
        );
        expect(offsets, pointer == 1 ? isEmpty : [4.0, 4.0]);
      }
    });

    for (final (first, last, consumed, expected) in const [
      (4.0, 8.0, 0.0, 4.0),
      (4.0, 8.0, 2.0, 2.0),
      (4.0, 8.0, 8.0, 0.0),
      (-4.0, -8.0, -2.0, -2.0),
      (12.0, 8.0, 0.0, -4.0),
      (12.0, 8.0, 2.0, -4.0),
    ]) {
      testWidgets('轻扫补发只从可见位移扣除同向消费：截断 $first，松手 $last，内层消费 $consumed', (_) async {
        final host = DispatcherTestHost.chain(depth: 2);
        addTearDown(host.dispose);
        const config = ElEventConfig(tapCancelDistance: 2, dragStartDistance: 100);
        final updates = <ElDragEventDetails>[];
        host.leafDispatcher.event = ElEvent(
          config: config,
          onPointerMove: (e) {
            if (e.globalX == first) e.stopPropagation();
          },
          onHorizontalDragUpdate: (e) => e.consumePrimaryDelta(.horizontal, consumed),
        );
        host.rootDispatcher.event = ElEvent(config: config, onHorizontalDragUpdate: updates.add);
        final pointer = TestPointer();
        host.dispatch(pointer.down(Offset.zero));
        host.dispatch(pointer.move(Offset(first, 0), timeStamp: const Duration(milliseconds: 4)));
        host.dispatch(pointer.move(Offset(last, 0), timeStamp: const Duration(milliseconds: 8)));
        host.dispatch(pointer.up(timeStamp: const Duration(milliseconds: 12)));
        final outer = updates.single;
        expect(outer.delta.dx, last - first);
        expect(outer.remainingDelta.dx, expected);
        expect(outer.remainingLocalDelta.dx, expected);
        expect(outer.dragOffset.dx, last - first);
      });
    }

    testWidgets('轻扫补发逐层扣除被截断的位移和先前的消费', (_) async {
      final host = DispatcherTestHost.chain(depth: 3);
      addTearDown(host.dispose);
      const config = ElEventConfig(tapCancelDistance: 2, dragStartDistance: 100);
      final updates = <(double, double)>[];
      for (var level = 0; level < 3; level++) {
        host.dispatchers[level].event = ElEvent(
          config: config,
          onPointerMove: (e) {
            if (level == 2 && e.globalX == 4 || level == 1 && e.globalX == 8) e.stopPropagation();
          },
          onDragUpdate: (e) {
            updates.add((e.delta.dx, e.remainingDelta.dx));
            e.consumePrimaryDelta(.horizontal, level.toDouble());
          },
        );
      }
      final pointer = TestPointer();
      host.dispatch(pointer.down(Offset.zero));
      for (final x in [4, 8, 12]) {
        host.dispatch(pointer.move(Offset(x.toDouble(), 0), timeStamp: Duration(milliseconds: x)));
      }
      host.dispatch(pointer.up(timeStamp: const Duration(milliseconds: 16)));
      expect(updates, [(12.0, 12.0), (8.0, 6.0), (4.0, 1.0)]);
    });

    testWidgets('轻扫补发的 DragUpdate 和 DragEnd 可独立截断，外层始终清理', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final calls = <String>[];
      final config = ElEventConfig(tapCancelDistance: 2, dragStartDistance: 100);
      host.rootDispatcher.event = ElEvent(
        config: config,
        onDragStart: (_) => calls.add('start'),
        onDragUpdate: (_) => calls.add('update'),
        onDragEnd: (event) => calls.add('end:${event.dragOffset.dx}'),
        onDragCancel: (_) => calls.add('cancel'),
      );
      for (final stopUpdate in [true, false]) {
        host.leafDispatcher.event = ElEvent(
          config: config,
          onDragUpdate: (event) {
            if (stopUpdate) event.stopPropagation();
          },
          onDragEnd: (event) {
            if (!stopUpdate) event.stopPropagation();
          },
        );
        final pointer = stopUpdate ? 12 : 13;
        final point = Offset(4, 0);
        host.dispatch(PointerDownEvent(pointer: pointer));
        host.dispatch(
          PointerMoveEvent(pointer: pointer, position: point, delta: point, timeStamp: Duration(milliseconds: 4)),
        );
        host.dispatch(PointerUpEvent(pointer: pointer, position: point, timeStamp: Duration(milliseconds: 8)));
        expect(calls, stopUpdate ? ['start', 'end:0.0'] : ['start', 'update', 'cancel']);
        expect(host.rootDispatcher.debugRetainedStates, isNot(contains('drag')));
        calls.clear();
      }
    });

    for (final raw in [true, false]) {
      testWidgets('原始输入 ${raw ? 'PointerMove' : 'DragUpdate'} 截断不补发，后续移动仍可到达外层', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.display.refreshRate = 120;
        addTearDown(tester.view.display.resetRefreshRate);
        final deltas = <double>[], ends = <double>[];
        void stop(ElMotionEventDetails event) {
          if (event.globalPosition.dx == 60) event.stopPropagation();
        }

        await pumpEventView(
          tester,
          ElView(
            style: eventTestDefaultStyle,
            event: ElEvent(
              config: ElEventConfig(dragStartDistance: 1),
              onDragUpdate: (event) => deltas.add(event.delta.dx),
              onDragEnd: (event) => ends.add(event.dragOffset.dx),
            ),
            child: ElView(
              style: eventTestDefaultStyle,
              event: ElEvent(
                config: ElEventConfig(dragStartDistance: 1),
                onPointerMove: raw ? stop : null,
                onDragUpdate: raw ? (_) {} : stop,
              ),
            ),
          ),
        );
        for (final resume in [false, true]) {
          final base = tester.binding.currentSystemFrameTimeStamp;
          final gesture = await tester.createGesture();
          await gesture.down(Offset(20, 20), timeStamp: base);
          await gesture.moveTo(Offset(40, 20), timeStamp: base + Duration(milliseconds: 8));
          await gesture.moveTo(Offset(60, 20), timeStamp: base + Duration(milliseconds: 16));
          await tester.pump(Duration(milliseconds: 32));
          expect(deltas, isEmpty);
          if (resume) await gesture.moveTo(Offset(80, 20), timeStamp: base + Duration(milliseconds: 40));
          await gesture.up(timeStamp: base + Duration(milliseconds: 48));
        }
        expect(deltas, [20.0]);
        expect(ends, [0.0, 20.0]);
      });
    }

    testWidgets('DragDown 截断后祖先更换回调结构不会重新加入本轮拖拽', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final starts = <String>[];
      host.leafDispatcher.event = ElEvent(
        onDragDown: (event) => event.stopPropagation(),
        onDragStart: (_) => starts.add('child'),
      );
      host.rootDispatcher.event = ElEvent(onDragStart: (_) => starts.add('parent'));
      host.dispatch(PointerDownEvent(pointer: 14));
      host.rootDispatcher.event = ElEvent(onHorizontalDragStart: (_) => starts.add('replaced'));
      host.dispatch(PointerMoveEvent(pointer: 14, position: Offset(60, 0), delta: Offset(60, 0)));
      host.dispatch(PointerUpEvent(pointer: 14, position: Offset(60, 0)));
      expect(starts, ['child']);
    });

    testWidgets('axis-specific proposal locks the member to its first public DragStart group', (_) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      var childHorizontalStarts = 0;
      var childHorizontalEnds = 0;
      var childVerticalStarts = 0;
      var parentHorizontalStarts = 0;
      var parentHorizontalEnds = 0;
      host.rootDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 0),
        onHorizontalDragStart: (_) => parentHorizontalStarts++,
        onHorizontalDragEnd: (_) => parentHorizontalEnds++,
      );
      host.leafDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 20),
        onHorizontalDragStart: (_) => childHorizontalStarts++,
        onHorizontalDragEnd: (_) => childHorizontalEnds++,
        onVerticalDragStart: (_) => childVerticalStarts++,
      );

      host.dispatch(const PointerDownEvent(pointer: 3, position: Offset.zero));
      host.dispatch(const PointerMoveEvent(pointer: 3, position: Offset(5, 0), delta: Offset(5, 0)));
      expect((childHorizontalStarts, parentHorizontalStarts), (1, 1));

      host.dispatch(const PointerMoveEvent(pointer: 3, position: Offset(5, 30), delta: Offset(0, 30)));
      expect(childVerticalStarts, 0, reason: '一次 pointer 手势只能有一个胜出回调组。');
      expect(childHorizontalStarts, 1);
      host.dispatch(const PointerUpEvent(pointer: 3, position: Offset(5, 30)));
      expect((childHorizontalEnds, parentHorizontalEnds), (1, 1));
    });

    testWidgets('child drag on another axis does not starve ancestor drag tracking', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      var parentDragStarts = 0;
      var childDragStarts = 0;

      host.rootDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 3),
        onHorizontalDragStart: (_) => parentDragStarts++,
      );
      host.leafDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 3),
        onVerticalDragStart: (_) => childDragStarts++,
      );

      const down = PointerDownEvent(
        pointer: 1,
        position: Offset.zero,
        buttons: kPrimaryButton,
        timeStamp: Duration.zero,
      );
      const move = PointerMoveEvent(
        pointer: 1,
        position: Offset(20, 0),
        delta: Offset(20, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 16),
      );

      host.dispatch(down);
      host.dispatch(move);

      expect(childDragStarts, 0);
      expect(parentDragStarts, 1);
    });

    testWidgets('DRAG-1: passive nested drags preserve descendant tap activation', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final parentPhases = <String>[];
      final childPhases = <String>[];
      host.rootDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => parentPhases.add('dragStart'),
        onDragUpdate: (_) => parentPhases.add('dragUpdate'),
        onDragEnd: (_) => parentPhases.add('dragEnd'),
      );
      host.leafDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 3),
        onTapDown: (_) => childPhases.add('tapDown'),
        onTapUp: (_) => childPhases.add('tapUp'),
        onTap: (_) => childPhases.add('tap'),
        onDragStart: (_) => childPhases.add('dragStart'),
        onDragUpdate: (_) => childPhases.add('dragUpdate'),
        onDragEnd: (_) => childPhases.add('dragEnd'),
      );

      const down = PointerDownEvent(
        pointer: 1,
        position: Offset.zero,
        buttons: kPrimaryButton,
        timeStamp: Duration.zero,
      );
      const start = PointerMoveEvent(
        pointer: 1,
        position: Offset(20, 0),
        delta: Offset(20, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 16),
      );
      const update = PointerMoveEvent(
        pointer: 1,
        position: Offset(28, 0),
        delta: Offset(8, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 32),
      );
      const up = PointerUpEvent(pointer: 1, position: Offset(28, 0), timeStamp: Duration(milliseconds: 64));

      for (final event in [down, start, update, up]) {
        host.dispatch(event);
      }

      expect(parentPhases, ['dragStart', 'dragUpdate', 'dragEnd'], reason: '被动拖拽各自报告完整生命周期');
      expect(childPhases, [
        'tapDown',
        'dragStart',
        'dragUpdate',
        'dragEnd',
        'tapUp',
        'tap',
      ], reason: 'passive drag 只报告语义，不取消同节点 tap；实际消费者必须显式 eager');
      // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
      await tester.pump(Duration(milliseconds: 100));
    });

    testWidgets('DRAG-2: up-stage fling rescue cancels tap but preserves tapUp', (_) async {
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      final phases = <String>[];
      host.leafDispatcher.event = ElEvent(
        config: ElEventConfig(tapCancelDistance: 2, dragStartDistance: 100),

        onPointerDown: (_) => phases.add('pointerDown'),
        onTapDown: (_) => phases.add('tapDown'),
        onPointerUp: (_) => phases.add('pointerUp'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
        onTapCancel: (_) => phases.add('tapCancel'),
        onDragStart: (event) {
          phases.add('dragStart');
          event.eagerGesture(cancelSelfTap: true);
        },
        onDragEnd: (_) => phases.add('dragEnd'),
      );

      host.dispatch(const PointerDownEvent(pointer: 2, position: Offset.zero, timeStamp: Duration.zero));
      host.dispatch(
        const PointerMoveEvent(
          pointer: 2,
          position: Offset(4, 0),
          delta: Offset(4, 0),
          timeStamp: Duration(milliseconds: 4),
        ),
      );
      host.dispatch(const PointerUpEvent(pointer: 2, position: Offset(4, 0), timeStamp: Duration(milliseconds: 8)));

      expect(phases, hasLength(7));
      expect(phases.toSet(), <String>{
        'pointerDown',
        'tapDown',
        'pointerUp',
        'dragStart',
        'tapCancel',
        'dragEnd',
        'tapUp',
      });
    });

    testWidgets('ancestor drag does not globally cancel descendant movement gesture', (tester) async {
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      final parentPhases = <String>[];
      final childPhases = <String>[];

      host.rootDispatcher.event = .new(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => parentPhases.add('dragStart'),
        onDragEnd: (_) => parentPhases.add('dragEnd'),
      );
      host.leafDispatcher.event = .new(
        config: ElEventConfig(longPressDelay: Duration(milliseconds: 30), dragStartDistance: 3),

        onLongPress: (_) => childPhases.add('longPress'),
        onTapUp: (_) => childPhases.add('tapUp'),
        onTap: (_) => childPhases.add('tap'),
        onDragStart: (_) => childPhases.add('dragStart'),
      );

      const down = PointerDownEvent(
        pointer: 1,
        position: Offset.zero,
        buttons: kPrimaryButton,
        timeStamp: Duration.zero,
      );
      const start = PointerMoveEvent(
        pointer: 1,
        position: Offset(20, 0),
        delta: Offset(20, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 16),
      );
      const up = PointerUpEvent(pointer: 1, position: Offset(20, 0), timeStamp: Duration(milliseconds: 64));

      host.directRoot(down);
      host.directLeaf(down);
      dispatchTestPointerInput(down);
      host.directRoot(start);
      host.directLeaf(start);
      dispatchTestPointerInput(start);
      await tester.pump(const Duration(milliseconds: 80));
      host.dispatch(up);

      expect(parentPhases, ['dragStart', 'dragEnd'], reason: 'passive nested drag 可并存，但同一 dispatcher 的同相位回调不重复');
      expect(childPhases, ['dragStart', 'tapUp', 'tap'], reason: '移动取消 longPress 等待，但 passive drag 不取消同节点 tap');
      // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
      await tester.pump(Duration(milliseconds: 100));
    });
  });
}
