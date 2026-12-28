// 鼠标确认起拖后统一锁定，不以 eager 或 stopPropagation 作为判断条件。

import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import '../support/div_test_api.dart';

void main() {
  setUp(() {
    EventEngin.debugReset();
    DragPointerLock.debugReset();
  });
  tearDown(DragPointerLock.debugReset);

  Widget shell(Widget child) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(alignment: Alignment.topLeft, child: child),
    );
  }

  testWidgets('LOCK-0: mouse Drag 只截断传播也锁定，拖回源元素后原地恢复', (tester) async {
    const leftKey = ValueKey('passive-drag-source');
    const rightKey = ValueKey('passive-hover-target');
    await tester.pumpWidget(
      shell(
        Div(
          style: const Style(width: 400, height: 200),
          child: [
            Div(
              key: leftKey,
              style: const Style(width: 200, height: 200, onHover: Style(bgColor: Color(0xFF654321))),
              event: Event(
                config: EventConfig(dragStartDistance: 6.0),
                onDragStart: (event) => event.stopPropagation(),
                onDragUpdate: (_) {},
              ),
            ),
            Div(
              key: rightKey,
              style: const Style(width: 200, height: 200, onHover: Style(bgColor: Color(0xFF123456))),
            ),
          ],
        ),
      ),
    );
    final left = tester.element<DivElement>(find.byKey(leftKey));
    final right = tester.element<DivElement>(find.byKey(rightKey));
    const leftCenter = Offset(100, 100);
    const rightCenter = Offset(300, 100);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: leftCenter);
    addTearDown(mouse.removePointer);
    await tester.pump();

    await mouse.down(leftCenter);
    await mouse.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(DragPointerLock.isActive, isTrue);

    await mouse.moveTo(rightCenter);
    await tester.pump();
    expect(left.hovered, isFalse);
    expect(right.hovered, isFalse);

    await mouse.moveTo(leftCenter);
    await tester.pump();
    expect(left.hovered, isFalse);
    expect(right.hovered, isFalse);
    await mouse.up();
    await tester.pump();
    expect(DragPointerLock.isActive, isFalse);
    expect(left.hovered, isTrue);
  });

  testWidgets('LOCK-1: 鼠标 Drag 不反复进出经过的目标，松手只恢复一次真实落点', (tester) async {
    const leftKey = ValueKey('lock-drag-source');
    const rightKey = ValueKey('lock-hover-target');
    var rightTaps = 0;
    var rightEnters = 0;
    var rightExits = 0;
    await tester.pumpWidget(
      shell(
        Div(
          style: const Style(width: 400, height: 200),
          child: [
            Div(
              key: leftKey,
              style: const Style(width: 200, height: 200),
              event: Event(
                config: EventConfig(dragStartDistance: 6.0),
                onDragStart: (event) => event.eagerGesture(cancelSelfTap: true),
                onDragUpdate: (_) {},
              ),
            ),
            Div(
              key: rightKey,
              style: const Style(width: 200, height: 200, onHover: Style(bgColor: Color(0xFF123456))),
              event: Event(
                onPointerEnter: (_) => rightEnters++,
                onPointerExit: (_) => rightExits++,
                onTap: (_) => rightTaps++,
              ),
            ),
          ],
        ),
      ),
    );
    final right = tester.element<DivElement>(find.byKey(rightKey));
    const leftCenter = Offset(100, 100);
    const rightCenter = Offset(300, 100);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    // 对照组：无拖拽时 hover 探针工作正常。
    await mouse.moveTo(rightCenter);
    await tester.pump();
    expect(right.hovered, isTrue, reason: '探针自证：hover 正常可翻转');

    // 在左侧按下，移动越过阈值才算起拖。
    await mouse.moveTo(leftCenter);
    await tester.pump();
    await mouse.down(leftCenter);
    await tester.pump();
    expect(DragPointerLock.isActive, isFalse);
    await mouse.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(DragPointerLock.isActive, isTrue);
    for (final point in [rightCenter, leftCenter, rightCenter]) {
      await mouse.moveTo(point);
      await tester.pump();
      expect((rightEnters, rightExits), (1, 1));
      expect(right.hovered, isFalse);
    }
    await mouse.up();
    await tester.pump();
    expect(DragPointerLock.isActive, isFalse);
    expect((rightEnters, rightExits), (2, 1));
    expect(right.hovered, isTrue);
    await tester.tapAt(rightCenter);
    expect(rightTaps, 1);
  });

  testWidgets('原始指针独占不是拖动；提前结束或迟到的释放不能误解下一笔锁', (tester) async {
    final releases = <VoidCallback>[];
    await tester.pumpWidget(
      shell(
        Div(
          style: const .new(width: 200, height: 200),
          event: .new(onPointerDown: (e) => e.eagerGesture(), onPointerMove: (e) => releases.add(e.lockMouseDrag()!)),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: const .new(100, 100));
    addTearDown(mouse.removePointer);
    for (var i = 0; i < 2; i++) {
      await mouse.down(const .new(100, 100));
      expect(DragPointerLock.isActive, isFalse);
      await mouse.moveBy(const .new(10, 0));
      expect(DragPointerLock.isActive, isTrue);
      releases.first();
      expect(DragPointerLock.isActive, i == 1);
      await mouse.up();
      await tester.pump();
      expect(DragPointerLock.isActive, isFalse);
    }
  });

  testWidgets('LOCK-2: touch 拖拽不上锁', (tester) async {
    const key = ValueKey('touch-drag');
    await tester.pumpWidget(
      shell(
        Div(
          key: key,
          style: const Style(width: 200, height: 200),
          event: Event(
            config: EventConfig(dragStartDistance: 6.0),
            onDragStart: (event) => event.eagerGesture(cancelSelfTap: true),
            onDragUpdate: (_) {},
          ),
        ),
      ),
    );

    final g = await tester.createGesture();
    await g.down(const Offset(100, 100));
    await g.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(DragPointerLock.isActive, isFalse, reason: 'touch 无光标/hover 语义,多指交互不得被屏蔽');
    await g.up();
    await tester.pump();
  });

  testWidgets('LOCK-3: 只监听轴向 Update 也会锁定，取消与 dispatcher 销毁均释放', (tester) async {
    const key = ValueKey('cancel-drag');
    await tester.pumpWidget(
      shell(
        Div(
          key: key,
          style: const Style(width: 200, height: 200),
          event: Event(config: EventConfig(dragStartDistance: 6.0), onVerticalDragUpdate: (_) {}),
        ),
      ),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.down(const Offset(100, 100));
    await mouse.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(DragPointerLock.isActive, isTrue);

    await mouse.cancel();
    await tester.pump();
    expect(DragPointerLock.isActive, isFalse);

    await mouse.down(const Offset(100, 100));
    await mouse.moveBy(const Offset(0, 20));
    await tester.pump();
    expect(DragPointerLock.isActive, isTrue);

    await tester.pumpWidget(shell(const TestBox()));
    expect(DragPointerLock.isActive, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
