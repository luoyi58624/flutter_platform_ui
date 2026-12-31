import 'package:core_widgets/cores.dart' show ScrollDriver;
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/dispatcher_test_host.dart';
import '../support/div_test_api.dart';
import '../support/widget_test_host.dart';

/// 测试自持的按压样式延迟。
///
/// 不使用 [Event.delayTouchDown] 的出厂默认值——那是随时会调的手感参数，
/// 拿它当断言基准会让每次调参都变成"测试坏了"。本文件的时序编排一律按这个值写。

const _styleDelay = Duration(milliseconds: 100);

/// 把 按下延迟 垫在节点已声明的 config 之下（声明字段优先）。
Event _withBase(Event event) => event.copyWith(
  config: (event.config ?? const EventConfig()).copyWith(delayTouchDown: _styleDelay, delayTouchUp: Duration.zero),
);

void main() {
  setUp(() {
    EventEngin.debugReset();
  });

  DispatcherTestHost hostWithDrag({Event? leaf, Event? parent}) {
    final host = DispatcherTestHost.chain(depth: 2);
    addTearDown(host.dispose);
    host.rootDispatcher.event = _withBase(parent ?? Event(onVerticalDragStart: (_) {}));
    host.leafDispatcher.event = _withBase(leaf ?? Event(onTap: (_) {}));
    return host;
  }

  testWidgets('touch 等待配置时长激活样式，原始事件与 TapDown 立即响应', (tester) async {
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
    expect(phases, ['pointerDown', 'tapDown']);
    expect(styles, isEmpty);
    await tester.pump(_styleDelay - const Duration(milliseconds: 1));
    expect(host.leafDispatcher.pressVisible, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(styles, [true]);
    host.dispatch(PointerUpEvent(pointer: 1));
    expect(styles, [true, false]);
    expect(phases, ['pointerDown', 'tapDown', 'tapUp', 'tap']);
  });

  testWidgets('快速点击在抬手时立即触发，之后不会补亮样式', (tester) async {
    var taps = 0;
    final styles = <bool>[];
    final host = hostWithDrag(leaf: Event(onTap: (_) => taps++));
    host.leafDispatcher.onTapChanged = styles.add;
    host.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 30));
    host.dispatch(PointerUpEvent(pointer: 1));
    expect(taps, 1);
    await tester.pump(Duration(milliseconds: 150));
    expect(styles, isEmpty);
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
    Event(
      config: EventConfig(dragDevices: {PointerDeviceKind.mouse}),
      onDragStart: (_) {},
    ),
  ]) {
    testWidgets('没有可参与的 touch 拖拽时仍遵循显式按下延迟：${parent.config?.dragDevices}', (tester) async {
      final host = hostWithDrag(parent: parent);
      host.dispatch(PointerDownEvent(pointer: 1));
      expect(host.leafDispatcher.pressVisible, isFalse);
      await tester.pump(_styleDelay);
      expect(host.leafDispatcher.pressVisible, isTrue);
      host.dispatch(PointerUpEvent(pointer: 1));
    });
  }

  testWidgets('祖先拖拽被截断也不取消节点自己的按下延迟', (tester) async {
    final host = hostWithDrag(
      leaf: Event(onPointerDown: (e) => e.stopPropagation(), onTap: (_) {}),
    );
    host.dispatch(PointerDownEvent(pointer: 1));
    expect(host.leafDispatcher.pressVisible, isFalse);
    await tester.pump(_styleDelay);
    expect(host.leafDispatcher.pressVisible, isTrue);
    host.dispatch(PointerUpEvent(pointer: 1));
  });

  for (final (name, drag) in [
    ('候选按下', Event(onDragDown: (_) {})),
    ('自由拖拽', Event(onDragStart: (_) {})),
    ('水平拖拽', Event(onHorizontalDragUpdate: (_) {})),
    ('垂直拖拽', Event(onVerticalDragUpdate: (_) {})),
  ]) {
    testWidgets('本节点$name 同样延迟样式', (tester) async {
      final host = DispatcherTestHost.chain();
      addTearDown(host.dispose);
      host.leafDispatcher.event = _withBase(drag).copyWith(onTap: (_) {});
      host.dispatch(PointerDownEvent(pointer: 1));
      expect(host.leafDispatcher.pressVisible, isFalse);
      await tester.pump(_styleDelay);
      expect(host.leafDispatcher.pressVisible, isTrue);
      host.dispatch(PointerUpEvent(pointer: 1));
    });
  }

  testWidgets('节点声明时长、零时长关闭以及配置热替换均生效', (tester) async {
    final host = hostWithDrag();
    host.leafDispatcher.event = Event(
      config: EventConfig(delayTouchDown: Duration(milliseconds: 180)),
      onTap: (_) {},
    );
    host.rootDispatcher.event = Event(onDragStart: (_) {});
    host.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 179));
    expect(host.leafDispatcher.pressVisible, isFalse, reason: '祖先配置不向后代继承');
    await tester.pump(Duration(milliseconds: 1));
    expect(host.leafDispatcher.pressVisible, isTrue);
    host.dispatch(PointerUpEvent(pointer: 1));

    host.leafDispatcher.event = Event(
      config: EventConfig(delayTouchDown: Duration(milliseconds: 25), delayTouchUp: Duration.zero),

      onTap: (_) {},
    );
    host.dispatch(PointerDownEvent(pointer: 2));
    await tester.pump(Duration(milliseconds: 24));
    expect(host.leafDispatcher.pressVisible, isFalse);
    await tester.pump(Duration(milliseconds: 1));
    expect(host.leafDispatcher.pressVisible, isTrue);
    host.dispatch(PointerUpEvent(pointer: 2));

    host.leafDispatcher.event = Event(
      config: EventConfig(delayTouchDown: Duration.zero, delayTouchUp: Duration.zero),
      onTap: (_) {},
    );
    host.dispatch(PointerDownEvent(pointer: 3));
    expect(host.leafDispatcher.pressVisible, isTrue);
    host.dispatch(PointerUpEvent(pointer: 3));
  });

  for (final waitBeforeDrag in [30, 120]) {
    testWidgets('拖拽在 $waitBeforeDrag ms 接管时立即取消等待或已激活样式', (tester) async {
      final phases = <String>[];
      final host = hostWithDrag(
        parent: Event(
          config: EventConfig(dragStartDistance: 3),
          onVerticalDragStart: (e) => e.eagerGesture(cancelSelfTap: true),
        ),
        leaf: Event(onTapCancel: (_) => phases.add('tapCancel'), onTap: (_) => phases.add('tap')),
      );
      host.dispatch(PointerDownEvent(pointer: 1));
      await tester.pump(Duration(milliseconds: waitBeforeDrag));
      expect(host.leafDispatcher.pressVisible, waitBeforeDrag >= _styleDelay.inMilliseconds);
      host.dispatch(PointerMoveEvent(pointer: 1, position: Offset(0, 30), delta: Offset(0, 30)));
      expect(phases, ['tapCancel']);
      expect(host.leafDispatcher.pressVisible, isFalse);
      await tester.pump(Duration(milliseconds: 150));
      expect(host.leafDispatcher.pressVisible, isFalse);
      host.dispatch(PointerUpEvent(pointer: 1, position: Offset(0, 30)));
      expect(phases, ['tapCancel']);
    });
  }

  // detach(preserveEvent: true) 已不属于"终结清理"：它只让宿主临时离树，手势账
  // 原样保留，因此不在此表内，单独成例见下方"重挂保留…"用例。
  for (final terminal in ['cancel', 'removeEvent', 'disable']) {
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
      }
      await tester.pump(Duration(milliseconds: 150));
      expect(styles, isEmpty);
      host.dispatch(PointerUpEvent(pointer: 1));
    });
  }

  testWidgets('重挂保留尚未激活的样式并按原节奏激活', (tester) async {
    final styles = <bool>[];
    final host = hostWithDrag();
    host.leafDispatcher.onTapChanged = styles.add;
    host.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(const Duration(milliseconds: 30));
    host.leafDispatcher.detach();
    host.leafDispatcher.attach();
    await tester.pump(const Duration(milliseconds: 30));
    expect(styles, isEmpty, reason: '重挂不是手势结束，等待中的样式激活必须继续计时');
    await tester.pump(_styleDelay);
    expect(styles, [true], reason: '重挂保留手势账，但不改变激活节奏');
    host.dispatch(PointerUpEvent(pointer: 1));
  });

  testWidgets('只修改样式延迟不会打断已开始的长按计时', (tester) async {
    var longPresses = 0;
    final event = Event(
      config: EventConfig(longPressDelay: Duration(milliseconds: 80)),
      onLongPress: (_) => longPresses++,
    );
    final host = hostWithDrag(leaf: event);
    host.dispatch(PointerDownEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 40));
    host.leafDispatcher.event = event.copyWith(
      config: (event.config ?? const EventConfig()).copyWith(delayTouchDown: Duration(milliseconds: 200)),
    );
    await tester.pump(Duration(milliseconds: 40));
    expect(longPresses, 1);
    host.dispatch(PointerUpEvent(pointer: 1));
    await tester.pump(Duration(milliseconds: 200));
    expect(host.leafDispatcher.pressVisible, isFalse);
  });

  testWidgets('Scroll 内纯样式节点延迟变色，实际滚动会取消反馈', (tester) async {
    final key = UniqueKey();
    final controller = ScrollDriver();
    addTearDown(controller.dispose);
    await pumpEventDiv(
      tester,
      Div(
        style: Style(width: 200, height: 200),
        child: Scroll(
          controller: controller,
          children: [
            Div(
              key: key,
              // 事件配置没有全局入口了：真实组件树里的节点不经过 [hostWithDrag]
              // 垫底，本文件按 [_styleDelay] 编排的时序必须就地声明。
              event: Event(config: EventConfig(delayTouchDown: _styleDelay)),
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
    await tester.pump(_styleDelay - const Duration(milliseconds: 1));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xFF00FF00));
    await tester.pump(const Duration(milliseconds: 1));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xFFFF0000));
    await gesture.moveBy(Offset(0, -60));
    await gesture.moveBy(Offset(0, -30));
    await tester.pump();
    expect(controller.offset, greaterThan(0));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xFF00FF00));
    await gesture.cancel();
    await tester.pumpAndSettle();
  });
}
