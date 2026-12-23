import 'package:base_ui/base_ui.dart' show ElEvent, ElEventConfig;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;
import 'package:base_ui/src/cores/div/event/dispatcher.dart' show EventDispatcher;

import '../support/dispatcher_test_host.dart';

void main() {
  testWidgets('accepted drag cancels tap and long-press candidates even below tap cancel distance', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    var taps = 0;
    var longPresses = 0;
    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(tapCancelDistance: 30, dragStartDistance: 3),

        onTap: (_) => taps++,
        onLongPress: (_) => longPresses++,
        onDragStart: (event) {
          phases.add('dragStart');
          event.eagerGesture(cancelSelfTap: true);
        },
        onDragUpdate: (_) => phases.add('dragUpdate'),
        onDragEnd: (_) => phases.add('dragEnd'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(4, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 16)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(8, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(position: Offset(8, 0), timeStamp: Duration(milliseconds: 48)),
      entry,
    );

    expect(phases, ['dragStart', 'dragUpdate', 'dragEnd']);
    expect(taps, 0);
    expect(longPresses, 0);
  });

  testWidgets('accepted drag emits tap cancel and clears active immediately', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final phases = <String>[];
    final activeStates = <bool>[];
    final dispatcher = EventDispatcher(box)
      ..onTapChanged = activeStates.add
      ..event = ElEvent(
        config: ElEventConfig(tapCancelDistance: 80, dragStartDistance: 3),

        onTapDown: (_) => phases.add('tapDown'),
        onTapCancel: (_) => phases.add('tapCancel'),
        onDragStart: (event) {
          phases.add('dragStart');
          event.eagerGesture(cancelSelfTap: true);
        },
        onDragEnd: (_) => phases.add('dragEnd'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(
        pointer: 1,
        position: Offset.zero,
        kind: PointerDeviceKind.touch,
        timeStamp: Duration.zero,
      ),
      entry,
    );
    expect(dispatcher.isTapPressed, isTrue);
    await tester.pump(Duration(milliseconds: 100));
    expect(dispatcher.isTapPressed, isTrue);

    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );

    expect(dispatcher.isTapPressed, isFalse);
    expect(activeStates, <bool>[true, false]);

    dispatcher.dispatchTestPointer(
      const PointerUpEvent(
        pointer: 1,
        position: Offset(4, 0),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );

    expect(phases, ['tapDown', 'dragStart', 'tapCancel', 'dragEnd']);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('additional primary pointer during active drag does not rebuild tap candidates', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    var tapDowns = 0;
    var tapUps = 0;
    var taps = 0;
    var longPresses = 0;
    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(tapCancelDistance: 30, longPressDelay: Duration(milliseconds: 20), dragStartDistance: 3),

        onTapDown: (_) => tapDowns++,
        onTapUp: (_) => tapUps++,
        onTap: (_) => taps++,
        onLongPress: (_) => longPresses++,
        onDragStart: (event) {
          phases.add('dragStart');
          event.eagerGesture(cancelSelfTap: true);
        },
        onDragUpdate: (_) => phases.add('dragUpdate'),
        onDragEnd: (_) => phases.add('dragEnd'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 20)),
      entry,
    );
    await tester.pump(const Duration(milliseconds: 40));
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 60)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(8, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 76),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset(8, 0), timeStamp: Duration(milliseconds: 90)),
      entry,
    );

    expect(phases, ['dragStart', 'dragUpdate', 'dragEnd']);
    expect(tapDowns, 1);
    expect(tapUps, 1, reason: '第一指仍由 winner 持有，取消最终 tap 不影响它的 tapUp');
    expect(taps, 0);
    expect(longPresses, 0);
  });

  testWidgets('dragStart is a pure lifecycle signal — delta / remaining / dragOffset all zero', (tester) async {
    // 契约：dragStart 帧只承载"拖拽已越阈"这一信号，delta / remainingDelta /
    // dragOffset 一律归零；下一个 dragUpdate 帧才带来 frame delta 与
    // 累计 dragOffset（零基台账，dragOffset ≡ 已派发 delta 累计）。对齐
    // Flutter DragStartBehavior.start 的"down→accept 位移丢弃、首帧从 0
    // 跟手"契约，避免真机首帧合并事件把 30+px 一次性挤到消费者——delta 流
    // 与 dragOffset 流两个通道都不得漏出激活前段。
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    Offset? startDelta;
    Offset? startRemainingDelta;
    Offset? startRemainingLocalDelta;
    Offset? startOffset;
    Offset? updateDelta;
    Offset? updateOffset;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 10),
        onVerticalDragStart: (event) {
          startDelta = event.delta;
          startRemainingDelta = event.remainingDelta;
          startRemainingLocalDelta = event.remainingLocalDelta;
          startOffset = event.dragOffset;
        },
        onVerticalDragUpdate: (event) {
          updateDelta ??= event.delta;
          updateOffset ??= event.dragOffset;
        },
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 12),
        delta: Offset(4, 12),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );

    expect(startDelta, Offset.zero);
    expect(startRemainingDelta, Offset.zero);
    expect(startRemainingLocalDelta, Offset.zero);
    expect(startOffset, Offset.zero);

    // 首个 dragUpdate 帧：正常携带 frame delta 与累计 dragOffset（首帧
    // accept 的 12px 按零基契约不进账）。
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 20),
        delta: Offset(0, 8),
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );
    expect(updateDelta, const Offset(0, 8));
    expect(updateOffset, const Offset(0, 8));
  });

  testWidgets('default free drag uses pan slop while axis drag keeps hit slop', (tester) async {
    final freePipelineOwner = PipelineOwner();
    final freeBox = _EventTestBox();
    freePipelineOwner.rootNode = freeBox;

    var freeStarts = 0;
    Offset? freeStartDelta;
    Offset? freeStartOffset;
    final freeDispatcher = EventDispatcher(freeBox)
      ..event = ElEvent(
        onDragStart: (event) {
          freeStarts++;
          freeStartDelta = event.delta;
          freeStartOffset = event.dragOffset;
        },
      );
    addTearDown(freeDispatcher.dispose);

    final freeEntry = BoxHitTestEntry(freeBox, Offset.zero);
    freeDispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      freeEntry,
    );
    freeDispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(30, 0),
        delta: Offset(30, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      freeEntry,
    );

    expect(freeStarts, 0);

    freeDispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(40, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 32),
      ),
      freeEntry,
    );

    expect(freeStarts, 1);
    // dragStart 纯生命周期信号：delta / dragOffset 一律归零，无论触发 slop 之
    // 前累积了多少位移（判定 slop 已越过靠 freeStarts 从 0→1 的跳变即可证）。
    expect(freeStartDelta, Offset.zero);
    expect(freeStartOffset, Offset.zero);

    final axisPipelineOwner = PipelineOwner();
    final axisBox = _EventTestBox();
    axisPipelineOwner.rootNode = axisBox;

    var axisStarts = 0;
    Offset? axisStartDelta;
    final axisDispatcher = EventDispatcher(axisBox)
      ..event = ElEvent(
        onVerticalDragStart: (event) {
          axisStarts++;
          axisStartDelta = event.delta;
        },
      );
    addTearDown(axisDispatcher.dispose);

    final axisEntry = BoxHitTestEntry(axisBox, Offset.zero);
    axisDispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset.zero, timeStamp: Duration.zero),
      axisEntry,
    );
    axisDispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(0, 20),
        delta: Offset(0, 20),
        timeStamp: Duration(milliseconds: 16),
      ),
      axisEntry,
    );

    expect(axisStarts, 1);
    // dragStart 种子归零：axis 拖拽同样只是"越阈信号"，无 overslop delta。
    expect(axisStartDelta, Offset.zero);
  });

  testWidgets('up position contributes to dragEnd dragOffset and original event', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    Offset? endOffset;
    Object? originalEvent;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) {},
        onDragEnd: (event) {
          endOffset = event.dragOffset;
          originalEvent = event.originalEvent;
        },
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(4, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 16)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(position: Offset(8, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );

    // 零基台账：accept 段 4px 不进账，up 段 4px 计入 dragEnd。
    expect(endOffset, const Offset(4, 0));
    expect(originalEvent, isA<PointerUpEvent>());
  });

  testWidgets('replacing event during active drag keeps the gesture alive for the new event', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final oldPhases = <String>[];
    final newPhases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(tapCancelDistance: 30, dragStartDistance: 3),

        onDragStart: (event) {
          oldPhases.add('dragStart');
          event.eagerGesture(cancelSelfTap: true);
        },
        onDragUpdate: (_) => oldPhases.add('dragUpdate'),
        onDragCancel: (_) => oldPhases.add('dragCancel'),
        onTap: (_) => oldPhases.add('tap'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(4, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 16)),
      entry,
    );

    dispatcher.event = ElEvent(
      onDragEnd: (_) => newPhases.add('dragEnd'),
      onDragCancel: (_) => newPhases.add('dragCancel'),
      onTap: (_) => newPhases.add('tap'),
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(position: Offset(4, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );

    expect(oldPhases, ['dragStart']);
    expect(newPhases, ['dragEnd']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('replacing equivalent drag event during active drag keeps the gesture alive', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final oldPhases = <String>[];
    final newPhases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => oldPhases.add('dragStart'),
        onDragUpdate: (_) => oldPhases.add('dragUpdate'),
        onDragCancel: (_) => oldPhases.add('dragCancel'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(4, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 16)),
      entry,
    );

    dispatcher.event = ElEvent(
      config: ElEventConfig(dragStartDistance: 3),
      onDragStart: (_) => newPhases.add('dragStart'),
      onDragUpdate: (_) => newPhases.add('dragUpdate'),
      onDragEnd: (_) => newPhases.add('dragEnd'),
      onDragCancel: (_) => newPhases.add('dragCancel'),
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(8, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(position: Offset(8, 0), timeStamp: Duration(milliseconds: 48)),
      entry,
    );

    expect(oldPhases, ['dragStart']);
    expect(newPhases, ['dragUpdate', 'dragEnd']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('replacing equivalent drag event during pending touch drag keeps the gesture alive', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final phases = <String>[];
    ElEvent replacementEvent(String prefix) {
      return ElEvent(
        config: ElEventConfig(dragStartDistance: 12),
        onDragStart: (event) => phases.add('$prefix:dragStart:${event.dragOffset.dy}'),
        onDragUpdate: (event) => phases.add('$prefix:dragUpdate:${event.dragOffset.dy}'),
        onDragEnd: (_) => phases.add('$prefix:dragEnd'),
        onDragCancel: (_) => phases.add('$prefix:dragCancel'),
      );
    }

    final dispatcher = EventDispatcher(box)..event = replacementEvent('old');
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(
        pointer: 1,
        position: Offset.zero,
        kind: PointerDeviceKind.touch,
        timeStamp: Duration.zero,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(0, -8),
        delta: Offset(0, -8),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );

    dispatcher.event = replacementEvent('new');
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(0, -24),
        delta: Offset(0, -16),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(
        pointer: 1,
        position: Offset(0, -24),
        kind: PointerDeviceKind.touch,
        timeStamp: Duration(milliseconds: 48),
      ),
      entry,
    );

    // dragStart 纯生命周期信号 → dragOffset 归零；deferred 补发路径同样归零。
    expect(phases, <String>['new:dragStart:0.0', 'new:dragEnd']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('replacing equivalent drag event during dragEnd keeps future touch drags alive', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    late final EventDispatcher dispatcher;
    final phases = <String>[];
    ElEvent replacementEvent() {
      return ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => phases.add('new:dragStart'),
        onDragUpdate: (_) => phases.add('new:dragUpdate'),
        onDragEnd: (_) => phases.add('new:dragEnd'),
        onDragCancel: (_) => phases.add('new:dragCancel'),
      );
    }

    dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => phases.add('old:dragStart'),
        onDragUpdate: (_) => phases.add('old:dragUpdate'),
        onDragEnd: (event) {
          phases.add('old:dragEnd');
          dispatcher.event = replacementEvent();
        },
        onDragCancel: (_) => phases.add('old:dragCancel'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset(4, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );

    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset.zero, timeStamp: Duration(milliseconds: 48)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(5, 0),
        delta: Offset(5, 0),
        timeStamp: Duration(milliseconds: 64),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 2, position: Offset(5, 0), timeStamp: Duration(milliseconds: 80)),
      entry,
    );

    expect(phases, <String>['old:dragStart', 'old:dragEnd', 'new:dragStart', 'new:dragEnd']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('dragEnd handler removing event does not emit dragCancel', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    late final EventDispatcher dispatcher;
    final phases = <String>[];
    dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => phases.add('dragStart'),
        onDragEnd: (event) {
          phases.add('dragEnd');
          dispatcher.event = null;
        },
        onDragCancel: (_) => phases.add('dragCancel'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset(4, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );

    expect(phases, ['dragStart', 'dragEnd']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('dragCancel handler replacing event is not reentrant', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    late final EventDispatcher dispatcher;
    final phases = <String>[];
    dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => phases.add('old:dragStart'),
        onDragCancel: (event) {
          phases.add('old:dragCancel');
          dispatcher.event = ElEvent(onDragCancel: (_) => phases.add('new:dragCancel'));
        },
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerCancelEvent(pointer: 1, position: Offset(4, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );

    expect(phases, <String>['old:dragStart', 'old:dragCancel']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('replacing event during pointerDown does not retarget the same tap to new event', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    late final EventDispatcher dispatcher;
    final phases = <String>[];
    ElEvent replacementEvent() {
      return ElEvent(
        onTapDown: (_) => phases.add('new:tapDown'),
        onTapUp: (_) => phases.add('new:tapUp'),
        onTap: (_) => phases.add('new:tap'),
      );
    }

    dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onPointerDown: (event) {
          phases.add('old:pointerDown');
          dispatcher.event = replacementEvent();
        },
        onTapDown: (_) => phases.add('old:tapDown'),
        onTapUp: (_) => phases.add('old:tapUp'),
        onTap: (_) => phases.add('old:tap'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 1, position: Offset.zero, timeStamp: Duration(milliseconds: 16)),
      entry,
    );

    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(10, 0), timeStamp: Duration(milliseconds: 32)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 2, position: Offset(10, 0), timeStamp: Duration(milliseconds: 48)),
      entry,
    );

    expect(phases, <String>['old:pointerDown', 'new:tapDown', 'new:tapUp', 'new:tap']);
    expect(dispatcher.isTapPressed, isTrue);
    await tester.pump(Duration(milliseconds: 100));
    expect(dispatcher.isTapPressed, isFalse);
    // 正常抬手可能保留视觉反馈，推进到反馈结束再退出用例。
    await tester.pump(Duration(milliseconds: 100));
  });

  testWidgets('removing event during pointerDown does not leave active state set', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    late final EventDispatcher dispatcher;
    final phases = <String>[];
    final activeChanges = <bool>[];
    dispatcher = EventDispatcher(box)
      ..onTapChanged = activeChanges.add
      ..event = ElEvent(
        onPointerDown: (event) {
          phases.add('pointerDown');
          dispatcher.event = null;
        },
        onTapDown: (_) => phases.add('tapDown'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );

    expect(dispatcher.event, isNull);
    expect(dispatcher.isTapPressed, isFalse);
    expect(phases, <String>['pointerDown']);
    expect(activeChanges, isEmpty);
  });

  testWidgets('replacing event during forward tap down does not retarget pointerDown to new event', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    late final EventDispatcher dispatcher;
    final phases = <String>[];
    ElEvent replacementEvent() {
      return ElEvent(
        onPointerDown: (_) => phases.add('new:pointerDown'),
        onForwardTapUp: (_) => phases.add('new:forwardTapUp'),
        onForwardTap: (_) => phases.add('new:forwardTap'),
      );
    }

    dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        onPointerDown: (_) => phases.add('old:pointerDown'),
        onForwardTapDown: (event) {
          phases.add('old:forwardTapDown');
          dispatcher.event = replacementEvent();
        },
        onForwardTapUp: (_) => phases.add('old:forwardTapUp'),
        onForwardTap: (_) => phases.add('old:forwardTap'),
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        buttons: kForwardMouseButton,
        position: Offset.zero,
        timeStamp: Duration.zero,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        position: Offset.zero,
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );

    // 分发顺序对称化：raw pointerDown 先于侧键语义 down（对齐 DOM
    // pointerdown -> 派生语义 的恒定顺序）。forwardTapDown handler 内的结构
    // 替换仍然保证本事件不再 retarget 到新配置（后续无任何 new:* fire）。
    expect(phases, <String>['old:pointerDown', 'old:forwardTapDown']);
    expect(dispatcher.isTapPressed, isFalse);
  });

  testWidgets('移除事件时以当前驱动指针的最后输入取消拖拽', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    PointerEvent? cancellation;
    Offset? lastOffset;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) {},
        onDragUpdate: (event) => lastOffset = event.dragOffset,
        onDragCancel: (event) => cancellation = event,
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 20)),
      entry,
    );
    await tester.pump();
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(110, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );

    dispatcher.event = null;

    expect(lastOffset, const Offset(10, 0));
    expect(cancellation, isA<PointerMoveEvent>());
    expect(cancellation!.pointer, 2);
    expect(cancellation!.position, const Offset(110, 0));
  });

  testWidgets('dispose during active drag dispatches dragCancel before deregistering', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final phases = <String>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) => phases.add('dragStart'),
        onDragCancel: (_) => phases.add('dragCancel'),
      );

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(position: Offset(4, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 16)),
      entry,
    );

    dispatcher.dispose();

    expect(phases, ['dragStart', 'dragCancel']);
    expect(EventDispatcher.of(box), isNull);
  });

  testWidgets('scale start cancels active drag and leaves no onTap state', (tester) async {
    {
      final pipelineOwner = PipelineOwner();
      final box = _EventTestBox();
      pipelineOwner.rootNode = box;

      final phases = <String>[];
      final dispatcher = EventDispatcher(box)
        ..event = ElEvent(
          config: ElEventConfig(dragStartDistance: 3),
          onDragStart: (_) => phases.add('dragStart'),
          onDragCancel: (_) => phases.add('dragCancel'),
          onDragEnd: (_) => phases.add('dragEnd'),
          onScaleStart: (_) => phases.add('scaleStart'),
        );
      addTearDown(dispatcher.dispose);

      final entry = BoxHitTestEntry(box, Offset.zero);
      dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
      dispatcher.dispatchTestPointer(
        const PointerMoveEvent(position: Offset(4, 0), delta: Offset(4, 0), timeStamp: Duration(milliseconds: 16)),
        entry,
      );

      final scale = DispatcherScaleGesture.start(dispatcher, entry);
      await tester.pump();
      scale.end();

      expect(phases, ['dragStart', 'dragCancel', 'scaleStart']);
      expect(dispatcher.isTapPressed, isFalse);
    }
  });

  testWidgets('scale start tap cancel replacing event does not leak new gesture phases', (tester) async {
    {
      final pipelineOwner = PipelineOwner();
      final box = _EventTestBox();
      pipelineOwner.rootNode = box;

      late final EventDispatcher dispatcher;
      final phases = <String>[];
      dispatcher = EventDispatcher(box)
        ..event = ElEvent(
          config: ElEventConfig(dragStartDistance: 1000),
          onTapCancel: (event) {
            phases.add('old:tapCancel');
            dispatcher.event = ElEvent(
              onDragCancel: (_) => phases.add('new:dragCancel'),
              onScaleStart: (_) => phases.add('new:scaleStart'),
            );
          },
          onDragStart: (_) => phases.add('old:dragStart'),
          onDragCancel: (_) => phases.add('old:dragCancel'),
          onScaleStart: (_) => phases.add('old:scaleStart'),
        );
      addTearDown(dispatcher.dispose);

      final entry = BoxHitTestEntry(box, Offset.zero);
      dispatcher.dispatchTestPointer(
        const PointerDownEvent(
          pointer: 1,
          kind: PointerDeviceKind.touch,
          position: Offset.zero,
          timeStamp: Duration.zero,
        ),
        entry,
      );

      DispatcherScaleGesture.start(
        dispatcher,
        entry,
        existingDown: const PointerDownEvent(pointer: 1, position: Offset.zero),
      );

      expect(phases, <String>['old:tapCancel']);
      expect(dispatcher.event, isNotNull);
    }
  });

  testWidgets('缩放接管时传递触发拖拽取消的第二指按下', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    PointerEvent? cancellation;
    Offset? lastOffset;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) {},
        onDragUpdate: (event) => lastOffset = event.dragOffset,
        onDragCancel: (event) => cancellation = event,
        onScaleStart: (_) {},
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(14, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 20),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 24)),
      entry,
    );
    await tester.pump();

    expect(lastOffset, const Offset(10, 0));
    expect(cancellation, isA<PointerDownEvent>());
    expect(cancellation!.pointer, 2);
    expect(cancellation!.position, const Offset(100, 0));
  });

  testWidgets('多指拖拽取消保留当前驱动指针的原始取消事件', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    PointerEvent? cancellation;
    Offset? lastOffset;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) {},
        onDragUpdate: (event) => lastOffset = event.dragOffset,
        onDragCancel: (event) => cancellation = event,
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 20)),
      entry,
    );
    await tester.pump();
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(110, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerCancelEvent(pointer: 1, position: Offset(4, 0), timeStamp: Duration(milliseconds: 40)),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerCancelEvent(pointer: 2, position: Offset(110, 0), timeStamp: Duration(milliseconds: 48)),
      entry,
    );

    expect(lastOffset, const Offset(10, 0));
    expect(cancellation, isA<PointerCancelEvent>());
    expect(cancellation!.pointer, 2);
    expect(cancellation!.position, const Offset(110, 0));
  });

  testWidgets('latest pointer drag strategy switches updates to newest finger', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final deltas = <Offset>[];
    final offsets = <Offset>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) {},
        onDragUpdate: (event) {
          deltas.add(event.delta);
          offsets.add(event.dragOffset);
        },
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 20)),
      entry,
    );
    await tester.pump();
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(40, 0),
        delta: Offset(36, 0),
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(110, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 48),
      ),
      entry,
    );

    expect(deltas, <Offset>[const Offset(10, 0)]);
    expect(offsets, <Offset>[const Offset(10, 0)]);
  });

  testWidgets('mouse drag cancels when buttons change mid-drag', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final phases = <String>[];
    final buttons = <int>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (event) {
          phases.add('dragStart');
          buttons.add(event.buttons);
        },
        onDragUpdate: (event) {
          phases.add('dragUpdate');
          buttons.add(event.buttons);
        },
        onDragCancel: (event) {
          phases.add('dragCancel');
          buttons.add(event.buttons);
        },
        onDragEnd: (event) {
          phases.add('dragEnd');
          buttons.add(event.buttons);
        },
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        position: Offset.zero,
        buttons: kPrimaryButton,
        timeStamp: Duration.zero,
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        buttons: kPrimaryButton,
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        position: Offset(8, 0),
        delta: Offset(4, 0),
        buttons: 0,
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        position: Offset(12, 0),
        delta: Offset(4, 0),
        buttons: 0,
        timeStamp: Duration(milliseconds: 48),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(
        pointer: 1,
        kind: PointerDeviceKind.mouse,
        position: Offset(12, 0),
        buttons: 0,
        timeStamp: Duration(milliseconds: 64),
      ),
      entry,
    );

    expect(phases, ['dragStart', 'dragCancel']);
    expect(buttons, <int>[kPrimaryButton, 0]);
  });

  testWidgets('latest pointer drag falls back to the newest accepted remaining pointer', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    final deltas = <Offset>[];
    final offsets = <Offset>[];
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(dragStartDistance: 3),
        onDragStart: (_) {},
        onDragUpdate: (event) {
          deltas.add(event.delta);
          offsets.add(event.dragOffset);
        },
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(4, 0),
        delta: Offset(4, 0),
        timeStamp: Duration(milliseconds: 8),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 2, position: Offset(100, 0), timeStamp: Duration(milliseconds: 12)),
      entry,
    );
    await tester.pump();
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(110, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 16),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerDownEvent(pointer: 3, position: Offset(200, 0), timeStamp: Duration(milliseconds: 20)),
      entry,
    );
    await tester.pump();
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 3,
        position: Offset(210, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 24),
      ),
      entry,
    );
    dispatcher.dispatchTestPointer(
      const PointerUpEvent(pointer: 3, position: Offset(210, 0), timeStamp: Duration(milliseconds: 28)),
      entry,
    );
    final updateCountAfterNewestLift = deltas.length;
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 2,
        position: Offset(120, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 32),
      ),
      entry,
    );
    expect(deltas.length, updateCountAfterNewestLift + 1);
    expect(deltas.last, const Offset(10, 0));

    final offsetBeforeFirstPointerMove = offsets.last;
    dispatcher.dispatchTestPointer(
      const PointerMoveEvent(
        pointer: 1,
        position: Offset(14, 0),
        delta: Offset(10, 0),
        timeStamp: Duration(milliseconds: 48),
      ),
      entry,
    );

    expect(deltas.length, updateCountAfterNewestLift + 1);
    expect(offsets.last, offsetBeforeFirstPointerMove);
  });

  testWidgets('latest touch drag falls back after newest pointer removed and keeps raw accounting', (tester) async {
    {
      final pipelineOwner = PipelineOwner();
      final box = _EventTestBox();
      pipelineOwner.rootNode = box;

      final phases = <String>[];
      final offsets = <Offset>[];
      final dispatcher = EventDispatcher(box)
        ..event = ElEvent(
          config: ElEventConfig(dragStartDistance: 3),
          onDragStart: (event) {
            phases.add('dragStart');
            offsets.add(event.dragOffset);
          },
          onDragUpdate: (event) {
            phases.add('dragUpdate');
            offsets.add(event.dragOffset);
          },
          onDragEnd: (event) {
            phases.add('dragEnd');
            offsets.add(event.dragOffset);
          },
          onDragCancel: (_) => phases.add('dragCancel'),
        );
      addTearDown(dispatcher.dispose);

      final entry = BoxHitTestEntry(box, Offset.zero);
      dispatcher.dispatchTestPointer(
        const PointerDownEvent(
          pointer: 1,
          kind: PointerDeviceKind.touch,
          position: Offset.zero,
          timeStamp: Duration.zero,
        ),
        entry,
      );
      dispatcher.dispatchTestPointer(
        const PointerMoveEvent(
          pointer: 1,
          kind: PointerDeviceKind.touch,
          position: Offset(4, 0),
          delta: Offset(4, 0),
          timeStamp: Duration(milliseconds: 16),
        ),
        entry,
      );
      dispatcher.dispatchTestPointer(
        const PointerDownEvent(
          pointer: 2,
          kind: PointerDeviceKind.touch,
          position: Offset(100, 0),
          timeStamp: Duration(milliseconds: 24),
        ),
        entry,
      );
      await tester.pump();
      dispatcher.dispatchTestPointer(
        const PointerMoveEvent(
          pointer: 2,
          kind: PointerDeviceKind.touch,
          position: Offset(112, 0),
          delta: Offset(12, 0),
          timeStamp: Duration(milliseconds: 40),
        ),
        entry,
      );

      expect(phases, ['dragStart', 'dragUpdate']);

      GestureBinding.instance.pointerRouter.route(
        const PointerRemovedEvent(
          pointer: 2,
          kind: PointerDeviceKind.touch,
          position: Offset(112, 0),
          timeStamp: Duration(milliseconds: 48),
        ),
      );

      expect(phases, ['dragStart', 'dragUpdate']);

      dispatcher.dispatchTestPointer(
        const PointerMoveEvent(
          pointer: 1,
          kind: PointerDeviceKind.touch,
          position: Offset(10, 0),
          delta: Offset(6, 0),
          timeStamp: Duration(milliseconds: 64),
        ),
        entry,
      );
      dispatcher.dispatchTestPointer(
        const PointerUpEvent(
          pointer: 1,
          kind: PointerDeviceKind.touch,
          position: Offset(10, 0),
          timeStamp: Duration(milliseconds: 80),
        ),
        entry,
      );

      expect(phases, ['dragStart', 'dragUpdate', 'dragUpdate', 'dragEnd']);
      expect(offsets.last, const Offset(18, 0));
    }
  });

  testWidgets('shape-equal replacement keeps pending long press and fires the new handler', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    var oldLongPresses = 0;
    var newLongPresses = 0;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
        onLongPress: (_) => oldLongPresses++,
      );
    addTearDown(dispatcher.dispose);

    final entry = BoxHitTestEntry(box, Offset.zero);
    dispatcher.dispatchTestPointer(const PointerDownEvent(position: Offset.zero, timeStamp: Duration.zero), entry);
    dispatcher.event = ElEvent(
      config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
      onLongPress: (_) => newLongPresses++,
    );

    await tester.pump(const Duration(milliseconds: 40));

    // shape 相等（同 delay、同回调空性）的替换是热替换：长按计时**保留**、
    // fire 新闭包。这正是"onTapDown 里 setState 触发 rebuild 后长按永远不
    // 触发"问题的修复。结构替换仍会丢弃 pending 长按（见
    // event_dispatch_reentrancy_test 的 rejects pending longPress 用例）。
    expect(oldLongPresses, 0);
    expect(newLongPresses, 1);
  });

  testWidgets('updating longPressDelay applies to the next pointer sequence', (tester) async {
    final pipelineOwner = PipelineOwner();
    final box = _EventTestBox();
    pipelineOwner.rootNode = box;

    var longPresses = 0;
    final dispatcher = EventDispatcher(box)
      ..event = ElEvent(
        config: ElEventConfig(longPressDelay: Duration(milliseconds: 200)),
        onLongPress: (_) => longPresses++,
      );
    addTearDown(dispatcher.dispose);
    final entry = BoxHitTestEntry(box, Offset.zero);

    dispatcher.event = ElEvent(
      config: ElEventConfig(longPressDelay: Duration(milliseconds: 20)),
      onLongPress: (_) => longPresses++,
    );
    const down = PointerDownEvent(pointer: 1, position: Offset.zero, timeStamp: Duration.zero, buttons: kPrimaryButton);
    dispatcher.dispatchTestPointer(down, entry);
    GestureBinding.instance.pointerRouter.route(down);

    await tester.pump(const Duration(milliseconds: 40));

    expect(longPresses, 1);
  });
}

final class _EventTestBox extends RenderBox {
  _EventTestBox() {
    // 裸 Render 宿主也必须完成布局，边界资格不能依赖未布局盒子的回退行为。
    layout(BoxConstraints.tight(Size(100, 100)));
  }

  @override
  void performLayout() {
    size = constraints.constrain(const Size(100, 100));
  }
}
