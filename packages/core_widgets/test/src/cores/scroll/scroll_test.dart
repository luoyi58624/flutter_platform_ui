import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _innerKey = ValueKey('inner');

GlobalKey<ScrollState> _controller() {
  final controller = GlobalKey<ScrollState>();
  return controller;
}

// 关闭越界指示与滚动条，测试只观察滚动位置本身。
Widget _app(Widget child) => Directionality(
  textDirection: .ltr,
  child: ScrollConfiguration(
    behavior: ScrollBehavior().copyWith(overscroll: false, scrollbars: false),
    child: Div(
      style: .new(alignment: .center),
      child: SizedBox(width: 300, height: 400, child: child),
    ),
  ),
);

Widget _box(double extent, {Axis axis = .vertical, Widget? child}) => SizedBox(
  child: Div(
    style: .new(width: axis == .horizontal ? extent : null, height: axis == .vertical ? extent : null),
    child: child,
  ),
);

// 外层视口 400、可滚 1300；内层视口 300、可滚 600。
Widget _nested(
  GlobalKey<ScrollState>? outer,
  GlobalKey<ScrollState>? inner, {
  ScrollPhysics? outerPhysics,
  bool innerReverse = false,
}) => _app(
  Scroll(
    key: outer,
    physics: outerPhysics ?? .clamp,
    children: [
      _box(200),
      _box(
        300,
        child: KeyedSubtree(
          key: _innerKey,
          child: Scroll(key: inner, reverse: innerReverse, physics: .clamp, children: [_box(900)]),
        ),
      ),
      _box(1200),
    ],
  ),
);

// 每笔 moveBy 都产生更新；同样的事件在基础滚动视口 下也会消费第一笔 30px。
Future<TestGesture> _drag(WidgetTester tester, List<double> steps, {Axis axis = .vertical, Finder? on}) async {
  final gesture = await tester.startGesture(tester.getCenter(on ?? find.byKey(_innerKey)));
  for (final step in steps) {
    await gesture.moveBy(axis == .vertical ? .new(0, step) : .new(step, 0));
    await tester.pump();
  }
  return gesture;
}

Future<void> _release(WidgetTester tester, TestGesture gesture) async {
  await gesture.up();
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

// 行程 50 的折叠头：手指上推先收起，正文回到顶部后的下拉余量再展开。
class _Header extends NestedScrollParent {
  double collapsed = 0;
  double? releaseVelocity;
  final log = <String>[];

  @override
  void onNestedScrollStart(Axis axis, ScrollDeltaSource source) => log.add('start');

  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    if (delta >= 0) return 0;
    final taken = math.min(-delta, 50 - collapsed);
    collapsed += taken;
    return -taken;
  }

  @override
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) {
    if (unconsumed <= 0) return 0;
    final taken = math.min(unconsumed, collapsed);
    collapsed -= taken;
    return taken;
  }

  @override
  double onNestedPreFling(double velocity) {
    log.add('fling');
    releaseVelocity = velocity;
    return velocity;
  }

  @override
  void onNestedScrollCancel() => log.add('cancel');

  @override
  void onNestedScrollEnd() => log.add('end');
}

// 视口 400、可滚 800 的单层滚动，外面包一个折叠头协作方。
Widget _withHeader(_Header header, GlobalKey<ScrollState> controller) => _app(
  NestedScroll(
    parent: header,
    child: Scroll(key: controller, physics: .clamp, children: [_box(1200)]),
  ),
);

void main() {
  group('独立滚动输入', () {
    testWidgets('不构建官方手势宿主，基础视口响应完整的起始位移', (tester) async {
      final controller = _controller();
      await tester.pumpWidget(_app(Scroll(key: controller, physics: .clamp, children: [_box(1200)])));
      expect(find.byType(Scrollable), findsNothing);
      final gesture = await _drag(tester, [-30, -20, -20], on: find.byType(Scroll));
      expect(controller.currentState!.offset, closeTo(70, 0.01));
      await _release(tester, gesture);
    });
  });

  group('默认构造', () {
    testWidgets('直接排列 children，撑满交叉轴并应用内边距与间距', (tester) async {
      final controller = _controller();
      final first = ValueKey('first');
      final second = ValueKey('second');
      await tester.pumpWidget(
        _app(
          Scroll(
            key: controller,
            physics: .clamp,
            padding: const .all(10),
            spacing: 20,
            children: [
              Div(key: first, style: .new(height: 300)),
              Div(key: second, style: .new(height: 300)),
              Div(style: .new(height: 300)),
            ],
          ),
        ),
      );

      expect(tester.getSize(find.byKey(first)).width, 280);
      expect(tester.getTopLeft(find.byKey(second)).dy - tester.getBottomLeft(find.byKey(first)).dy, 20);
      // 头尾留白随正文滚动，内容总长 10 + 300 + 20 + 300 + 20 + 300 + 10。
      expect(controller.currentState!.viewportDimension, 400);
      expect(controller.currentState!.maxScrollExtent, 560);

      final gesture = await _drag(tester, [-30, -20, -20], on: find.byType(Scroll));
      expect(controller.currentState!.offset, closeTo(70, 0.01));
      await _release(tester, gesture);
    });
  });

  group('协作方', () {
    testWidgets('拖动先由协作方消费，余量进入正文', (tester) async {
      final header = _Header();
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));

      final gesture = await _drag(tester, [-30, -20, -20, -20], on: find.byType(Scroll));
      expect(header.collapsed, 50);
      expect(controller.currentState!.offset, closeTo(40, 0.01));
      await _release(tester, gesture);
    });

    testWidgets('正文到边界后的余量交给协作方', (tester) async {
      final header = _Header()..collapsed = 50;
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));
      controller.currentState!.jumpTo(30);
      await tester.pump();

      final gesture = await _drag(tester, [30, 20, 20, 20], on: find.byType(Scroll));
      expect(controller.currentState!.offset, 0);
      expect(header.collapsed, closeTo(0, 0.01));
      await _release(tester, gesture);
    });

    testWidgets('开始、松手速度、结束依次通知，慢拖松手也交接', (tester) async {
      final header = _Header();
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));

      final gesture = await _drag(tester, [-30, -20], on: find.byType(Scroll));
      expect(header.log, ['start']);
      await _release(tester, gesture);
      expect(header.log, ['start', 'fling', 'end']);
      expect(header.releaseVelocity, isNotNull);
    });

    testWidgets('PointerCancel 只通知一次取消，正文保留与无协作方相同的惯性', (tester) async {
      Future<double> cancel(GlobalKey<ScrollState> controller, Widget child) async {
        await tester.pumpWidget(child);
        final drag = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
        const step = Duration(milliseconds: 8);
        for (var i = 1; i <= 6; i++) {
          await drag.moveBy(const .new(0, -20), timeStamp: step * i);
          await tester.pump(step);
        }
        await drag.cancel(timeStamp: step * 7);
        final before = controller.currentState!.offset;
        await tester.pump();
        await tester.pump(const .new(milliseconds: 80));
        return controller.currentState!.offset - before;
      }

      final baseline = _controller();
      final inertia = await cancel(baseline, _app(Scroll(key: baseline, physics: .clamp, children: [_box(1200)])));
      expect(inertia, isPositive);
      final header = _Header()..collapsed = 50; // 页头已收满，不消费位移。
      final controller = _controller();
      expect(await cancel(controller, _withHeader(header, controller)), closeTo(inertia, 0.01));
      expect(header.log, ['start', 'cancel', 'end']);
    });

    testWidgets('直接取消拖动 只通知一次取消，不交接松手速度', (tester) async {
      final header = _Header();
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));
      final touch = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
      await touch.moveBy(const .new(0, -30));
      await touch.cancel();
      await tester.pumpAndSettle();
      expect(header.log, ['start', 'cancel', 'end']);
    });

    testWidgets('惯性位移继续先经过协作方', (tester) async {
      final header = _Header();
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));

      // 真实采样的短甩：前段小于 50px，必须由释放后继续运行的惯性补足。
      final drag = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
      for (var i = 1; i <= 6; i++) {
        await drag.moveBy(.new(0, -7), timeStamp: .new(milliseconds: i * 6));
        await tester.pump(.new(milliseconds: 6));
      }
      expect(header.collapsed, lessThan(50));
      await drag.up(timeStamp: .new(milliseconds: 40));
      await tester.pump();
      expect(header.releaseVelocity, lessThan(0), reason: '短甩释放时应该传递真实速度');
      await tester.pumpAndSettle();

      expect(header.releaseVelocity, lessThan(0), reason: '协作方收到的是手指方向的速度');
      expect(header.collapsed, closeTo(50, 0.001));
      expect(controller.currentState!.offset, greaterThan(0), reason: '协作方收满后惯性继续推动正文');
      expect(header.log, ['start', 'fling', 'end']);
    });

    testWidgets('正文已经在顶部时，向下短甩仍可用同一次惯性展开页头', (tester) async {
      final header = _Header()..collapsed = 50;
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));
      final drag = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
      for (var i = 1; i <= 6; i++) {
        await drag.moveBy(.new(0, 7), timeStamp: .new(milliseconds: i * 6));
        await tester.pump(.new(milliseconds: 6));
      }
      expect(header.collapsed, inExclusiveRange(0, 50));
      expect(controller.currentState!.offset, 0);
      await drag.up(timeStamp: .new(milliseconds: 40));
      await tester.pumpAndSettle();
      expect(header.releaseVelocity, greaterThan(0));
      expect(header.collapsed, closeTo(0, 0.001));
      expect(controller.currentState!.offset, 0);
    });

    testWidgets('页头惯性运行中执行 jumpTo 必须接管活动，旧弹道不得回写正文', (tester) async {
      final header = _Header();
      final controller = _controller();
      await tester.pumpWidget(_withHeader(header, controller));
      final drag = await tester.startGesture(tester.getCenter(find.byType(Scroll)));
      for (var i = 1; i <= 6; i++) {
        await drag.moveBy(.new(0, -7), timeStamp: .new(milliseconds: i * 6));
        await tester.pump(.new(milliseconds: 6));
      }
      await drag.up(timeStamp: .new(milliseconds: 40));
      await tester.pump(.new(milliseconds: 16));
      controller.currentState!.jumpTo(200);
      await tester.pumpAndSettle();
      expect(controller.currentState!.offset, closeTo(200, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('内层把手势交给外层后，内外层之间的协作方不参与', (tester) async {
      final header = _Header();
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(
        _app(
          Scroll(
            key: outer,
            physics: .clamp,
            children: [
              _box(200),
              _box(
                300,
                child: NestedScroll(
                  parent: header,
                  child: KeyedSubtree(
                    key: _innerKey,
                    child: Scroll(key: inner, physics: .clamp, children: [_box(900)]),
                  ),
                ),
              ),
              _box(1200),
            ],
          ),
        ),
      );
      outer.currentState!.jumpTo(120);
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(outer.currentState!.offset, closeTo(160, 0.01));
      expect(header.log, isEmpty);
      expect(header.collapsed, 0);
      await _release(tester, gesture);
    });
  });

  group('同轴嵌套接力', () {
    testWidgets('内层起手贴尾部边界，拖动由外层接力', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner));
      outer.currentState!.jumpTo(120);
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, 600);
      expect(outer.currentState!.offset, closeTo(160, 0.01));
      await _release(tester, gesture);
      expect(inner.currentState!.offset, 600);
    });

    testWidgets('内层起手贴头部边界，拖动由外层接力', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner));
      outer.currentState!.jumpTo(120);
      await tester.pump();

      final gesture = await _drag(tester, [30, 20, 20]);
      expect(inner.currentState!.offset, 0);
      expect(outer.currentState!.offset, closeTo(80, 0.01));
      await _release(tester, gesture);
    });

    testWidgets('不传控制器也能接力', (tester) async {
      await tester.pumpWidget(_nested(null, null));
      final outer = tester.state<ScrollState>(find.byType(Scroll).first);
      final inner = tester.state<ScrollState>(find.byType(Scroll).last);
      outer.jumpTo(120);
      inner.jumpTo(inner.maxScrollExtent);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.offset, 600);
      expect(outer.offset, closeTo(160, 0.01));
      await _release(tester, gesture);
    });

    testWidgets('途中撞边界锁定在内层，新手势才交给外层', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner));
      outer.currentState!.jumpTo(120);
      inner.currentState!.jumpTo(500);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, closeTo(540, 0.01));
      expect(outer.currentState!.offset, 120);

      await gesture.moveBy(.new(0, -90));
      await tester.pump();
      expect(inner.currentState!.offset, 600);
      expect(outer.currentState!.offset, 120, reason: '撞边界的余量不能写入外层');

      await gesture.moveBy(.new(0, -30));
      await tester.pump();
      expect(outer.currentState!.offset, 120, reason: '同一手势的后续输入也不能交给外层');

      await gesture.moveBy(.new(0, 25));
      await tester.pump();
      expect(inner.currentState!.offset, closeTo(575, 0.01), reason: '回拖仍归内层');
      expect(outer.currentState!.offset, 120);
      await _release(tester, gesture);

      inner.currentState!.jumpTo(600);
      await tester.pump();
      final next = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, 600);
      expect(outer.currentState!.offset, closeTo(160, 0.01));
      await _release(tester, next);
    });

    testWidgets('内层惯性撞边界不移动外层', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner));
      outer.currentState!.jumpTo(120);
      inner.currentState!.jumpTo(440);
      await tester.pump();

      var outerMoved = false;
      outer.currentState!.offsetListenable.addListener(() => outerMoved = true);
      // 拖动段最多走 120，离边界还有余量，边界只能由释放后的惯性到达。
      await tester.fling(find.byKey(_innerKey), .new(0, -120), 2000);
      await tester.pumpAndSettle();

      expect(inner.currentState!.offset, 600);
      expect(outerMoved, isFalse);
      expect(outer.currentState!.offset, 120);
    });

    testWidgets('外层接力后的释放惯性属于外层', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner));
      outer.currentState!.jumpTo(120);
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();

      await tester.fling(find.byKey(_innerKey), .new(0, -120), 2000);
      await tester.pumpAndSettle();

      expect(inner.currentState!.offset, 600);
      expect(outer.currentState!.offset, greaterThan(260), reason: '外层应继续走完释放惯性');
    });

    testWidgets('内层 reverse 时各层按自己的方向判定', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner, innerReverse: true));
      outer.currentState!.jumpTo(120);
      await tester.pump();

      // 反向内层的 0 在视觉底部，手指上推已无余量，应由外层前进。
      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, 0);
      expect(outer.currentState!.offset, closeTo(160, 0.01));
      await _release(tester, gesture);

      final next = await _drag(tester, [30, 20, 20]);
      expect(inner.currentState!.offset, closeTo(40, 0.01));
      expect(outer.currentState!.offset, closeTo(160, 0.01));
      await _release(tester, next);
    });
  });

  group('接力边界', () {
    testWidgets('禁止用户滚动的外层不会被接力', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(_nested(outer, inner, outerPhysics: .locked));
      outer.currentState!.jumpTo(120);
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, 600);
      expect(outer.currentState!.offset, 120);
      await _release(tester, gesture);
      expect(outer.currentState!.offset, 120);
    });

    testWidgets('异轴外层不会被接力', (tester) async {
      final outer = _controller();
      final inner = _controller();
      await tester.pumpWidget(
        _app(
          Scroll(
            key: outer,
            scrollAxis: .horizontal,
            physics: .clamp,
            children: [
              _box(
                300,
                axis: .horizontal,
                child: KeyedSubtree(
                  key: _innerKey,
                  child: Scroll(key: inner, physics: .clamp, children: [_box(900)]),
                ),
              ),
              _box(1200, axis: .horizontal),
            ],
          ),
        ),
      );
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();
      final edge = inner.currentState!.offset;

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, edge);
      expect(outer.currentState!.offset, 0);
      await _release(tester, gesture);
    });

    // 中层视口 350、可滚 550，内层排在中层末尾；外层可滚 1250。
    Widget threeLevels(GlobalKey<ScrollState> outer, GlobalKey<ScrollState> middle, GlobalKey<ScrollState> inner) =>
        _app(
          Scroll(
            key: outer,
            physics: .clamp,
            children: [
              _box(100),
              _box(
                350,
                child: Scroll(
                  key: middle,
                  physics: .clamp,
                  children: [
                    _box(600),
                    _box(
                      300,
                      child: KeyedSubtree(
                        key: _innerKey,
                        child: Scroll(key: inner, physics: .clamp, children: [_box(900)]),
                      ),
                    ),
                  ],
                ),
              ),
              _box(1200),
            ],
          ),
        );

    testWidgets('三级嵌套先交给仍可滚动的中层', (tester) async {
      final outer = _controller();
      final middle = _controller();
      final inner = _controller();
      await tester.pumpWidget(threeLevels(outer, middle, inner));
      middle.currentState!.jumpTo(500);
      await tester.pump();
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, 600);
      expect(middle.currentState!.offset, closeTo(540, 0.01));
      expect(outer.currentState!.offset, 0);
      await _release(tester, gesture);
    });

    testWidgets('三级嵌套中层也贴边时交给最外层', (tester) async {
      final outer = _controller();
      final middle = _controller();
      final inner = _controller();
      await tester.pumpWidget(threeLevels(outer, middle, inner));
      middle.currentState!.jumpTo(middle.currentState!.maxScrollExtent);
      await tester.pump();
      inner.currentState!.jumpTo(inner.currentState!.maxScrollExtent);
      await tester.pump();

      final gesture = await _drag(tester, [-30, -20, -20]);
      expect(inner.currentState!.offset, 600);
      expect(middle.currentState!.offset, 550);
      expect(outer.currentState!.offset, closeTo(40, 0.01));
      await _release(tester, gesture);
    });
  });

  group('外部状态键', () {
    testWidgets('更换 Key 后明确传入旧偏移，新旧 State 独立', (tester) async {
      final first = _controller();
      final second = _controller();
      Widget page(GlobalKey<ScrollState> controller, {double initialPixels = 0}) =>
          _app(Scroll(key: controller, initialPixels: initialPixels, physics: .clamp, children: [_box(1200)]));

      await tester.pumpWidget(page(first));
      first.currentState!.jumpTo(80);
      await tester.pumpWidget(page(second, initialPixels: first.currentState!.offset));

      expect(first.currentState, isNull);
      expect(second.currentState, isNotNull);
      expect(second.currentState!.offset, 80);
    });

    testWidgets('初始偏移生效', (tester) async {
      final controller = GlobalKey<ScrollState>();
      await tester.pumpWidget(
        _app(Scroll(initialPixels: 150, key: controller, physics: .clamp, children: [_box(1200)])),
      );
      expect(controller.currentState!.offset, 150);
    });
  });
}
