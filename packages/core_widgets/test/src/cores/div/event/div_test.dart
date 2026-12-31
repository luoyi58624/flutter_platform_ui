import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/layout.dart';
import 'allocation.dart' as allocation;
import 'pointer_state_reparent.dart' as pointer_state_reparent;

Widget _shell(Widget child) => Directionality(
  textDirection: .ltr,
  child: TestFrame(alignment: .topLeft, child: child),
);

Widget _box() => TestBox(width: 100, height: 100);

void main() {
  setUp(EventEngin.debugReset);
  group('allocation', allocation.main);
  group('pointer_state_reparent', pointer_state_reparent.main);

  testWidgets('透传层只监听拖动，轻点交给下层遮罩，拖动不触发关闭', (tester) async {
    var taps = 0, drags = 0;
    await tester.pumpWidget(
      _shell(
        Stack(
          fit: .expand,
          children: [
            ModalBarrier(onDismiss: () => taps++),
            Div(
              event: Event(behavior: .translucent, onHorizontalDragStart: (_) => drags++),
            ),
          ],
        ),
      ),
    );
    const point = Offset(100, 100);
    await tester.tapAt(point);
    expect((taps, drags), (1, 0));
    await tester.dragFrom(point, const Offset(80, 0));
    expect((taps, drags), (1, 1));
  });

  for (final (axis, threshold) in [
    (null, null),
    (Axis.horizontal, null),
    (Axis.vertical, 80.0),
    (Axis.vertical, null),
  ]) {
    testWidgets('列表内点击节点不提升外层起拖优先级，内层拖动轴=$axis 阈值=$threshold', (tester) async {
      final childWins = axis == Axis.vertical && threshold == null;
      final scroll = GlobalKey<ScrollState>();
      var taps = 0, inner = 0, outer = 0;
      await tester.pumpWidget(
        _shell(
          Div(
            event: Event(onVerticalDragStart: (_) => outer++),
            child: Scroll(
              key: scroll,
              children: [
                Div(
                  event: Event(
                    config: EventConfig(dragStartDistance: threshold),
                    onTap: (_) => taps++,
                    onHorizontalDragStart: axis == Axis.horizontal ? (_) => inner++ : null,
                    onVerticalDragStart: axis == Axis.vertical
                        ? (e) {
                            inner++;
                            e.stopPropagation();
                          }
                        : null,
                  ),
                  child: const TestBox(width: double.infinity, height: 80),
                ),
                const TestBox(height: 1200),
              ],
            ),
          ),
        ),
      );

      const point = Offset(100, 60);
      await tester.tapAt(point);
      expect(taps, 1);
      final drag = await tester.startGesture(point);
      await drag.moveBy(const Offset(0, -32));
      await drag.moveBy(const Offset(0, -40));
      await drag.up();
      expect((taps, inner, outer), (1, childWins ? 1 : 0, 0));
      expect(scroll.currentState!.offset, childWins ? 0 : 40);
    });
  }

  testWidgets('中间的横向手势只处理横向时，外层仍能从点击节点起拖且每次移动只处理一次', (tester) async {
    final phases = <String>[];
    await tester.pumpWidget(
      _shell(
        Div(
          event: Event(
            onVerticalDragStart: (_) => phases.add('start'),
            onVerticalDragUpdate: (e) => phases.add('move ${e.delta.dy}'),
            onVerticalDragEnd: (_) => phases.add('end'),
          ),
          child: Div(
            event: Event(onHorizontalDragStart: (_) => phases.add('horizontal')),
            child: Div(
              event: Event(onTap: (_) => phases.add('tap')),
              child: _box(),
            ),
          ),
        ),
      ),
    );

    final drag = await tester.startGesture(const Offset(50, 50));
    await drag.moveBy(const Offset(0, -32));
    await drag.moveBy(const Offset(0, -40));
    await drag.up();
    expect(phases, ['start', 'move -40.0', 'end']);
  });

  testWidgets('更新命中行为会刷新静止鼠标下的样式光标', (tester) async {
    await tester.pumpWidget(
      _shell(
        Div(
          style: .new(width: 100, height: 100, cursor: SystemMouseCursors.click),
          event: .new(behavior: .opaque),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset(20, 20));
    await tester.pump();
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
    final render = tester.renderObject<RenderBox>(find.byType(Div));
    final dispatcher = EventEngin.of(render)!;
    dispatcher.event = dispatcher.event!.copyWith(behavior: HitTestBehavior.deferToChild);
    expect(tester.binding.hasScheduledFrame, isTrue);
    expect(render.debugNeedsPaint, isFalse);
    expect(render.debugNeedsLayout, isFalse);
    await tester.pump();
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.basic);
    dispatcher.event = dispatcher.event!.copyWith(behavior: HitTestBehavior.opaque);
    await tester.pump();
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
  });

  testWidgets('仅声明光标的透明留白不挡点击，有底色或显式 opaque 时仍拦截', (tester) async {
    var taps = 0;
    Widget tree({Color? background, Event? event}) => _shell(
      Stack(
        fit: .expand,
        children: [
          Div(event: .new(onTap: (_) => taps++)),
          Div(
            style: .new(bgColor: background, cursor: SystemMouseCursors.help),
            event: event,
          ),
        ],
      ),
    );
    await tester.pumpWidget(tree());
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: .new(20, 20));
    await tester.pump();
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.help);
    await tester.tapAt(.new(20, 20));
    expect(taps, 1);
    await tester.pumpWidget(tree(background: .new(0xff123456)));
    await tester.tapAt(.new(20, 20));
    expect(taps, 1);
    await tester.pumpWidget(tree(event: .new(behavior: .opaque)));
    await tester.tapAt(.new(20, 20));
    expect(taps, 1);
  });

  testWidgets('禁用外层也清除后代已经抬起的延迟 Tap', (tester) async {
    var taps = 0;
    final child = Div(
      event: Event(
        config: EventConfig(ignoreDoubleTapDelay: false, doubleTapInterval: Duration(milliseconds: 40)),

        onTap: (_) => taps++,
        onDoubleTap: (_) {},
      ),
      child: _box(),
    );
    Widget tree(bool disabled) => _shell(Div(disabled: disabled, child: child));
    await tester.pumpWidget(tree(false));
    await tester.tapAt(Offset(20, 20));
    expect(taps, 0);
    await tester.pumpWidget(tree(true));
    await tester.pump(Duration(milliseconds: 80));
    expect(taps, 0);
    await tester.pumpWidget(tree(false));
    await tester.tapAt(Offset(20, 20));
    await tester.pump(Duration(milliseconds: 80));
    expect(taps, 1);
  });

  testWidgets('直接宿主保留子组件尺寸且不创建焦点节点', (tester) async {
    final event = Event(onTap: (_) {});
    await tester.pumpWidget(_shell(Div(event: event, child: _box())));
    final finder = find.byType(Div);
    final box = tester.renderObject<RenderBox>(finder);
    expect(tester.getSize(finder), Size(100, 100));
    expect(EventEngin.of(box)!.event, same(event));
    expect(box, isA<RenderDiv>());
    expect(find.descendant(of: finder, matching: find.byType(Focus)), findsNothing);
  });

  for (final behavior in HitTestBehavior.values) {
    testWidgets('$behavior 区分空白、子内容与背后命中', (tester) async {
      var taps = 0;
      var behindDowns = 0;
      Widget tree({bool disabled = false}) => _shell(
        TestBox(
          width: 200,
          height: 200,
          child: Stack(
            children: [
              Div(
                event: Event(onPointerDown: (_) => behindDowns++),
                child: Div(
                  style: Style(bgColor: Color(0xff112233)),
                  child: TestBox(width: double.infinity, height: double.infinity),
                ),
              ),
              Div(
                disabled: disabled,
                event: Event(behavior: behavior, onTap: (_) => taps++),
                child: TestBox(
                  width: 100,
                  height: 100,
                  child: TestFrame(
                    child: Div(
                      style: Style(bgColor: Color(0xff445566)),
                      child: TestBox(width: 40, height: 40),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(tree());
      await tester.tapAt(Offset(10, 10));
      expect(taps, behavior == .deferToChild ? 0 : 1);
      expect(behindDowns, behavior == .opaque ? 0 : 1);
      taps = 0;
      behindDowns = 0;
      await tester.tapAt(Offset(50, 50));
      expect(taps, 1);
      expect(behindDowns, 0, reason: '命中真实子内容后，不应继续命中背后的兄弟');
      taps = 0;
      await tester.tapAt(Offset(150, 150));
      expect(taps, 0);
      expect(behindDowns, 1);
      behindDowns = 0;
      await tester.pumpWidget(tree(disabled: true));
      await tester.tapAt(Offset(10, 10));
      await tester.tapAt(Offset(50, 50));
      expect(taps, 0);
      expect(behindDowns, 0, reason: '禁用表面始终吞命中，不受事件命中行为影响');
    });
  }

  testWidgets('半透明宿主保留自身变换和圆角裁剪，指针透明时不加入事件路径', (tester) async {
    var downs = 0;
    var behindDowns = 0;
    Widget tree({bool ignoring = false}) => _shell(
      TestBox(
        width: 200,
        height: 150,
        child: Stack(
          children: [
            Div(
              event: Event(onPointerDown: (_) => behindDowns++),
              child: Div(
                style: Style(bgColor: Color(0xff112233)),
                child: TestBox(width: double.infinity, height: double.infinity),
              ),
            ),
            IgnorePointer(
              ignoring: ignoring,
              child: Div(
                style: .new(
                  width: 100,
                  height: 100,
                  bgColor: .new(0xff445566),
                  borderRadius: .all(.circular(50)),
                  clipBehavior: .hardEdge,
                  transform: .translate(20, 0),
                ),
                event: .new(behavior: .translucent, onPointerDown: (_) => downs++),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(tree());
    await tester.tapAt(Offset(21, 1));
    expect(downs, 0, reason: '自身变换后的圆角外仍不参与事件');
    expect(behindDowns, 1);
    await tester.tapAt(Offset(70, 50));
    expect(downs, 1);
    expect(behindDowns, 2, reason: '背景绘制不能覆盖显式半透明命中行为');
    await tester.pumpWidget(tree(ignoring: true));
    await tester.tapAt(Offset(70, 50));
    expect(downs, 1);
    expect(behindDowns, 3);
  });

  for (final elAncestor in [true, false]) {
    testWidgets('混合冒泡保持各宿主坐标：Div 祖先=$elAncestor', (tester) async {
      final calls = <(String, String, Offset)>[];
      Event record(String owner) => Event(
        onPointerDown: (e) => calls.add((owner, 'pointerDown', e.localPosition)),
        onTap: (e) => calls.add((owner, 'tap', e.localPosition)),
      );
      final content = Div(
        style: Style(bgColor: Color(0xff112233)),
        child: TestBox(width: 60, height: 40),
      );
      final style = Style(width: 120, height: 80, padding: EdgeInsets.all(10));
      await tester.pumpWidget(
        _shell(
          elAncestor
              ? Div(
                  style: style,
                  event: record('parent'),
                  child: Div(event: record('child'), child: content),
                )
              : Div(
                  event: record('parent'),
                  child: Div(style: style, event: record('child'), child: content),
                ),
        ),
      );
      await tester.tapAt(Offset(30, 30));
      expect(calls, [
        ('child', 'pointerDown', Offset(20, 20)),
        ('parent', 'pointerDown', elAncestor ? Offset(20, 20) : Offset(30, 30)),
        ('child', 'tap', Offset(20, 20)),
        ('parent', 'tap', elAncestor ? Offset(20, 20) : Offset(30, 30)),
      ]);
    });
  }

  testWidgets('子 Div 截断 Tap 冒泡并保留自身按压样式', (tester) async {
    var parentTaps = 0;
    var childTaps = 0;
    final key = GlobalKey();
    await tester.pumpWidget(
      _shell(
        Div(
          event: Event(onTap: (_) => parentTaps++),
          child: Div(
            key: key,
            style: Style(
              width: 100,
              height: 100,
              bgColor: Color(0xff112233),
              onTap: Style(bgColor: Color(0xff445566)),
            ),
            event: Event(
              onTap: (e) {
                childTaps++;
                e.stopPropagation();
              },
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(Offset(20, 20), kind: .mouse);
    await tester.pump();
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    expect(render.committedResolvedStyle.box.bgColor, Color(0xff445566));
    await gesture.up();
    await tester.pump();
    expect(childTaps, 1);
    expect(parentTaps, 0);
    expect(render.committedResolvedStyle.box.bgColor, Color(0xff112233));
  });

  for (final stop in [false, true]) {
    testWidgets('实际跨越的鼠标边界由内向外派发一次，停止传播不影响祖先悬停样式：$stop', (tester) async {
      final calls = <String>[];
      final parent = UniqueKey();
      void childBoundary(String name, PointerEventDetails details) {
        calls.add(name);
        if (stop) details.stopPropagation();
      }

      await tester.pumpWidget(
        _shell(
          Div(
            key: parent,
            style: Style(
              width: 120,
              height: 120,
              bgColor: Color(0xff112233),
              onHover: Style(bgColor: Color(0xff445566)),
            ),
            event: Event(
              onPointerEnter: (_) => calls.add('parent-enter'),
              onPointerExit: (_) => calls.add('parent-exit'),
            ),
            child: TestFrame(
              child: Div(
                style: Style(width: 40, height: 40),
                event: Event(
                  onPointerEnter: (e) => childBoundary('child-enter', e),
                  onPointerExit: (e) => childBoundary('child-exit', e),
                  onPointerHover: (_) => calls.add('hover'),
                ),
              ),
            ),
          ),
        ),
      );
      final render = tester.renderObject<RenderDiv>(find.byKey(parent));
      final mouse = await tester.createGesture(kind: .mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset(200, 200));
      await mouse.moveTo(Offset(60, 60));
      await tester.pump();
      expect(calls, ['child-enter', if (!stop) 'parent-enter', 'hover']);
      expect(render.committedResolvedStyle.box.bgColor, Color(0xff445566));

      calls.clear();
      await mouse.moveTo(Offset(10, 10));
      await mouse.moveTo(Offset(60, 60));
      await tester.pump();
      expect(calls, ['child-exit', 'child-enter', 'hover'], reason: '仍在父节点内，不重复派发父节点边界事件');

      calls.clear();
      await mouse.moveTo(Offset(200, 200));
      await tester.pump();
      expect(calls, ['child-exit', if (!stop) 'parent-exit']);
      expect(render.committedResolvedStyle.box.bgColor, Color(0xff112233));
    });
  }

  testWidgets('静止鼠标下新增嵌套节点，无需下一次指针输入即可按顺序收到进入', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(_shell(_box()));
    final mouse = await tester.createGesture(kind: .mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset(20, 20));
    await tester.pumpWidget(
      _shell(
        Div(
          event: Event(onPointerEnter: (_) => calls.add('parent')),
          child: Div(
            event: Event(onPointerEnter: (_) => calls.add('child')),
            child: _box(),
          ),
        ),
      ),
    );
    expect(calls, ['child', 'parent']);
  });

  testWidgets('hover 回调与静止鼠标光标更新直接接入宿主', (tester) async {
    final phases = <String>[];
    final positions = <Offset>[];
    void record(String label, PointerEventDetails e) {
      phases.add(label);
      positions.add(e.localPosition);
    }

    final event = Event(
      onPointerEnter: (e) => record('pointerEnter', e),
      onPointerHover: (e) => record('pointerHover', e),
      onPointerExit: (e) => record('pointerExit', e),
    );
    Widget tree(MouseCursor cursor, {bool disabled = false}) => _shell(
      Div(
        disabled: disabled,
        style: .new(cursor: cursor),
        event: event,
        child: _box(),
      ),
    );
    await tester.pumpWidget(tree(SystemMouseCursors.click));
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset(150, 20));
    await mouse.moveTo(Offset(20, 20));
    await tester.pump();
    expect(phases, containsAll(['pointerEnter', 'pointerHover']));
    expect(positions.every((position) => position == Offset(20, 20)), isTrue);
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
    await tester.pumpWidget(tree(SystemMouseCursors.text));
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.text);
    await mouse.moveTo(Offset(150, 20));
    await tester.pump();
    expect(phases.last, 'pointerExit');
    await mouse.moveTo(Offset(20, 20));
    await tester.pumpWidget(tree(SystemMouseCursors.click, disabled: true));
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.forbidden);
    final count = phases.length;
    await mouse.moveTo(Offset(30, 20));
    await tester.pump();
    expect(phases, hasLength(count));
    await tester.pumpWidget(tree(SystemMouseCursors.click));
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
  });

  testWidgets('按下后更换闭包和命中行为仍向新回调释放', (tester) async {
    final calls = <String>[];
    Widget tree(String label, HitTestBehavior behavior) => _shell(
      Div(
        event: Event(
          behavior: behavior,
          onTapDown: (_) => calls.add('$label:down'),
          onTapUp: (_) => calls.add('$label:up'),
          onTap: (_) => calls.add('$label:tap'),
          onTapCancel: (_) => calls.add('$label:cancel'),
        ),
        child: _box(),
      ),
    );
    await tester.pumpWidget(tree('old', .opaque));
    final gesture = await tester.startGesture(Offset(20, 20));
    await tester.pumpWidget(tree('new', .translucent));
    await gesture.up();
    await tester.pump();
    expect(calls, ['old:down', 'new:up', 'new:tap']);
  });

  testWidgets('只有 Hover 或只有光标也能独立工作', (tester) async {
    var hovers = 0;
    await tester.pumpWidget(
      _shell(
        Div(
          event: Event(onPointerHover: (_) => hovers++),
          child: _box(),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: .mouse, pointer: 1);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset(150, 20));
    await mouse.moveTo(Offset(20, 20));
    await tester.pump();
    expect(hovers, 1);
    await tester.pumpWidget(
      _shell(
        Div(
          style: .new(cursor: SystemMouseCursors.click),
          child: _box(),
        ),
      ),
    );
    expect(tester.binding.mouseTracker.debugDeviceActiveCursor(1), SystemMouseCursors.click);
    await mouse.moveTo(Offset(30, 20));
    expect(hovers, 1, reason: '移除回调后不应继续调用旧闭包');
  });

  testWidgets('禁用外层结清已按下后代，且不会穿透到背后', (tester) async {
    final calls = <String>[];
    var behindDowns = 0;
    final child = Div(
      event: Event(
        onPointerDown: (_) => calls.add('pointerDown'),
        onPointerUp: (_) => calls.add('pointerUp'),
        onPointerCancel: (_) => calls.add('pointerCancel'),
        onTapDown: (_) => calls.add('tapDown'),
        onTapUp: (_) => calls.add('tapUp'),
        onTap: (_) => calls.add('tap'),
        onTapCancel: (_) => calls.add('tapCancel'),
      ),
      child: _box(),
    );
    Widget tree(bool disabled) => _shell(
      Stack(
        children: [
          Div(
            event: Event(onPointerDown: (_) => behindDowns++),
            child: Div(
              style: Style(bgColor: Color(0xff112233)),
              child: _box(),
            ),
          ),
          Div(
            disabled: disabled,
            event: Event(onTap: (_) => calls.add('tap')),
            child: child,
          ),
        ],
      ),
    );
    await tester.pumpWidget(tree(false));
    final gesture = await tester.startGesture(Offset(20, 20));
    await tester.pumpWidget(tree(true));
    await gesture.up();
    await tester.pump();
    expect(calls, ['pointerDown', 'tapDown', 'pointerCancel', 'tapCancel']);
    await tester.tapAt(Offset(20, 20));
    expect(calls, hasLength(4));
    expect(behindDowns, 0);
    await tester.pumpWidget(tree(false));
    await tester.tapAt(Offset(20, 20));
    expect(calls.where((phase) => phase == 'tap'), hasLength(2));
  });

  testWidgets('变换后的边界仍允许移出取消、移回复燃', (tester) async {
    final phases = <String>[];
    await tester.pumpWidget(
      _shell(
        Div(
          style: Style(transform: Transform.scale(2), transformOrigin: .topLeft),
          child: Div(
            event: Event(
              onTapDown: (_) => phases.add('tapDown'),
              onTapCancel: (_) => phases.add('tapCancel'),
              onTapUp: (_) => phases.add('tapUp'),
              onTap: (_) => phases.add('tap'),
            ),
            child: _box(),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(Offset(150, 20), kind: .mouse);
    await gesture.moveTo(Offset(250, 20));
    await gesture.moveTo(Offset(150, 20));
    await gesture.up();
    await tester.pump();
    expect(phases, ['tapDown', 'tapCancel', 'tapDown', 'tapUp', 'tap']);
  });

  testWidgets('GlobalKey 重挂保留分发器与当前按压序列', (tester) async {
    final key = GlobalKey();
    final phases = <String>[];
    final event = Event(
      onTapDown: (_) => phases.add('tapDown'),
      onTapCancel: (_) => phases.add('tapCancel'),
      onTapUp: (_) => phases.add('tapUp'),
      onTap: (_) => phases.add('tap'),
    );
    Widget tree(bool left) {
      final div = Div(key: key, event: event, child: _box());
      return _shell(
        Stack(
          children: [
            KeyedSubtree(key: ValueKey('left'), child: left ? div : _box()),
            KeyedSubtree(key: ValueKey('right'), child: left ? _box() : div),
          ],
        ),
      );
    }

    await tester.pumpWidget(tree(true));
    final render = tester.renderObject<RenderBox>(find.byKey(key));
    final dispatcher = EventEngin.of(render)!;
    final gesture = await tester.startGesture(Offset(20, 20));
    await tester.pumpWidget(tree(false));
    expect(tester.renderObject(find.byKey(key)), same(render));
    expect(EventEngin.of(render), same(dispatcher));
    await gesture.up();
    await tester.pump();
    expect(phases, ['tapDown', 'tapUp', 'tap']);
  });

  testWidgets('GlobalKey 重挂到指针之外：保留按压序列，松手只收到取消与抬起', (tester) async {
    final key = GlobalKey();
    final phases = <String>[];
    final event = Event(
      onTapDown: (_) => phases.add('tapDown'),
      onTapCancel: (_) => phases.add('tapCancel'),
      onTapUp: (_) => phases.add('tapUp'),
      onTap: (_) => phases.add('tap'),
    );
    Widget tree(bool left) {
      final div = Div(key: key, event: event, child: _box());
      return _shell(
        Row(
          mainAxisSize: .min,
          children: [
            KeyedSubtree(key: ValueKey('left'), child: left ? div : _box()),
            KeyedSubtree(key: ValueKey('right'), child: left ? _box() : div),
          ],
        ),
      );
    }

    await tester.pumpWidget(tree(true));
    final render = tester.renderObject<RenderBox>(find.byKey(key));
    final dispatcher = EventEngin.of(render)!;
    final gesture = await tester.startGesture(Offset(20, 20));
    await tester.pumpWidget(tree(false));
    expect(tester.renderObject(find.byKey(key)), same(render));
    expect(EventEngin.of(render), same(dispatcher));
    expect(phases, ['tapDown'], reason: '重挂本身不结束按压');
    await gesture.up();
    await tester.pump();
    // 指针没有移动，视图却已不在指针下：松手时按最终位置核对，过期的点击不完成。
    expect(phases, ['tapDown', 'tapCancel', 'tapUp']);

    phases.clear();
    await tester.tap(find.byKey(key));
    await tester.pump();
    expect(phases, ['tapDown', 'tapUp', 'tap']);
  });

  testWidgets('卸载已开始的拖拽只发一次 Cancel 并释放注册', (tester) async {
    final phases = <String>[];
    await tester.pumpWidget(
      _shell(
        Div(
          event: Event(
            config: EventConfig(dragStartDistance: 0),
            onDragStart: (_) => phases.add('dragStart'),
            onDragEnd: (_) => phases.add('dragEnd'),
            onDragCancel: (_) => phases.add('dragCancel'),
          ),
          child: _box(),
        ),
      ),
    );
    final render = tester.renderObject<RenderBox>(find.byType(Div));
    final gesture = await tester.startGesture(Offset(20, 20));
    await gesture.moveBy(Offset(20, 0));
    await tester.pump();
    expect(phases, ['dragStart']);
    await tester.pumpWidget(_shell(TestBox(width: 0, height: 0)));
    expect(phases, ['dragStart', 'dragCancel']);
    expect(EventEngin.of(render), isNull);
    await gesture.up();
    expect(phases, hasLength(2));
  });

  testWidgets('仅监听后代 El 焦点和键盘冒泡，不创建自己的 Focus', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final keys = <String>[];
    final focus = <String>[];
    await tester.pumpWidget(
      _shell(
        Div(
          event: Event(onFocus: (_) => focus.add('parent'), onKeyDown: (_) => keys.add('parent')),
          child: Div(
            focusNode: node,
            event: Event(onFocus: (_) => focus.add('child'), onKeyDown: (_) => keys.add('child')),
            child: TestBox(width: 100, height: 100),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    expect(focus, ['child', 'parent']);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(keys, ['child', 'parent']);
  });
}
