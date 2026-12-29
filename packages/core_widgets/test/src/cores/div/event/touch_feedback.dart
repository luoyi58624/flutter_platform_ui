import 'package:core_widgets/cores.dart' show ScrollState, ScrollPhysics;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInput;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dispatcher_test_host.dart';
import '../support/div_test_api.dart';
import '../support/widget_test_host.dart';

void main() {
  setUp(() {
    EventEngin.debugReset();
  });

  DispatcherTestHost hostWithDrag({Event? leaf, Event? parent}) {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    host.rootDispatcher.event = parent ?? .new(onDragDown: EventInput.deferChildPress, onVerticalDragStart: (_) {});
    host.leafDispatcher
      ..event = leaf ?? .new(onTap: (_) {})
      ..onTapChanged = (_) {};
    return host;
  }

  testWidgets('滑行按停仅暂存反馈，原始事件与 TapDown 立即响应，不因等待自动亮起', (tester) async {
    final phases = <String>[];
    final styles = <bool>[];
    final host = hostWithDrag(
      leaf: Event(
        onPointerDown: (_) => phases.add('pointerDown'),
        onTapDown: (_) => phases.add('tapDown'),
        onTapUp: (_) => phases.add('tapUp'),
        onTap: (_) => phases.add('tap'),
      ),
    );
    host.leafDispatcher.onTapChanged = styles.add;
    host.dispatch(PointerDownEvent(pointer: 1));
    expect(host.leafDispatcher.pressed, isTrue);
    expect(phases, ['pointerDown', 'tapDown']);
    expect(styles, isEmpty);
    await tester.pump(const .new(milliseconds: 99));
    expect(host.leafDispatcher.pressVisible, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(styles, isEmpty);
    host.dispatch(PointerUpEvent(pointer: 1));
    expect(styles, [true]);
    expect(phases, ['pointerDown', 'tapDown', 'tapUp', 'tap']);
    await tester.pump(kPressTimeout);
    expect(styles, [true, false]);
  });

  testWidgets('受限轻点立即触发，离散反馈从抬手起显示 64ms', (tester) async {
    var taps = 0;
    final styles = <bool>[];
    final host = hostWithDrag(leaf: Event(onTap: (_) => taps++));
    host.leafDispatcher.onTapChanged = styles.add;
    host.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(const .new(milliseconds: 99));
    host.dispatch(PointerUpEvent(pointer: 1));
    expect(taps, 1);
    expect(host.leafDispatcher.pressed, isFalse);
    expect(styles, [true]);
    await tester.pump(const .new(milliseconds: 63));
    expect(styles, [true]);
    await tester.pump(const .new(milliseconds: 1));
    expect(styles, [true, false]);
    expect(host.leafDispatcher.debugRetainedStates, isEmpty);
  });

  testWidgets('配对 TapUp 里放弃点击时不能闪一下按压态', (tester) async {
    final phases = <String>[];
    final host = hostWithDrag();
    final input = host.leafDispatcher;
    input
      ..event = .new(
        onTapUp: (e) {
          phases.add('up:${input.pressed}');
          e.eagerGesture(cancelSelfTap: true);
        },
        onTapCancel: (_) => phases.add('cancel'),
        onTap: (_) => phases.add('tap'),
      )
      ..onTapChanged = (shown) => phases.add('visible:$shown');
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(const PointerUpEvent(pointer: 1));
    await tester.pump(kPressTimeout);
    expect(phases, ['up:false', 'cancel']);
    expect(input.debugRetainedStates, isEmpty);
  });

  testWidgets('松手才认出的短促轻扫不补亮纯样式和可点击项', (tester) async {
    final host = DispatcherTestHost.chain(depth: 3);
    addTearDown(host.dispose);
    final log = <String>[];
    host.rootDispatcher.event = .new(
      onDragDown: EventInput.deferChildPress,
      onVerticalDragStart: (_) => log.add('drag'),
    );
    host.dispatchers[1].event = .new(onTap: (_) => log.add('tap'));
    for (final input in host.dispatchers.skip(1)) {
      input.onTapChanged = (shown) => log.add('visible:$shown');
    }
    host.dispatch(const PointerDownEvent(pointer: 1));
    host.dispatch(
      const PointerMoveEvent(pointer: 1, position: .new(0, 8), delta: .new(0, 8), timeStamp: .new(milliseconds: 10)),
    );
    expect(log, isEmpty);
    host.dispatch(const PointerUpEvent(pointer: 1, position: .new(0, 8), timeStamp: .new(milliseconds: 20)));
    await tester.pump(kPressTimeout);
    expect(log, ['drag']);
  });

  testWidgets('双指缩放接管，没有点击回调的样式也退出预按压', (tester) async {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    final log = <String>[];
    host.rootDispatcher.event = .new(onDragDown: EventInput.deferChildPress, onScaleStart: (_) => log.add('scale'));
    host.leafDispatcher.onTapChanged = (shown) => log.add('visible:$shown');
    host.dispatch(const PointerDownEvent(pointer: 1, position: .new(20, 20)));
    host.dispatch(const PointerDownEvent(pointer: 2, position: .new(80, 20)));
    host.dispatch(const PointerMoveEvent(pointer: 2, position: .new(140, 20), delta: .new(60, 0)));
    await tester.pump(kPressTimeout);
    host.dispatch(const PointerUpEvent(pointer: 1, position: .new(20, 20)));
    host.dispatch(const PointerUpEvent(pointer: 2, position: .new(140, 20)));
    expect(log, ['scale']);
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.stylus, PointerDeviceKind.invertedStylus]) {
    testWidgets('$kind 存在拖拽也立即激活样式', (tester) async {
      final host = hostWithDrag();
      host.dispatch(PointerDownEvent(pointer: 1, kind: kind));
      expect(host.leafDispatcher.pressVisible, isTrue);
      host.dispatch(PointerUpEvent(pointer: 1, kind: kind));
      expect(host.leafDispatcher.pressVisible, isFalse);
    });
  }

  for (final parent in [
    Event(onPointerMove: (_) {}),
    Event(onVerticalDragStart: (_) {}),
    Event(
      config: const .new(dragDevices: {.mouse}),
      onDragDown: EventInput.deferChildPress,
      onDragStart: (_) {},
    ),
  ]) {
    testWidgets('普通监听和未参与的滚动不延迟反馈：拖拽=${parent.hasDragCallback} 设备=${parent.config?.dragDevices}', (tester) async {
      final host = hostWithDrag(parent: parent);
      host.dispatch(PointerDownEvent(pointer: 1));
      expect(host.leafDispatcher.pressVisible, isTrue);
      host.dispatch(const PointerCancelEvent(pointer: 1));
    });
  }

  testWidgets('祖先未收到按下就不能推迟子项反馈', (tester) async {
    final host = hostWithDrag(
      leaf: Event(onPointerDown: (e) => e.stopPropagation(), onTap: (_) {}),
    );
    host.dispatch(PointerDownEvent(pointer: 1));
    expect(host.leafDispatcher.pressVisible, isTrue);
    host.dispatch(const PointerCancelEvent(pointer: 1));
  });

  for (final (name, drag) in [
    ('候选按下', Event(onDragDown: (_) {})),
    ('自由拖拽', Event(onDragStart: (_) {})),
    ('水平拖拽', Event(onHorizontalDragUpdate: (_) {})),
    ('垂直拖拽', Event(onVerticalDragUpdate: (_) {})),
  ]) {
    testWidgets('本节点$name 不等同于滚动容器', (tester) async {
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      host.leafDispatcher.event = drag.copyWith(onTap: (_) {});
      host.dispatch(PointerDownEvent(pointer: 1));
      expect(host.leafDispatcher.pressVisible, isTrue);
      host.dispatch(const PointerCancelEvent(pointer: 1));
    });
  }

  testWidgets('嵌套滚动只推迟最外层视口以内的节点，移除一个等待者不影响其他节点', (tester) async {
    final host = DispatcherTestHost.chain(depth: 5);
    addTearDown(host.dispose);
    final visible = <int>[];
    for (final (index, input) in host.dispatchers.indexed) {
      input
        ..event = .new(onDragDown: index == 1 || index == 3 ? EventInput.deferChildPress : null, onTap: (_) {})
        ..onTapChanged = (value) {
          if (value) visible.add(index);
        };
    }
    host.dispatch(const PointerDownEvent(pointer: 1));
    expect(visible, [1, 0]);
    await tester.pump(const .new(milliseconds: 50));
    host.dispatchers[3].disabled = true;
    await tester.pump(const .new(milliseconds: 50));
    expect(visible, [1, 0]);
    host.dispatch(const PointerUpEvent(pointer: 1));
    expect(visible, [1, 0, 4, 2]);
    await tester.pump(kPressTimeout);
    expect(host.dispatchers.every((h) => !h.pressVisible), isTrue);
  });

  testWidgets('按停后出界再移回不会提前激活，取消不补亮', (tester) async {
    final changes = <bool>[];
    final host = hostWithDrag();
    host.leafDispatcher.onTapChanged = changes.add;
    host.dispatch(const PointerDownEvent(pointer: 1));
    void move(double x) => host.dispatch(PointerMoveEvent(pointer: 1, position: .new(x, 0)));
    move(210);
    move(10);
    expect(changes, isEmpty);
    move(210);
    await tester.pump(kPressTimeout);
    expect(changes, isEmpty);
    move(10);
    expect(changes, isEmpty);
    host.dispatch(const PointerCancelEvent(pointer: 1));
    expect(changes, isEmpty);
  });

  for (final waitBeforeDrag in [30, 120]) {
    testWidgets('按停后拖拽在 $waitBeforeDrag ms 接管时始终不激活样式', (tester) async {
      final phases = <String>[];
      final host = hostWithDrag(
        parent: Event(
          config: const .new(dragStartDistance: 3),
          onDragDown: EventInput.deferChildPress,
          onVerticalDragStart: (e) => e.eagerGesture(cancelSelfTap: true),
        ),
        leaf: Event(onTapCancel: (_) => phases.add('tapCancel'), onTap: (_) => phases.add('tap')),
      );
      host.dispatch(PointerDownEvent(pointer: 1));
      await tester.pump(Duration(milliseconds: waitBeforeDrag));
      expect(host.leafDispatcher.pressVisible, isFalse);
      host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(0, 30), delta: Offset(0, 30)));
      expect(phases, ['tapCancel']);
      expect(host.leafDispatcher.pressVisible, isFalse);
      await tester.pump(Duration(milliseconds: 150));
      expect(host.leafDispatcher.pressVisible, isFalse);
      host.dispatch(PointerUpEvent(pointer: 1, position: Offset(0, 30)));
      expect(phases, ['tapCancel']);
    });
  }

  for (final terminal in ['cancel', 'removeEvent', 'disable', 'dispose']) {
    testWidgets('$terminal 清理尚未激活的样式', (tester) async {
      final styles = <bool>[];
      final host = hostWithDrag();
      host.leafDispatcher.onTapChanged = styles.add;
      host.dispatch(PointerDownEvent(pointer: 1));
      await tester.pump(Duration(milliseconds: 30));
      switch (terminal) {
        case 'cancel':
          host.dispatch(PointerCancelEvent(pointer: 1));
        case 'removeEvent':
          host.leafDispatcher.event = null;
        case 'disable':
          host.setDisabled(true);
        case 'dispose':
          host.leafDispatcher.dispose();
      }
      await tester.pump(Duration(milliseconds: 150));
      expect(styles, isEmpty);
      host.dispatch(PointerUpEvent(pointer: 1));
    });
  }

  testWidgets('重挂保留待确认的样式，只有点击成立才激活', (tester) async {
    final styles = <bool>[];
    final host = hostWithDrag();
    host.leafDispatcher.onTapChanged = styles.add;
    host.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(const Duration(milliseconds: 30));
    host.leafDispatcher.detach();
    host.leafDispatcher.attach();
    await tester.pump(const Duration(milliseconds: 30));
    expect(styles, isEmpty, reason: '重挂不是手势结束');
    await tester.pump(const .new(milliseconds: 40));
    expect(styles, isEmpty);
    host.dispatch(PointerUpEvent(pointer: 1));
    expect(styles, [true]);
    await tester.pump(kPressTimeout);
    expect(styles, [true, false]);
  });

  testWidgets('短于预按压的长按从物理按下起算，配对抬起不补亮', (tester) async {
    var longPresses = 0;
    final event = Event(
      config: const .new(longPressDelay: .new(milliseconds: 80)),
      onLongPress: (_) => longPresses++,
    );
    final host = hostWithDrag(leaf: event);
    final changes = <bool>[];
    host.leafDispatcher.onTapChanged = changes.add;
    host.dispatch(const PointerDownEvent(pointer: 1));
    await tester.pump(const .new(milliseconds: 80));
    expect(longPresses, 1);
    host.dispatch(PointerUpEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 200));
    expect(host.leafDispatcher.pressVisible, isFalse);
    expect(changes, isEmpty);
  });

  for (final (height, physics) in [(80.0, ScrollPhysics.clamp), (600.0, ScrollPhysics.locked)]) {
    testWidgets('短内容或锁定的 Scroll 不推迟触摸反馈：高度 $height', (tester) async {
      final key = UniqueKey();
      await pumpEventDiv(
        tester,
        Div(
          style: const .new(width: 200, height: 200),
          child: Scroll(
            physics: physics,
            children: [
              Div(
                key: key,
                style: .new(
                  width: double.infinity,
                  height: height,
                  bgColor: const .new(0xff00ff00),
                  onTap: const .new(bgColor: .new(0xffff0000)),
                ),
                event: .new(onTap: (_) {}),
              ),
            ],
          ),
        ),
      );
      final render = tester.renderObject<RenderDiv>(find.byKey(key));
      final gesture = await tester.startGesture(const .new(50, 30));
      await tester.pump();
      expect(render.committedResolvedStyle.box.bgColor, const Color(0xffff0000));
      await gesture.cancel();
    });
  }

  testWidgets('静止 Scroll 内纯样式节点立即变色，实际滚动会取消反馈', (tester) async {
    final key = UniqueKey();
    final controller = GlobalKey<ScrollState>();
    await pumpEventDiv(
      tester,
      Div(
        style: Style(width: 200, height: 200),
        child: Scroll(
          key: controller,
          children: [
            Div(
              key: key,
              style: Style(
                width: 200,
                height: 600,
                bgColor: Color(0xFF00FF00),
                onTap: Style(bgColor: Color(0xFFFF0000)),
              ),
            ),
          ],
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final gesture = await tester.startGesture(Offset(50, 100));
    await tester.pump();
    expect(render.committedResolvedStyle.box.bgColor, Color(0xFFFF0000));
    await gesture.moveBy(Offset(0, -60));
    await gesture.moveBy(Offset(0, -30));
    await tester.pump();
    expect(controller.currentState!.offset, greaterThan(0));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xFF00FF00));
    await gesture.cancel();
    await tester.pumpAndSettle();
  });
}
