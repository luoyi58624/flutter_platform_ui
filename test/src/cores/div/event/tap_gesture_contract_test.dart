import 'package:base_ui/base_ui.dart' show ElEvent, ElEventConfig, ElEventDetails, ElEventHandler, ElStyle, ElView;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;
import 'package:base_ui/src/cores/div/event/dispatcher.dart' show EventDispatcher;

import '../support/dispatcher_test_host.dart';
import '../support/widget_test_host.dart';

void main() {
  setUp(EventDispatcher.debugReset);

  group('Tap (primary)', () {
    testWidgets('fires tapDown → tapUp → tap in order', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTapDown: (_) => phases.add('tapDown'),
            onTapUp: (_) => phases.add('tapUp'),
            onTap: (_) => phases.add('tap'),
          ),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(phases, ['tapDown', 'tapUp', 'tap']);
    });
  });

  group('DoubleTap', () {
    void sendPrimaryTap(DispatcherTestHost host, int ordinal) {
      final at = Duration(milliseconds: ordinal * 40);
      host.dispatch(PointerDownEvent(position: const Offset(3, 4), timeStamp: at));
      host.dispatch(PointerUpEvent(position: const Offset(3, 4), timeStamp: at));
    }

    test('未声明三击时第 2、4 次 PointerDown 连续触发两次双击', () {
      final doubles = <int>[];
      var ordinal = 0;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      host.leafDispatcher.event = .new(onDoubleTapDown: (_) => doubles.add(ordinal));

      for (ordinal = 1; ordinal <= 4; ordinal++) {
        sendPrimaryTap(host, ordinal);
      }

      expect(doubles, <int>[2, 4]);
    });

    test('声明三击时第 2 次双击、第 3 次三击，第 5 次才进入下一组双击', () {
      final phases = <String>[];
      var ordinal = 0;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      host.leafDispatcher.event = .new(
        onDoubleTapDown: (_) => phases.add('double-down:$ordinal'),
        onTripleTapDown: (_) => phases.add('triple-down:$ordinal'),
        onTripleTap: (_) => phases.add('triple-up:$ordinal'),
      );

      for (ordinal = 1; ordinal <= 5; ordinal++) {
        sendPrimaryTap(host, ordinal);
      }

      expect(phases, <String>['double-down:2', 'triple-down:3', 'triple-up:3', 'double-down:5']);
    });

    test('两组双击之间只改变 Drag 参数时保留第 3 次点击建立的连击窗口', () {
      final doubles = <int>[];
      var ordinal = 0;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      void onDoubleTapDown(ElEventDetails _) => doubles.add(ordinal);
      host.leafDispatcher.event = ElEvent(onDoubleTapDown: onDoubleTapDown);

      for (ordinal = 1; ordinal <= 3; ordinal++) {
        sendPrimaryTap(host, ordinal);
      }
      host.leafDispatcher.event = ElEvent(
        config: ElEventConfig(dragStartDistance: 8),
        onDoubleTapDown: onDoubleTapDown,
      );
      ordinal = 4;
      sendPrimaryTap(host, ordinal);

      expect(doubles, <int>[2, 4]);
    });

    test('连击识别参数变化仍会清除旧窗口', () {
      var doubles = 0;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      void onDoubleTapDown(ElEventDetails _) => doubles++;
      host.leafDispatcher.event = ElEvent(onDoubleTapDown: onDoubleTapDown);
      sendPrimaryTap(host, 1);

      host.leafDispatcher.event = ElEvent(
        config: ElEventConfig(doubleTapInterval: Duration(milliseconds: 500)),
        onDoubleTapDown: onDoubleTapDown,
      );
      sendPrimaryTap(host, 2);

      expect(doubles, 0);
    });

    testWidgets('fires onDoubleTapDown on second pointer down before up', (tester) async {
      final phases = <String>[];
      Object? originalEvent;
      int? tapCount;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onDoubleTapDown: (e) {
              phases.add('down');
              originalEvent = e.originalEvent;
              tapCount = e.tapCount;
            },
            onDoubleTap: (_) => phases.add('up'),
          ),
        ),
      );

      final first = await tester.createGesture(pointer: 41, kind: PointerDeviceKind.mouse);
      await first.down(const Offset(30, 30));
      await first.up();
      await tester.pump(const Duration(milliseconds: 50));

      final second = await tester.createGesture(pointer: 42, kind: PointerDeviceKind.mouse);
      await second.down(const Offset(30, 30));
      expect(phases, <String>['down']);
      expect(originalEvent, isA<PointerDownEvent>());
      expect((originalEvent! as PointerDownEvent).pointer, 42);
      expect(tapCount, 2);

      await second.up();
      await tester.pumpAndSettle();
      expect(phases, <String>['down', 'up']);
    });

    testWidgets('fires onDoubleTap on two rapid taps', (tester) async {
      var doubles = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onDoubleTap: (_) => doubles++),
        ),
      );
      await tester.tapAt(const Offset(30, 30));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(30, 30));
      await tester.pumpAndSettle();
      expect(doubles, 1);
    });

    testWidgets('two slow taps do not register as doubleTap', (tester) async {
      var doubles = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onDoubleTap: (_) => doubles++),
        ),
      );
      await tester.tapAt(const Offset(30, 30));
      await tester.pump(const Duration(seconds: 1));
      await tester.tapAt(const Offset(30, 30));
      await tester.pumpAndSettle();
      expect(doubles, 0);
    });

    // 鼠标定位精确，相隔数个字符的两次点击不应并成双击；触摸保留官方的宽容差。
    for (final (kind, distance, expected) in [
      (PointerDeviceKind.mouse, 3.0, 1),
      (PointerDeviceKind.mouse, 20.0, 0),
      (PointerDeviceKind.stylus, 20.0, 0),
      (PointerDeviceKind.touch, 20.0, 1),
    ]) {
      testWidgets('${kind.name} taps $distance px apart give $expected doubleTap', (tester) async {
        var doubles = 0;
        await pumpEventView(
          tester,
          ElView(
            style: eventTestDefaultStyle,
            event: .new(onDoubleTap: (_) => doubles++),
          ),
        );
        await tester.tapAt(const Offset(30, 30), kind: kind);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(Offset(30 + distance, 30), kind: kind);
        await tester.pumpAndSettle();
        expect(doubles, expected);
      });
    }
  });

  group('TripleTap', () {
    void sendPrimaryTap(DispatcherTestHost host, Duration at) {
      host.dispatch(PointerDownEvent(position: const Offset(3, 4), timeStamp: at));
      host.dispatch(PointerUpEvent(position: const Offset(3, 4), timeStamp: at));
    }

    test('fires onTripleTap on three rapid taps', () {
      var triples = 0;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      host.leafDispatcher.event = .new(onTripleTap: (_) => triples++);
      sendPrimaryTap(host, Duration.zero);
      sendPrimaryTap(host, const Duration(milliseconds: 50));
      sendPrimaryTap(host, const Duration(milliseconds: 100));
      expect(triples, 1);
    });

    test('fires onTripleTapDown on third pointer down before up', () {
      final phases = <String>[];
      Object? originalEvent;
      int? tapCount;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      host.leafDispatcher.event = .new(
        onTripleTapDown: (event) {
          phases.add('down');
          originalEvent = event.originalEvent;
          tapCount = event.tapCount;
        },
        onTripleTap: (_) => phases.add('up'),
      );

      sendPrimaryTap(host, Duration.zero);
      sendPrimaryTap(host, const Duration(milliseconds: 50));
      host.dispatch(
        PointerDownEvent(position: const Offset(3, 4), timeStamp: const Duration(milliseconds: 100), pointer: 3),
      );
      expect(phases, <String>['down']);
      expect(originalEvent, isA<PointerDownEvent>());
      expect((originalEvent! as PointerDownEvent).pointer, 3);
      expect(tapCount, 3);

      host.dispatch(
        PointerUpEvent(position: const Offset(3, 4), timeStamp: const Duration(milliseconds: 100), pointer: 3),
      );
      expect(phases, <String>['down', 'up']);
    });

    test('third tap outside interval does not register as tripleTap', () {
      var triples = 0;
      final host = DispatcherTestHost.chain(depth: 2);
      addTearDown(host.dispose);
      host.leafDispatcher.event = .new(onTripleTap: (_) => triples++);
      sendPrimaryTap(host, Duration.zero);
      sendPrimaryTap(host, const Duration(milliseconds: 50));
      sendPrimaryTap(host, const Duration(milliseconds: 500));
      expect(triples, 0);
    });
  });

  group('LongPress', () {
    testWidgets('fires onLongPress when held', (tester) async {
      var presses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onLongPress: (_) => presses++),
        ),
      );
      await tester.longPressAt(const Offset(40, 40));
      await tester.pumpAndSettle();
      expect(presses, 1);
    });

    testWidgets('quick tap does not fire onLongPress', (tester) async {
      var presses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onLongPress: (_) => presses++),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(presses, 0);
    });

    testWidgets('honors custom longPressDelay and suppresses tap', (tester) async {
      var presses = 0;
      var taps = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
            onLongPress: (_) => presses++,
            onTap: (_) => taps++,
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(40, 40), pointer: 41);
      await tester.pump(const Duration(milliseconds: 30));
      await gesture.up();
      await tester.pump();

      expect(presses, 1);
      expect(taps, 0);
    });

    testWidgets('preventDefault rejects automatic longPress ownership', (tester) async {
      var presses = 0;
      var taps = 0;
      var ancestorUps = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: ElEvent(onPointerUp: (_) => ancestorUps++),
          child: ElView(
            style: eventTestDefaultStyle,
            event: ElEvent(
              config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
              onLongPress: (event) {
                presses++;
                event.preventDefault();
              },
              onTap: (_) => taps++,
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(40, 40), pointer: 42);
      await tester.pump(const Duration(milliseconds: 30));
      await gesture.up();
      await tester.pump();

      expect(presses, 1);
      expect(taps, 1, reason: '拒绝长按默认认领后，本节点 Tap 资格保持');
      expect(ancestorUps, 1, reason: '拒绝长按不得收缩 pointer 事件链');
    });
  });

  group('Secondary tap', () {
    testWidgets('right click triggers down + up + tap phases', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onSecondaryTapDown: (_) => phases.add('secondaryTapDown'),
            onSecondaryTapUp: (_) => phases.add('secondaryTapUp'),
            onSecondaryTap: (_) => phases.add('secondaryTap'),
          ),
        ),
      );
      await clickPointerButtonAt(tester, const Offset(20, 20), kSecondaryButton);
      await tester.pump();
      expect(phases, contains('secondaryTapDown'));
      expect(phases, contains('secondaryTapUp'));
      expect(phases, contains('secondaryTap'));
    });

    testWidgets('right click never enters the primary longPress chain', (tester) async {
      var longPresses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
            onSecondaryTapDown: (_) {},
            onLongPress: (_) => longPresses++,
          ),
        ),
      );

      final gesture = await tester.createGesture(pointer: 9, kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
      await gesture.down(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.up();
      await tester.pump();

      expect(longPresses, 0);
    });

    testWidgets('moving beyond cancel distance permanently suppresses secondaryTap but not secondaryTapUp', (
      tester,
    ) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onSecondaryTapDown: (_) => phases.add('secondaryTapDown'),
            onSecondaryTapUp: (_) => phases.add('secondaryTapUp'),
            onSecondaryTap: (_) => phases.add('secondaryTap'),
          ),
        ),
      );

      final gesture = await tester.createGesture(pointer: 7, kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
      await gesture.down(const Offset(20, 20));
      // 越界移出（> tapCancelDistance 默认 10）再移回原位：excursion 永久取消
      // *Tap，终点距离合格也不得复活（对齐 onTap 的移动取消语义）；*TapUp
      // 不受移动影响照常 fire（对齐 onTapUp / DOM mouseup）。
      await gesture.moveTo(const Offset(40, 20));
      await gesture.moveTo(const Offset(20, 20));
      await gesture.up();
      await tester.pump();

      expect(phases, ['secondaryTapDown', 'secondaryTapUp']);
    });
  });

  group('Tertiary tap', () {
    testWidgets('middle click triggers down + up + tap phases', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTertiaryTapDown: (_) => phases.add('tertiaryTapDown'),
            onTertiaryTapUp: (_) => phases.add('tertiaryTapUp'),
            onTertiaryTap: (_) => phases.add('tertiaryTap'),
          ),
        ),
      );
      await clickPointerButtonAt(tester, const Offset(20, 20), kTertiaryButton);
      await tester.pump();
      expect(phases, contains('tertiaryTapDown'));
      expect(phases, contains('tertiaryTapUp'));
      expect(phases, contains('tertiaryTap'));
    });

    testWidgets('middle click never enters the primary longPress chain', (tester) async {
      var longPresses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
            onTertiaryTapDown: (_) {},
            onLongPress: (_) => longPresses++,
          ),
        ),
      );

      final gesture = await tester.createGesture(pointer: 9, kind: PointerDeviceKind.mouse, buttons: kTertiaryButton);
      await gesture.down(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.up();
      await tester.pump();

      expect(longPresses, 0);
    });
  });

  group('Forward / Back side buttons', () {
    testWidgets('forward button triggers down + up + tap phases', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onForwardTapDown: (_) => phases.add('forwardTapDown'),
            onForwardTapUp: (_) => phases.add('forwardTapUp'),
            onForwardTap: (_) => phases.add('forwardTap'),
          ),
        ),
      );
      await clickPointerButtonAt(tester, const Offset(20, 20), kForwardMouseButton);
      await tester.pump();
      expect(phases, ['forwardTapDown', 'forwardTapUp', 'forwardTap']);
    });

    testWidgets('back button triggers down + up + tap phases', (tester) async {
      final phases = <String>[];
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onBackTapDown: (_) => phases.add('backTapDown'),
            onBackTapUp: (_) => phases.add('backTapUp'),
            onBackTap: (_) => phases.add('backTap'),
          ),
        ),
      );
      await clickPointerButtonAt(tester, const Offset(20, 20), kBackMouseButton);
      await tester.pump();
      expect(phases, ['backTapDown', 'backTapUp', 'backTap']);
    });

    testWidgets('side buttons never enter the primary longPress chain', (tester) async {
      Future<void> expectNoLongPress(int button, ElEventHandler downHandler) async {
        var longPresses = 0;
        await pumpEventView(
          tester,
          ElView(
            style: eventTestDefaultStyle,
            event: .new(
              config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
              onForwardTapDown: button == kForwardMouseButton ? downHandler : null,
              onBackTapDown: button == kBackMouseButton ? downHandler : null,
              onLongPress: (_) => longPresses++,
            ),
          ),
        );

        final gesture = await tester.createGesture(pointer: 9, kind: PointerDeviceKind.mouse, buttons: button);
        await gesture.down(const Offset(20, 20));
        await tester.pump(const Duration(milliseconds: 40));
        await gesture.up();
        await tester.pump();

        expect(longPresses, 0);
      }

      await expectNoLongPress(kForwardMouseButton, (_) {});
      await expectNoLongPress(kBackMouseButton, (_) {});
    });
  });

  group('Cancel', () {
    testWidgets('moving pointer far away after down fires onTapCancel', (tester) async {
      var cancels = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onTap: (_) {}, onTapCancel: (_) => cancels++),
        ),
      );
      final gesture = await tester.startGesture(const Offset(30, 30));
      await tester.pump();
      await gesture.moveBy(const Offset(300, 300));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(cancels, greaterThanOrEqualTo(1));
    });
  });

  group('isTapPressed 显式关闭触摸保留时立即恢复', () {
    testWidgets('initial isTapPressed is false', (tester) async {
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onTap: (_) {}),
        ),
      );
      final box = tester.renderObject<RenderBox>(find.byType(ElView));
      expect(EventDispatcher.of(box)!.isTapPressed, isFalse);
    });

    testWidgets('PointerDown flips isTapPressed true, PointerUp 立即 false', (tester) async {
      // 显式关闭轻触保留后仍支持立即进入、立即退出。
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(delayTouchUp: Duration.zero),
            onTap: (_) {},
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(find.byType(ElView));
      final dispatcher = EventDispatcher.of(box)!;
      final gesture = await tester.startGesture(const Offset(20, 20));
      await tester.pump();
      expect(dispatcher.isTapPressed, isTrue);
      await gesture.up();
      await tester.pump();
      expect(dispatcher.isTapPressed, isFalse, reason: 'delayTouchUp 为零时在 PointerUp 立即 false');
    });

    testWidgets('onTap fires immediately on PointerUp regardless of active release delay', (tester) async {
      var taps = 0;
      Duration? tapTime;
      // 使用测试虚拟时钟验证同步派发，避免并行负载影响墙钟耗时。
      late DateTime startedAt;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTap: (_) {
              taps++;
              tapTime = tester.binding.clock.now().difference(startedAt);
            },
          ),
        ),
      );
      startedAt = tester.binding.clock.now();
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(taps, 1);
      // onTap 在 PointerUp 后立即 fire，不等 100ms active release
      expect(tapTime!, Duration.zero);
    });

    testWidgets('onTapUp also fires immediately, not delayed by active release', (tester) async {
      var tapUps = 0;
      Duration? upTime;
      late DateTime startedAt;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTapUp: (_) {
              tapUps++;
              upTime = tester.binding.clock.now().difference(startedAt);
            },
          ),
        ),
      );
      startedAt = tester.binding.clock.now();
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(tapUps, 1);
      expect(upTime!, Duration.zero);
    });

    testWidgets('rapid double tap: every press flips isTapPressed true / false', (tester) async {
      // 关闭轻触保留时，每次按下与抬起都立即翻转。
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(delayTouchUp: Duration.zero),
            onTap: (_) {},
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(find.byType(ElView));
      final dispatcher = EventDispatcher.of(box)!;

      // Tap 1
      var gesture = await tester.startGesture(const Offset(20, 20));
      await tester.pump();
      expect(dispatcher.isTapPressed, isTrue);
      await gesture.up();
      await tester.pump();
      expect(dispatcher.isTapPressed, isFalse);

      // Tap 2（紧跟其后，没有 release window）
      gesture = await tester.startGesture(const Offset(20, 20));
      await tester.pump();
      expect(dispatcher.isTapPressed, isTrue, reason: 'click 2 down 必须重新触发 active true');
      await gesture.up();
      await tester.pump();
      expect(dispatcher.isTapPressed, isFalse);
    });
  });

  group('ignoreDoubleTapDelay = true (immediate single tap)', () {
    testWidgets('single tap fires onTap immediately on PointerUp', (tester) async {
      Duration? tapTime;
      late DateTime startedAt;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: true),
            onTap: (_) => tapTime = tester.binding.clock.now().difference(startedAt),
            onDoubleTap: (_) {},
          ),
        ),
      );
      startedAt = tester.binding.clock.now();
      await tester.tap(find.byType(ElView));
      await tester.pump();
      // 显式 ignoreDoubleTapDelay=true：即使绑了 onDoubleTap，onTap 也不延迟
      expect(tapTime, isNotNull);
      expect(tapTime!, Duration.zero);
      // 让双击窗口 timer 跑完，避免 widget tree dispose 时
      // 'Timer is still pending' assertion 失败。
      await tester.pumpAndSettle();
    });

    testWidgets('double tap fires onDoubleTap and onTap (twice)', (tester) async {
      var taps = 0;
      var doubles = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: true),
            onTap: (_) => taps++,
            onDoubleTap: (_) => doubles++,
          ),
        ),
      );
      await tester.tapAt(const Offset(30, 30));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(30, 30));
      await tester.pumpAndSettle();
      // 双击不影响单击执行：两次 onTap + 一次 onDoubleTap
      expect(taps, 2);
      expect(doubles, 1);
    });
  });

  group('ignoreDoubleTapDelay = false (default behaviour)', () {
    testWidgets('single tap is delayed by doubleTapInterval', (tester) async {
      var tapFired = false;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => tapFired = true,
            onDoubleTap: (_) {},
          ),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      // PointerUp 后立刻不 fire
      expect(tapFired, isFalse);
      // 默认 doubleTapInterval = 300ms，等 350ms 后应该已 fire
      await tester.pump(const Duration(milliseconds: 350));
      expect(tapFired, isTrue);
    });

    testWidgets('double tap suppresses pending onTap', (tester) async {
      var taps = 0;
      var doubles = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => taps++,
            onDoubleTap: (_) => doubles++,
          ),
        ),
      );
      await tester.tapAt(const Offset(30, 30));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(30, 30));
      await tester.pumpAndSettle();
      // ignoreDoubleTapDelay=false 双击场景：onTap 全被吞掉，只有一次 onDoubleTap
      expect(taps, 0);
      expect(doubles, 1);
    });

    testWidgets('onTapUp fires immediately even when ignoreDoubleTapDelay=false', (tester) async {
      var tapUps = 0;
      Duration? upTime;
      late DateTime startedAt;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) {},
            onTapUp: (_) {
              tapUps++;
              upTime = tester.binding.clock.now().difference(startedAt);
            },
            onDoubleTap: (_) {},
          ),
        ),
      );
      startedAt = tester.binding.clock.now();
      await tester.tap(find.byType(ElView));
      await tester.pump();
      // onTapUp 不受 ignoreDoubleTapDelay 影响，PointerUp 时立即 fire
      expect(tapUps, 1);
      expect(upTime!, Duration.zero);
      await tester.pumpAndSettle();
    });

    testWidgets('no onDoubleTap declared → ignoreDoubleTapDelay is ignored, onTap fires immediately', (tester) async {
      Duration? tapTime;
      late DateTime startedAt;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => tapTime = tester.binding.clock.now().difference(startedAt),
          ),
        ),
      );
      startedAt = tester.binding.clock.now();
      await tester.tap(find.byType(ElView));
      await tester.pump();
      // ignoreDoubleTapDelay=false 但没有 onDoubleTap，没有要等的双击窗口 → 立即 fire
      expect(tapTime!, Duration.zero);
    });
  });

  group('long press owns the chain and keeps winner terminal phases', () {
    testWidgets('longPress fires; onTap does NOT', (tester) async {
      var taps = 0;
      var presses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTap: (_) => taps++,
            onLongPress: (event) {
              presses++;
              event.eagerGesture(cancelSelfTap: true);
            },
          ),
        ),
      );
      await tester.longPressAt(const Offset(40, 40));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(taps, 0);
    });

    testWidgets('longPress fires; onTapUp still fires on release', (tester) async {
      var tapUps = 0;
      var presses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            onTapUp: (_) => tapUps++,
            onLongPress: (event) {
              presses++;
              event.eagerGesture(cancelSelfTap: true);
            },
          ),
        ),
      );
      await tester.longPressAt(const Offset(40, 40));
      await tester.pumpAndSettle();
      expect(presses, 1);
      expect(tapUps, 1);
    });

    testWidgets('LONG-2: longPress owns ancestors while preserving winner tapUp and drag terminal', (tester) async {
      var childLongPresses = 0;
      var childCancels = 0;
      var childTapUps = 0;
      var childTaps = 0;
      var childDragStarts = 0;
      var childDragUpdates = 0;
      var childDragEnds = 0;
      var parentLongPresses = 0;
      var parentTapUps = 0;
      var parentTaps = 0;
      var parentDragStarts = 0;

      await pumpEventView(
        tester,
        ElView(
          style: const ElStyle(width: 100, height: 100),
          event: .new(
            config: ElEventConfig(longPressDelay: Duration(milliseconds: 20), dragStartDistance: 3),

            onLongPress: (_) => parentLongPresses++,
            onTapUp: (_) => parentTapUps++,
            onTap: (_) => parentTaps++,
            onDragStart: (_) => parentDragStarts++,
          ),
          child: ElView(
            style: const ElStyle(width: 40, height: 40),
            event: .new(
              config: ElEventConfig(longPressDelay: Duration(milliseconds: 20), dragStartDistance: 3),

              onLongPress: (event) {
                childLongPresses++;
                event.eagerGesture(cancelSelfTap: true);
              },
              onTapCancel: (_) => childCancels++,
              onTapUp: (_) => childTapUps++,
              onTap: (_) => childTaps++,
              onDragStart: (_) => childDragStarts++,
              onDragUpdate: (_) => childDragUpdates++,
              onDragEnd: (_) => childDragEnds++,
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(0, 4));
      await gesture.moveBy(const Offset(0, 4));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(childLongPresses, 1);
      expect(childCancels, 1);
      expect(childTapUps, 1);
      expect(childTaps, 0);
      expect(childDragStarts, 1);
      expect(childDragUpdates, 1);
      expect(childDragEnds, 1);
      expect(parentLongPresses, 0, reason: 'long press does not bubble and the child wins this primary chain');
      expect(parentTapUps, 0);
      expect(parentTaps, 0);
      expect(parentDragStarts, 0);
    });

    testWidgets('movement beyond drag threshold before longPressDelay makes drag win', (tester) async {
      var longPresses = 0;
      var dragStarts = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(longPressDelay: Duration(milliseconds: 60), dragStartDistance: 3),

            onLongPress: (_) => longPresses++,
            onDragStart: (event) {
              dragStarts++;
              event.eagerGesture(cancelSelfTap: true);
            },
          ),
        ),
      );

      final gesture = await tester.startGesture(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 10));
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(milliseconds: 80));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(dragStarts, 1);
      expect(longPresses, 0);
    });

    testWidgets('longPress also cancels pending deferred onTap', (tester) async {
      var taps = 0;
      var presses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => taps++,
            onDoubleTap: (_) {},
            onLongPress: (event) {
              presses++;
              event.eagerGesture(cancelSelfTap: true);
            },
          ),
        ),
      );
      await tester.longPressAt(const Offset(40, 40));
      await tester.pumpAndSettle();
      // long press 触发后 pending 的延迟 tap 也被取消
      expect(presses, 1);
      expect(taps, 0);
    });

    testWidgets('quick tap (no long press) still fires onTap normally', (tester) async {
      var taps = 0;
      var presses = 0;
      await pumpEventView(
        tester,
        ElView(
          style: eventTestDefaultStyle,
          event: .new(onTap: (_) => taps++, onLongPress: (_) => presses++),
        ),
      );
      await tester.tap(find.byType(ElView));
      await tester.pump();
      expect(taps, 1);
      expect(presses, 0);
    });
  });

  testWidgets('TAP-5A: deferred child Tap does not delay or replay its ancestor Tap', (tester) async {
    var outerTaps = 0;
    var innerTaps = 0;
    await pumpEventView(
      tester,
      ElView(
        style: eventTestDefaultStyle,
        event: .new(onTap: (_) => outerTaps++),
        child: ElView(
          style: const ElStyle(width: 60, height: 60, bgColor: Color(0xFF0000FF)),
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => innerTaps++,
            onDoubleTap: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(ElView).last);
    await tester.pump();
    expect(outerTaps, 1, reason: 'child 的等待只作用于自身 onTap');
    expect(innerTaps, 0);
    await tester.pump(const Duration(milliseconds: 350));
    expect(innerTaps, 1);
    expect(outerTaps, 1, reason: '到期只调用 child 自身，不再次冒泡');
  });

  testWidgets('TAP-5B: deferred child Tap cannot retroactively stop its ancestor Tap', (tester) async {
    var outerTaps = 0;
    var innerTaps = 0;
    await pumpEventView(
      tester,
      ElView(
        style: eventTestDefaultStyle,
        event: .new(onTap: (_) => outerTaps++),
        child: ElView(
          style: const ElStyle(width: 60, height: 60, bgColor: Color(0xFF0000FF)),
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (event) {
              innerTaps++;
              event.stopPropagation();
            },
            onDoubleTap: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(ElView).last);
    await tester.pump(const Duration(milliseconds: 350));

    expect(innerTaps, 1);
    expect(outerTaps, 1);
  });

  testWidgets('TAP-6A: each doubleTap listener suppresses only its own pending Tap', (tester) async {
    var outerTaps = 0;
    var innerTaps = 0;
    var outerDoubleTaps = 0;
    var innerDoubleTaps = 0;
    await pumpEventView(
      tester,
      ElView(
        style: eventTestDefaultStyle,
        event: .new(onTap: (_) => outerTaps++, onDoubleTap: (_) => outerDoubleTaps++),
        child: ElView(
          style: const ElStyle(width: 60, height: 60, bgColor: Color(0xFF0000FF)),
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => innerTaps++,
            onDoubleTap: (_) => innerDoubleTaps++,
          ),
        ),
      ),
    );

    final target = find.byType(ElView).last;
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 350));

    expect(innerTaps, 0);
    expect(outerTaps, 0);
    expect(innerDoubleTaps, 1);
    expect(outerDoubleTaps, 1, reason: 'doubleTap 也沿同一逻辑 route 恰好传播一次');
  });

  testWidgets('TAP-6B: each tripleTap listener suppresses only its own pending Tap', (tester) async {
    var outerTaps = 0;
    var innerTaps = 0;
    var outerTripleTaps = 0;
    var innerTripleTaps = 0;
    await pumpEventView(
      tester,
      ElView(
        style: eventTestDefaultStyle,
        event: .new(onTap: (_) => outerTaps++, onTripleTap: (_) => outerTripleTaps++),
        child: ElView(
          style: const ElStyle(width: 60, height: 60, bgColor: Color(0xFF0000FF)),
          event: .new(
            config: ElEventConfig(ignoreDoubleTapDelay: false),
            onTap: (_) => innerTaps++,
            onDoubleTap: (_) {},
            onTripleTap: (_) => innerTripleTaps++,
          ),
        ),
      ),
    );

    final target = find.byType(ElView).last;
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 350));

    expect(innerTaps, 0);
    expect(outerTaps, 0);
    expect(innerTripleTaps, 1);
    expect(outerTripleTaps, 1);
  });

  testWidgets('TAP-7B: drag cancellation resets double and triple tap windows', (tester) async {
    for (final tapsBeforeDrag in <int>[1, 2]) {
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      final trace = <String>[];
      host.leafDispatcher.event = ElEvent(
        // 本例记录立即单击，以单独验证拖拽取消后的连击窗口重置。
        config: ElEventConfig(dragStartDistance: 3, ignoreDoubleTapDelay: true),
        onTap: (_) => trace.add('tap'),
        onDoubleTapDown: (_) => trace.add('doubleTapDown'),
        onDoubleTap: (_) => trace.add('doubleTap'),
        onTripleTapDown: (_) => trace.add('tripleTapDown'),
        onTripleTap: (_) => trace.add('tripleTap'),
        onTapCancel: (_) => trace.add('tapCancel'),
        onDragStart: (event) {
          trace.add('dragStart');
          event.eagerGesture(cancelSelfTap: true);
        },
        onDragEnd: (_) => trace.add('dragEnd'),
      );

      for (var index = 0; index < tapsBeforeDrag; index++) {
        final millis = index * 40;
        host.tap(
          pointer: 80 + index,
          downTime: Duration(milliseconds: millis),
          upTime: Duration(milliseconds: millis + 10),
        );
      }
      final dragMillis = tapsBeforeDrag * 40;
      host.dispatch(
        PointerDownEvent(
          pointer: 90,
          position: Offset.zero,
          timeStamp: Duration(milliseconds: dragMillis),
        ),
      );
      host.dispatch(
        PointerMoveEvent(
          pointer: 90,
          position: const Offset(4, 0),
          delta: const Offset(4, 0),
          timeStamp: Duration(milliseconds: dragMillis + 10),
        ),
      );
      host.dispatch(
        PointerUpEvent(
          pointer: 90,
          position: const Offset(4, 0),
          timeStamp: Duration(milliseconds: dragMillis + 20),
        ),
      );
      host.tap(
        pointer: 99,
        downTime: Duration(milliseconds: dragMillis + 50),
        upTime: Duration(milliseconds: dragMillis + 60),
      );

      expect(trace.where((phase) => phase == 'tap'), hasLength(tapsBeforeDrag + 1));
      expect(trace.where((phase) => phase == 'tapCancel'), hasLength(1));
      expect(trace.where((phase) => phase == 'dragStart'), hasLength(1));
      expect(trace.where((phase) => phase == 'dragEnd'), hasLength(1));
      if (tapsBeforeDrag == 1) {
        expect(trace.where((phase) => phase == 'doubleTapDown'), hasLength(1));
        expect(trace, isNot(contains('doubleTap')));
      } else {
        expect(trace.where((phase) => phase == 'doubleTap'), hasLength(1));
        expect(trace.where((phase) => phase == 'tripleTapDown'), hasLength(1));
        expect(trace, isNot(contains('tripleTap')));
      }
      await tester.pump(const Duration(milliseconds: 400));
    }
  });
}
