import 'package:core_widgets/cores.dart' show EventEngin, PointerEventDetails;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInput, EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'observer_binding.dart' as observer_binding;
import 'scroll_binding.dart' as scroll_binding;
import 'view_binding.dart' as view_binding;

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

void main() {
  _Binding();
  group('observer_binding', observer_binding.register);
  group('scroll_binding', scroll_binding.register);
  group('view_binding', view_binding.register);

  const point = Offset(44, 44);

  testWidgets('几何查询不派发；一次真实输入按命中顺序交付各盒子的矩阵和位移', (tester) async {
    final downs = <Offset>[], moves = <Offset>[], taps = <Offset>[];
    await tester.pumpWidget(
      EventEngin.root(
        child: _Frame(
          Event(onPointerDown: (e) => downs.add(e.localPosition), onPointerMove: (e) => moves.add(e.localDelta)),
          child: _Leaf(
            Event(
              onPointerDown: (e) => downs.add(e.localPosition),
              onPointerMove: (e) => moves.add(e.localDelta),
              onTap: (e) => taps.add(e.localPosition),
            ),
          ),
        ),
      ),
    );

    final leaf = tester.renderObject<_LeafBox>(find.byType(_Leaf));
    final frame = tester.renderObject<_FrameBox>(find.byType(_Frame));
    final hits = tester.hitTestOnBinding(point).path.map((entry) => entry.target);
    expect(hits, containsAllInOrder([leaf, frame]));
    expect(downs, isEmpty);
    expect(leaf.engin.pointerCount, 0);
    expect(frame.engin.pointerCount, 0);

    final gesture = await tester.startGesture(point);
    expect(downs, [const Offset(12, 8), point]);
    await gesture.moveBy(const Offset(4, 4));
    expect(moves, [const Offset(2, 1), const Offset(4, 4)]);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, [const Offset(14, 9)]);
    expect(leaf.engin.pointerCount, 0);
    expect(frame.engin.pointerCount, 0);
  });

  testWidgets('两个触点各自沿按下时的命中矩阵派发，抬起一个不清空另一条路线', (tester) async {
    final moves = <(int, Offset, Offset)>[];
    await tester.pumpWidget(
      EventEngin.root(
        child: _Frame(
          const Event(),
          child: _Leaf(Event(onPointerMove: (e) => moves.add((e.pointerCount, e.localPosition, e.localDelta)))),
        ),
      ),
    );
    final first = await tester.startGesture(point);
    final frame = tester.renderObject<_FrameBox>(find.byType(_Frame));
    frame.scaleX = 4;
    final second = await tester.startGesture(point);
    await first.moveBy(const Offset(4, 4));
    await second.moveBy(const Offset(4, 4));
    await second.up();
    await first.moveBy(const Offset(4, 4));
    await first.up();
    expect(moves, const [
      (2, Offset(14, 9), Offset(2, 1)),
      (2, Offset(7, 9), Offset(1, 1)),
      (1, Offset(16, 10), Offset(2, 1)),
    ]);
    expect(frame.engin.pointerCount, 0);
  });

  testWidgets('同指拖动内的移动按到达顺序交付，每笔完成后再通知观察者', (tester) async {
    final log = <String>[];
    final send = tester.binding.handlePointerEvent;
    void move(double x) => send(PointerMoveEvent(pointer: 7, position: Offset(x, 44)));
    await tester.pumpWidget(
      EventEngin.root(
        child: _Leaf(
          Event(
            onDragUpdate: (e) {
              log.add('drag ${e.globalX}');
              if (e.globalX == 110) {
                move(120);
                move(130);
              }
              if (e.globalX == 120) move(140);
            },
            onDragEnd: (e) => log.add('end ${e.dragOffset.dx}'),
          ),
        ),
      ),
    );
    addTearDown(
      EventEngin.observe(
        (e) {
          if (e is PointerMoveEvent) log.add('observe ${e.position.dx}');
        },
        viewId: tester.view.viewId,
        pointer: 7,
      ),
    );
    send(const PointerDownEvent(pointer: 7, position: point));
    move(100);
    move(110);
    send(const PointerUpEvent(pointer: 7, position: Offset(141, 44)));
    expect(log, [
      'observe 100.0',
      for (final x in [110, 120, 130, 140]) ...['drag $x.0', 'observe $x.0'],
      'end 41.0',
    ]);
  });

  testWidgets('滚轮回调重入时匹配原事件，内层应答后恢复外层余额，回调结束随即失效', (tester) async {
    final responses = <(int, bool)>[];
    final trace = <bool>[];
    late PointerScrollEvent outer;
    PointerScrollEvent signal(int step) => PointerScrollEvent(
      kind: .mouse,
      position: point,
      scrollDelta: Offset(0, step.toDouble()),
      onRespond: ({required bool allowPlatformDefault}) => responses.add((step, allowPlatformDefault)),
    );
    final inner = signal(10);
    outer = signal(40);
    await tester.pumpWidget(
      EventEngin.root(
        child: _Frame(
          Event(onPointerSignal: (e) => e.consumeAllDelta()),
          child: _Leaf(
            Event(
              onPointerSignal: (e) {
                final input = e.originalEvent as PointerSignalEvent;
                trace.add(identical(EventInput.activeSignal(input), e));
                if (e.delta.dy == 10) {
                  trace.add(EventInput.activeSignal(outer) == null);
                  e.stopPropagation();
                } else {
                  tester.binding.dispatchEvent(inner, tester.hitTestOnBinding(point));
                  trace.add(identical(EventInput.activeSignal(outer), e));
                  e.consumePrimaryDelta(.vertical, 6);
                }
              },
            ),
          ),
        ),
      ),
    );
    await tester.sendEventToBinding(outer);
    expect(trace, [true, true, true, true]);
    expect(responses, [(10, true), (40, false)]);
    expect(EventInput.activeSignal(inner), isNull);
    expect(EventInput.activeSignal(outer), isNull);
  });

  testWidgets('在变换后的按下回调里调用外部拦截，只阻止本指针并保留焦点', (tester) async {
    final stops = <bool>[], parent = <int>[];
    late PointerDownEvent saved;
    await tester.pumpWidget(
      EventEngin.root(
        child: _Frame(
          Event(onPointerDown: (e) => parent.add(e.pointer)),
          child: _Leaf(
            Event(
              onPointerDown: (e) {
                if (e.pointer != 1) return;
                saved = e.originalEvent as PointerDownEvent;
                stops.add(EventEngin.stopPointerDownPropagation(saved));
                stops.add(EventEngin.preservesFocus(saved));
              },
            ),
          ),
        ),
      ),
    );
    final one = await tester.startGesture(point, pointer: 1);
    final two = await tester.startGesture(point, pointer: 2);
    await one.up();
    await two.up();
    expect(stops, [true, true]);
    expect(EventEngin.preservesFocus(saved), isTrue);
    expect(EventEngin.stopPointerDownPropagation(saved), isFalse);
    expect(parent, [2]);
  });

  testWidgets('回调后读取缓存的指针详情，局部位置、位移与余额沿用当时的坐标系', (tester) async {
    late PointerEventDetails saved;
    var origin = const Offset(1, 2);
    await tester.pumpWidget(
      EventEngin.root(
        child: _Frame(const Event(), child: _Leaf(Event(onPointerMove: (e) => saved = e))),
      ),
    );
    final box = tester.renderObject<_LeafBox>(find.byType(_Leaf));
    box.engin.contentOrigin = () => origin;
    final gesture = await tester.startGesture(point);
    await gesture.moveBy(const Offset(4, 4));
    origin = const Offset(10, 20);
    await gesture.up();
    await tester.pumpWidget(const SizedBox.shrink());
    expect(saved.globalPosition, const Offset(48, 48));
    expect(saved.localPosition, const Offset(13, 7));
    expect(saved.originalEvent.localPosition, const Offset(14, 9));
    expect(saved.localDelta, const Offset(2, 1));
    saved.localDelta = Offset.zero;
    expect(saved.remainingLocalDelta, const Offset(2, 1));
    expect(saved.consumeAllDelta(), Offset.zero);
    expect(saved.eagerGesture(), isFalse);
  });

  testWidgets('多层 Move 的详情各自独立：焦点和默认动作向上传播，余额与失效状态不串层', (tester) async {
    final saved = <PointerEventDetails>[];
    await tester.pumpWidget(
      EventEngin.root(
        child: _Frame(
          Event(onPointerMove: saved.add),
          child: _Leaf(
            Event(
              onPointerMove: (e) {
                if (saved.isEmpty) {
                  e
                    ..preserveFocus()
                    ..preventDefault();
                  e.consumeAllDelta();
                }
                saved.add(e);
              },
            ),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(point);
    await finger.moveBy(const Offset(6, 8));
    await finger.moveBy(const Offset(2, 4));
    await finger.up();
    expect(saved.toSet(), hasLength(4));
    expect(saved.map((e) => (e.focusPreserved, e.defaultPrevented)), [
      (true, true),
      (true, true),
      (false, false),
      (false, false),
    ]);
    expect(saved.map((e) => e.remainingDelta), const [Offset.zero, Offset(6, 8), Offset(2, 4), Offset(2, 4)]);
    // 即使父层继承了焦点和默认动作，首次读取仍按各自的命中矩阵展开。
    expect(saved.map((e) => e.localPosition), const [Offset(15, 10), Offset(50, 52), Offset(16, 11), Offset(52, 56)]);
    expect(saved.map((e) => e.remainingLocalDelta), const [Offset.zero, Offset(6, 8), Offset(1, 1), Offset(2, 4)]);
    for (final e in saved) {
      expect(e.consumeAllDelta(), Offset.zero);
      expect(e.eagerGesture(), isFalse);
    }
  });

  testWidgets('同形更新沿用当前按压并调用新闭包，主动取消仅收尾一次', (tester) async {
    final calls = <String>[];
    Widget tree(String name) => EventEngin.root(
      child: _Leaf(
        Event(
          onPointerCancel: (_) => calls.add('$name:rawCancel'),
          onTapDown: (_) => calls.add('$name:down'),
          onTap: (_) => calls.add('$name:tap'),
          onTapCancel: (_) => calls.add('$name:cancel'),
        ),
      ),
    );

    await tester.pumpWidget(tree('old'));
    final leaf = tester.renderObject<_LeafBox>(find.byType(_Leaf));
    final first = await tester.startGesture(point);
    await tester.pumpWidget(tree('new'));
    expect(tester.renderObject(find.byType(_Leaf)), same(leaf));
    await first.up();
    await tester.pump(const Duration(milliseconds: 100));
    expect(calls, ['old:down', 'new:tap']);

    calls.clear();
    final second = await tester.startGesture(point);
    leaf.engin
      ..cancel()
      ..cancel();
    expect(leaf.engin.pointerCount, 0);
    await second.up();
    expect(calls, ['new:down', 'new:rawCancel', 'new:cancel']);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(EventEngin.of(leaf), isNull);
  });

  testWidgets('接管期间不投递给外部 GestureDetector 和 pointerRouter，卸载根后恢复默认输入', (tester) async {
    var official = 0, taps = 0;
    final routed = <PointerEvent>[];
    final router = tester.binding.pointerRouter;
    final record = routed.add;
    router.addGlobalRoute(record);
    addTearDown(() => router.removeGlobalRoute(record));
    Widget detector([Widget? child]) => GestureDetector(behavior: .opaque, onTap: () => official++, child: child);

    await tester.pumpWidget(EventEngin.root(child: detector(_Leaf(Event(onTap: (_) => taps++)))));
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 100));
    expect(taps, 1);
    expect(official, 0);
    expect(routed, isEmpty);

    await tester.pumpWidget(detector());
    await tester.tapAt(point);
    expect(official, 1);
    expect(routed.whereType<PointerDownEvent>(), hasLength(1));
    expect(taps, 1);
  });
}

/// 两种渲染盒仅接入生命周期，不覆写 handleEvent，也不手工派发输入。
mixin _Bound on RenderBox {
  late final EventEngin engin;

  void bind(Event event) => engin = EventEngin(this, event);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    engin.attach();
  }

  @override
  void detach() {
    engin.detach();
    super.detach();
  }

  @override
  void dispose() {
    engin.dispose();
    super.dispose();
  }
}

class const _Leaf(final Event event) extends LeafRenderObjectWidget {
  @override
  _LeafBox createRenderObject(BuildContext context) => _LeafBox()..bind(event);

  @override
  void updateRenderObject(BuildContext context, _LeafBox renderObject) => renderObject.engin.event = event;
}

class _LeafBox extends RenderBox with _Bound {
  @override
  void performLayout() => size = constraints.biggest;

  @override
  bool hitTestSelf(Offset position) => true;
}

class const _Frame(final Event event, {required super.child}) extends SingleChildRenderObjectWidget {
  @override
  _FrameBox createRenderObject(BuildContext context) => _FrameBox()..bind(event);

  @override
  void updateRenderObject(BuildContext context, _FrameBox renderObject) => renderObject.engin.event = event;
}

class _FrameBox extends RenderProxyBox with _Bound {
  double scaleX = 2;

  /// 只在命中路径引入变换；若实现退回 globalToLocal，子盒会错误地读到父盒坐标。
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintTransform(
    transform: Matrix4.diagonal3Values(scaleX, 4, 1)..setTranslationRaw(20, 12, 0),
    position: position,
    hitTest: (result, local) => child!.hitTest(result, position: local),
  );
}
