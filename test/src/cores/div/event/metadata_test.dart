import 'package:base_ui/base_ui.dart' show ElEvent, ElEventConfig, ElTapEventDetails, ElStyle, ElView;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import 'package:base_ui/src/cores/div/event/event.dart' show GestureDetailsAccess;
import 'package:base_ui/src/cores/div/event/dispatcher.dart';

import '../support/dispatcher_test_host.dart';

void main() {
  for (final deferred in [false, true]) {
    testWidgets('滚动竞技场结束后点击仍保留按下来源 ignoreDoubleTapDelay=${!deferred}', (tester) async {
      ElTapEventDetails? tapped;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            children: [
              ElView(
                key: ValueKey('点击目标'),
                event: ElEvent(
                  config: ElEventConfig(ignoreDoubleTapDelay: !deferred),
                  onDoubleTap: deferred ? (_) {} : null,
                  onTap: (event) => tapped = event,
                ),
                style: ElStyle(height: 80),
              ),
              SizedBox(height: 1200),
            ],
          ),
        ),
      );
      const point = Offset(120, 30);
      const drift = Offset(5, 3);
      final gesture = await tester.startGesture(point);
      await tester.pump(Duration(milliseconds: 120));
      await gesture.moveBy(drift);
      await gesture.up();
      await tester.pumpAndSettle();
      if (deferred) {
        expect(tapped, isNull);
        await tester.pump(Duration(seconds: 1));
      }
      expect(tapped, isNotNull);
      expect(tapped!.eagerDown, isA<PointerDownEvent>());
      expect(tapped!.eagerDown!.position, point);
      expect(tapped!.pointerEvent, isA<PointerUpEvent>());
      expect(tapped!.globalPosition, point + drift);
    });
  }

  testWidgets('设备移除时原始取消保留指针身份，点击取消保留实际输入', (_) async {
    final host = DispatcherTestHost.chain();
    addTearDown(host.dispose);
    final cancellations = <PointerCancelEvent>[];
    final taps = <PointerEvent?>[];
    host.leafDispatcher.event = ElEvent(onPointerCancel: cancellations.add, onTapDown: (_) {}, onTapCancel: taps.add);
    host.dispatch(PointerDownEvent(pointer: 19, device: 8, kind: .mouse));
    final removed = PointerRemovedEvent(
      pointer: 19,
      device: 8,
      kind: .mouse,
      position: Offset(13, 27),
      timeStamp: Duration(milliseconds: 30),
    );
    host.dispatch(removed);

    final cancel = cancellations.single;
    expect(cancel.pointer, removed.pointer);
    expect(cancel.device, removed.device);
    expect(cancel.kind, removed.kind);
    expect(cancel.position, removed.position);
    expect(cancel.timeStamp, removed.timeStamp);
    expect(taps.single, same(removed));
  });

  testWidgets('tapDown tapUp and immediate tap preserve original pointer events and buttons', (tester) async {
    final box = _attachedBox();

    final originalEvents = <String, Object?>{};
    final buttons = <String, int>{};
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onTapDown: (event) {
          originalEvents['tapDown'] = event.originalEvent;
          buttons['tapDown'] = event.buttons;
        },
        onTapUp: (event) {
          originalEvents['tapUp'] = event.originalEvent;
          buttons['tapUp'] = event.buttons;
        },
        onTap: (event) {
          originalEvents['tap'] = event.originalEvent;
          buttons['tap'] = event.buttons;
        },
      );
    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset(20, 20), buttons: kPrimaryButton),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset(20, 20), buttons: kPrimaryButton),
      entry,
    );
    dispatcher.dispose();

    expect(originalEvents['tapDown'], isA<PointerDownEvent>());
    expect(originalEvents['tapUp'], isA<PointerUpEvent>());
    expect(originalEvents['tap'], isA<PointerUpEvent>());
    expect(buttons['tapDown'], kPrimaryButton);
    expect(buttons['tapUp'], kPrimaryButton);
    expect(buttons['tap'], kPrimaryButton);
  });

  testWidgets('primary tap candidate cancels when mouse buttons change before up', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    Object? cancelOriginalEvent;
    int? cancelButtons;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onTapDown: (_) => phases.add('tapDown'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
        onTapCancel: (event) {
          phases.add('tapCancel');
          cancelOriginalEvent = event;
          cancelButtons = event?.buttons;
        },
      );
    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(
        pointer: 11,
        kind: PointerDeviceKind.mouse,
        position: Offset(20, 20),
        buttons: kPrimaryButton,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 11,
        kind: PointerDeviceKind.mouse,
        position: Offset(20, 20),
        delta: Offset.zero,
        buttons: 0,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 11, kind: PointerDeviceKind.mouse, position: Offset(20, 20), buttons: 0),
      entry,
    );
    dispatcher.dispose();

    expect(phases, ['tapDown', 'tapCancel', 'tapUp']);
    expect(cancelOriginalEvent, isA<PointerMoveEvent>());
    expect(cancelButtons, 0);
  });

  testWidgets('removing event during active tap dispatches cancel to old event', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(onTapDown: (_) => phases.add('tapDown'), onTapCancel: (_) => phases.add('tapCancel'));
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.event = null;

    expect(phases, ['tapDown', 'tapCancel']);
    expect(dispatcher.isTapPressed, isFalse);
    expect(dispatcher.activePointerCount, 0);

    dispatcher.dispose();
  });

  testWidgets('disposing dispatcher during active tap dispatches cancel', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(onTapDown: (_) => phases.add('tapDown'), onTapCancel: (_) => phases.add('tapCancel'));
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispose();

    expect(phases, ['tapDown', 'tapCancel']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('removing event during active pointerPanZoom dispatches terminal end', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onPointerPanZoomStart: (_) => phases.add('pointerPanZoomStart'),
        onPointerPanZoomEnd: (_) => phases.add('pointerPanZoomEnd'),
      );
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.dispatchTestPointer(const PointerPanZoomStartEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.event = null;
    dispatcher.dispose();

    expect(phases, ['pointerPanZoomStart', 'pointerPanZoomEnd']);
  });

  testWidgets('raw pointerCount 按祖先目标报告 1→2→1→0 且排除并存 panZoom', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final trace = <String>[];

    host.rootDispatcher.event = ElEvent(
      onPointerDown: (event) => trace.add('pointerDown:${event.pointerCount}'),
      onPointerMove: (event) => trace.add('pointerMove:${event.pointerCount}'),
      onPointerUp: (event) => trace.add('pointerUp:${event.pointerCount}'),
      onPointerPanZoomStart: (_) {},
      onPointerPanZoomEnd: (_) {},
    );
    host.leafDispatcher.event = ElEvent(onPointerDown: (_) {});

    host.dispatch(const PointerDownEvent(pointer: 41, kind: PointerDeviceKind.touch, position: Offset(20, 20)));
    host.dispatch(const PointerPanZoomStartEvent(pointer: 90, position: Offset(20, 20)));
    host.dispatch(const PointerDownEvent(pointer: 42, kind: PointerDeviceKind.touch, position: Offset(30, 20)));
    host.dispatch(
      const PointerMoveEvent(pointer: 41, kind: PointerDeviceKind.touch, position: Offset(24, 20), delta: Offset(4, 0)),
    );
    host.dispatch(const PointerUpEvent(pointer: 41, kind: PointerDeviceKind.touch, position: Offset(24, 20)));
    host.dispatch(const PointerUpEvent(pointer: 42, kind: PointerDeviceKind.touch, position: Offset(30, 20)));
    host.dispatch(const PointerPanZoomEndEvent(pointer: 90, position: Offset(20, 20)));

    expect(trace, <String>['pointerDown:1', 'pointerDown:2', 'pointerMove:2', 'pointerUp:1', 'pointerUp:0']);
  });

  testWidgets('owner 在 raw pointerUp 内移除后祖先同次终态 pointerCount 为零', (_) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final ancestorCounts = <int>[];

    host.rootDispatcher.event = ElEvent(
      onPointerDown: (_) {},
      onPointerUp: (event) => ancestorCounts.add(event.pointerCount),
    );
    host.leafDispatcher.event = ElEvent(onPointerDown: (_) {}, onPointerUp: (_) => host.leafDispatcher.event = null);

    host.dispatch(const PointerDownEvent(pointer: 44, position: Offset(20, 20)));
    host.dispatch(const PointerUpEvent(pointer: 44, position: Offset(20, 20)));

    expect(ancestorCounts, <int>[0]);
  });

  testWidgets('accepted scale emits tap cancel before scaleStart', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onTapDown: (_) => phases.add('tapDown'),
        onTapCancel: (_) => phases.add('tapCancel'),
        onScaleStart: (_) => phases.add('scaleStart'),
      );
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    DispatcherScaleGesture.start(
      dispatcher,
      entry,
      existingDown: const PointerDownEvent(pointer: 1, position: Offset(20, 20)),
    );
    dispatcher.dispose();

    expect(phases, ['tapDown', 'tapCancel', 'scaleStart']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('non-primary pointer up does not cancel active primary tap', (tester) async {
    final box = _attachedBox();

    final activeChanges = <bool>[];
    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..onTapChanged = activeChanges.add
      ..event = ElEvent(
        onTapDown: (_) => phases.add('tapDown'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
      );
    addTearDown(dispatcher.dispose);
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 2, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(activeChanges, <bool>[true]);
    await tester.pump(Duration(milliseconds: 100));
    expect(activeChanges, <bool>[true, false]);
    expect(phases, ['tapDown', 'tapUp', 'tap']);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('non-primary pointer cancel does not cancel active primary tap', (tester) async {
    final box = _attachedBox();

    final activeChanges = <bool>[];
    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..onTapChanged = activeChanges.add
      ..event = ElEvent(
        onTapDown: (_) => phases.add('tapDown'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
        onTapCancel: (_) => phases.add('tapCancel'),
      );
    addTearDown(dispatcher.dispose);
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerCancelEvent(pointer: 2, position: Offset(20, 20)), entry);
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(activeChanges, <bool>[true]);
    await tester.pump(Duration(milliseconds: 100));
    expect(activeChanges, <bool>[true, false]);
    expect(phases, ['tapDown', 'tapUp', 'tap']);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('setting equal event object preserves active primary tap', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onTapDown: (_) => phases.add('tapDown'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
      );
    addTearDown(dispatcher.dispose);
    final entry = BoxHitTestEntry(box, Offset.zero);
    final replacement = ElEvent(
      onTapDown: (_) => phases.add('tapDown'),
      onTapUp: (_) => phases.add('tapUp'),
      onTap: (_) => phases.add('tap'),
    );

    expect(identical(dispatcher.event, replacement), isFalse);
    expect(dispatcher.event, replacement);

    dispatcher.dispatchTestPointer(const PointerDownEvent(pointer: 1, position: Offset(20, 20)), entry);
    dispatcher.event = replacement;
    expect(dispatcher.event, same(replacement));
    dispatcher.dispatchTestPointer(const PointerUpEvent(pointer: 1, position: Offset(20, 20)), entry);

    expect(phases, ['tapDown', 'tapUp', 'tap']);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('setting equal event object preserves pending deferred tap', (tester) async {
    final box = _attachedBox();

    var taps = 0;
    void tap(ElTapEventDetails event) => taps++;
    void doubleTap(ElTapEventDetails event) {}
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(ignoreDoubleTapDelay: false, doubleTapInterval: Duration(milliseconds: 20)),

        onTap: tap,
        onDoubleTap: doubleTap,
      );
    addTearDown(dispatcher.dispose);
    final entry = BoxHitTestEntry(box, Offset.zero);
    final replacement = ElEvent(
      config: ElEventConfig(ignoreDoubleTapDelay: false, doubleTapInterval: Duration(milliseconds: 20)),

      onTap: tap,
      onDoubleTap: doubleTap,
    );

    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset(20, 20), timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset(20, 20), timeStamp: Duration(milliseconds: 1)),
      entry,
    );
    dispatcher.event = replacement;

    expect(dispatcher.event, same(replacement));
    expect(taps, 0);

    await tester.pump(const Duration(milliseconds: 25));

    expect(taps, 1);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('forward and back tap callbacks preserve side button metadata', (tester) async {
    final box = _attachedBox();

    final originalEvents = <String, Object?>{};
    final buttons = <String, int>{};
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onForwardTapDown: (event) {
          originalEvents['forwardTapDown'] = event.originalEvent;
          buttons['forwardTapDown'] = event.buttons;
        },
        onForwardTapUp: (event) {
          originalEvents['forwardTapUp'] = event.originalEvent;
          buttons['forwardTapUp'] = event.buttons;
        },
        onForwardTap: (event) {
          originalEvents['forwardTap'] = event.originalEvent;
          buttons['forwardTap'] = event.buttons;
        },
        onBackTapDown: (event) {
          originalEvents['backTapDown'] = event.originalEvent;
          buttons['backTapDown'] = event.buttons;
        },
        onBackTapUp: (event) {
          originalEvents['backTapUp'] = event.originalEvent;
          buttons['backTapUp'] = event.buttons;
        },
        onBackTap: (event) {
          originalEvents['backTap'] = event.originalEvent;
          buttons['backTap'] = event.buttons;
        },
      );
    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 5, position: Offset(20, 20), buttons: kForwardMouseButton),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 5, position: Offset(20, 20), buttons: kForwardMouseButton),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 6, position: Offset(30, 20), buttons: kBackMouseButton),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 6, position: Offset(30, 20), buttons: kBackMouseButton),
      entry,
    );
    dispatcher.dispose();

    expect(originalEvents['forwardTapDown'], isA<PointerDownEvent>());
    expect(originalEvents['forwardTapUp'], isA<PointerUpEvent>());
    expect(originalEvents['forwardTap'], isA<PointerUpEvent>());
    expect(originalEvents['backTapDown'], isA<PointerDownEvent>());
    expect(originalEvents['backTapUp'], isA<PointerUpEvent>());
    expect(originalEvents['backTap'], isA<PointerUpEvent>());
    expect(buttons['forwardTapDown'], kForwardMouseButton);
    expect(buttons['forwardTapUp'], kForwardMouseButton);
    expect(buttons['forwardTap'], kForwardMouseButton);
    expect(buttons['backTapDown'], kBackMouseButton);
    expect(buttons['backTapUp'], kBackMouseButton);
    expect(buttons['backTap'], kBackMouseButton);
  });

  testWidgets('secondary and tertiary tap callbacks preserve button metadata', (tester) async {
    final buttons = <String, int>{};
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ElView(
          style: const ElStyle(width: 100, height: 100),
          event: ElEvent(
            onSecondaryTapDown: (event) => buttons['secondaryTapDown'] = event.buttons,
            onSecondaryTapUp: (event) => buttons['secondaryTapUp'] = event.buttons,
            onSecondaryTap: (event) => buttons['secondaryTap'] = event.buttons,
            onTertiaryTapDown: (event) => buttons['tertiaryTapDown'] = event.buttons,
            onTertiaryTapUp: (event) => buttons['tertiaryTapUp'] = event.buttons,
            onTertiaryTap: (event) => buttons['tertiaryTap'] = event.buttons,
          ),
        ),
      ),
    );

    final secondary = TestPointer(40, PointerDeviceKind.mouse, 0, kSecondaryButton);
    await tester.sendEventToBinding(secondary.down(const Offset(20, 20)));
    await tester.sendEventToBinding(secondary.up());
    await tester.pump();

    final tertiary = TestPointer(41, PointerDeviceKind.mouse, 0, kTertiaryButton);
    await tester.sendEventToBinding(tertiary.down(const Offset(30, 20)));
    await tester.sendEventToBinding(tertiary.up());
    await tester.pump();

    expect(buttons['secondaryTapDown'], kSecondaryButton);
    expect(buttons['secondaryTapUp'], kSecondaryButton);
    expect(buttons['secondaryTap'], kSecondaryButton);
    expect(buttons['tertiaryTapDown'], kTertiaryButton);
    expect(buttons['tertiaryTapUp'], kTertiaryButton);
    expect(buttons['tertiaryTap'], kTertiaryButton);
  });

  testWidgets('side button taps only complete for matching pointer lifecycle', (tester) async {
    final box = _attachedBox();

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onForwardTapDown: (_) => phases.add('forwardTapDown'),
        onForwardTapUp: (_) => phases.add('forwardTapUp'),
        onForwardTap: (_) => phases.add('forwardTap'),
        onBackTapDown: (_) => phases.add('backTapDown'),
        onBackTapUp: (_) => phases.add('backTapUp'),
        onBackTap: (_) => phases.add('backTap'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 7, position: Offset(20, 20), buttons: kForwardMouseButton),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 8, position: Offset(20, 20), buttons: kPrimaryButton),
      entry,
    );

    expect(phases, ['forwardTapDown']);

    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 7, position: Offset(20, 20), buttons: kForwardMouseButton),
      entry,
    );

    expect(phases, ['forwardTapDown', 'forwardTapUp', 'forwardTap']);

    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 9, position: Offset(30, 20), buttons: kBackMouseButton),
      entry,
    );
    dispatcher.dispatchTestPointer(const PointerCancelEvent(pointer: 9, position: Offset(30, 20)), entry);
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 9, position: Offset(30, 20), buttons: kBackMouseButton),
      entry,
    );

    expect(phases, ['forwardTapDown', 'forwardTapUp', 'forwardTap', 'backTapDown']);
  });

  testWidgets('drag callbacks preserve original pointer events and buttons', (tester) async {
    final box = _attachedBox();

    final originalEvents = <String, Object?>{};
    final buttons = <String, int>{};
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (event) {
          originalEvents['dragStart'] = event.originalEvent;
          buttons['dragStart'] = event.buttons;
        },
        onDragUpdate: (event) {
          originalEvents['dragUpdate'] = event.originalEvent;
          buttons['dragUpdate'] = event.buttons;
        },
        onDragEnd: (event) {
          originalEvents['dragEnd'] = event.originalEvent;
          buttons['dragEnd'] = event.buttons;
        },
      );
    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 7, kind: PointerDeviceKind.mouse, position: Offset.zero, buttons: kPrimaryButton),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 7,
        kind: PointerDeviceKind.mouse,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        buttons: kPrimaryButton,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 7,
        kind: PointerDeviceKind.mouse,
        position: Offset(8, 0),
        delta: Offset(4, 0),
        buttons: kPrimaryButton,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 7, kind: PointerDeviceKind.mouse, position: Offset(8, 0), buttons: kPrimaryButton),
      entry,
    );
    dispatcher.dispose();

    expect(originalEvents['dragStart'], isA<PointerMoveEvent>());
    expect(originalEvents['dragUpdate'], isA<PointerMoveEvent>());
    expect(originalEvents['dragEnd'], isA<PointerUpEvent>());
    expect(buttons['dragStart'], kPrimaryButton);
    expect(buttons['dragUpdate'], kPrimaryButton);
    expect(buttons['dragEnd'], kPrimaryButton);
  });

  testWidgets('doubleTap and tripleTap preserve triggering down metadata', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    ElTapEventDetails? doubleTap;
    ElTapEventDetails? tripleTap;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(onDoubleTap: (event) => doubleTap = event, onTripleTap: (event) => tripleTap = event);
    addTearDown(dispatcher.dispose);

    const firstDown = PointerDownEvent(
      pointer: 31,
      kind: PointerDeviceKind.mouse,
      position: Offset(20, 20),
      buttons: kPrimaryButton,
    );
    const firstUp = PointerUpEvent(
      pointer: 31,
      kind: PointerDeviceKind.mouse,
      position: Offset(20, 20),
      buttons: kPrimaryButton,
    );
    const secondDown = PointerDownEvent(
      pointer: 32,
      kind: PointerDeviceKind.mouse,
      position: Offset(20, 20),
      buttons: kPrimaryButton,
    );
    const secondUp = PointerUpEvent(
      pointer: 32,
      kind: PointerDeviceKind.mouse,
      position: Offset(20, 20),
      buttons: kPrimaryButton,
    );
    const thirdDown = PointerDownEvent(
      pointer: 33,
      kind: PointerDeviceKind.mouse,
      position: Offset(20, 20),
      buttons: kPrimaryButton,
    );
    const thirdUp = PointerUpEvent(
      pointer: 33,
      kind: PointerDeviceKind.mouse,
      position: Offset(20, 20),
      buttons: kPrimaryButton,
    );

    dispatcher.dispatchTestPointer(firstDown, entry);
    dispatcher.dispatchTestPointer(firstUp, entry);
    dispatcher.dispatchTestPointer(secondDown, entry);
    dispatcher.dispatchTestPointer(secondUp, entry);
    dispatcher.dispatchTestPointer(thirdDown, entry);
    dispatcher.dispatchTestPointer(thirdUp, entry);

    expect(doubleTap, isNotNull);
    expect(doubleTap!.originalEvent, same(secondDown));
    expect(doubleTap!.buttons, kPrimaryButton);
    expect(doubleTap!.tapCount, 2);
    expect(tripleTap, isNotNull);
    expect(tripleTap!.originalEvent, same(thirdDown));
    expect(tripleTap!.buttons, kPrimaryButton);
    expect(tripleTap!.tapCount, 3);
  });

  testWidgets('expired custom double tap window does not suppress deferred taps', (tester) async {
    final box = _attachedBox();
    final entry = BoxHitTestEntry(box, Offset.zero);

    var taps = 0;
    var doubles = 0;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(doubleTapInterval: Duration(milliseconds: 20), ignoreDoubleTapDelay: false),

        onTap: (_) => taps++,
        onDoubleTap: (_) => doubles++,
      );

    _sendPrimaryTap(dispatcher, entry, pointer: 21);
    await tester.pump(const Duration(milliseconds: 50));
    _sendPrimaryTap(dispatcher, entry, pointer: 22);
    await tester.pump(const Duration(milliseconds: 25));
    dispatcher.dispose();

    expect(doubles, 0);
    expect(taps, 2);
  });

  testWidgets('direct pointerMove localDelta resolves per hit-test target', (tester) async {
    final pair = _attachedPair();

    Offset? childLocalDelta;
    Offset? childRemainingLocalDelta;
    Offset? parentLocalDelta;
    Offset? parentRemainingLocalDelta;
    final childDispatcher = EventDispatcher(pair.child)
      ..localPositionResolver = (target, globalPosition, callback) {
        if (identical(target, pair.child)) return globalPosition / 2.0;
        if (identical(target, pair.parent)) return globalPosition;
        return target.globalToLocal(globalPosition);
      }
      ..event = ElEvent(
        onPointerMove: (event) {
          childLocalDelta = event.localDelta;
          event.consumeDelta(const Offset(4, 0));
          childRemainingLocalDelta = event.remainingLocalDelta;
        },
      );
    final parentDispatcher = EventDispatcher(pair.parent)
      ..event = ElEvent(
        onPointerMove: (event) {
          parentLocalDelta = event.localDelta;
          parentRemainingLocalDelta = event.remainingLocalDelta;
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
    );
    parentDispatcher.dispatchTestPointer(
      const PointerMoveEvent(pointer: 42, position: Offset(20, 20), delta: Offset(10, 0)),
      BoxHitTestEntry(pair.parent, Offset.zero),
    );

    expect(childLocalDelta, const Offset(5, 0));
    expect(childRemainingLocalDelta, const Offset(3, 0));
    expect(parentLocalDelta, const Offset(10, 0));
    expect(parentRemainingLocalDelta, const Offset(10, 0), reason: 'pointerMove is no longer a bubbling phase');
  });

  testWidgets('state-only child dispatcher does not suppress parent pointer and tap events', (tester) async {
    final pair = _attachedPair();
    final parentEntry = BoxHitTestEntry(pair.parent, Offset.zero);
    final childEntry = BoxHitTestEntry(pair.child, Offset.zero);

    var childActive = false;
    final childDispatcher = EventDispatcher(pair.child)..onTapChanged = (active) => childActive = active;
    final parentPhases = <String>[];
    final parentDispatcher = EventDispatcher(pair.parent)
      ..event = ElEvent(
        onPointerDown: (_) => parentPhases.add('pointerDown'),
        onPointerUp: (_) => parentPhases.add('pointerUp'),
        onTap: (_) => parentPhases.add('tap'),
      );
    addTearDown(childDispatcher.dispose);
    addTearDown(parentDispatcher.dispose);

    const down = PointerDownEvent(pointer: 31, position: Offset(20, 20), buttons: kPrimaryButton);
    const up = PointerUpEvent(pointer: 31, position: Offset(20, 20), buttons: kPrimaryButton);
    childDispatcher.dispatchTestPointer(down, childEntry);
    parentDispatcher.dispatchTestPointer(down, parentEntry);

    expect(childActive, isTrue);
    expect(parentPhases, ['pointerDown']);

    childDispatcher.dispatchTestPointer(up, childEntry);
    parentDispatcher.dispatchTestPointer(up, parentEntry);

    expect(childActive, isTrue);
    await tester.pump(Duration(milliseconds: 100));
    expect(childActive, isFalse);
    expect(parentPhases, ['pointerDown', 'pointerUp', 'tap']);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });
}

void _sendPrimaryTap(EventDispatcher dispatcher, BoxHitTestEntry entry, {required int pointer}) {
  dispatcher.dispatchTestPointer(PointerDownEvent(pointer: pointer, position: const Offset(20, 20)), entry);
  dispatcher.dispatchTestPointer(PointerUpEvent(pointer: pointer, position: const Offset(20, 20)), entry);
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
