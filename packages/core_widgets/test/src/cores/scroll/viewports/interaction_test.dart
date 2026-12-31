import 'package:core_widgets/base_widgets.dart' show Table, TableController;
import 'package:core_widgets/cores.dart'
    show
        AndroidRefresher,
        IosRefresher,
        Refresher,
        Div,
        SelectionArea,
        EventEngin,
        NoScrollbar,
        Scroll,
        ScrollPhysics,
        ScrollState,
        Scrollbar,
        SelectionController;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show BoxParentData, PipelineOwner, RenderShiftedBox;
import 'package:flutter/semantics.dart' show SemanticsAction, SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

import '../../selection/support/el_test_app.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

/// 与单盒对照的普通业务视口：只用公开 State，不借用内核的视口或位置对象。
class _Window extends SingleChildRenderObjectWidget {
  const _Window(this.scroll, {super.key, required super.child});
  final ScrollState scroll;

  @override
  _RenderWindow createRenderObject(BuildContext context) => _RenderWindow(scroll);

  @override
  void updateRenderObject(BuildContext context, _RenderWindow renderObject) => renderObject.bind(scroll);
}

class _RenderWindow extends RenderShiftedBox {
  _RenderWindow(this._scroll) : super(null);
  ScrollState _scroll;

  void bind(ScrollState scroll) {
    if (_scroll == scroll) return;
    if (attached) _scroll.offset2DListenable.removeListener(_move);
    _scroll = scroll;
    if (attached) _scroll.offset2DListenable.addListener(_move);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll.offset2DListenable.addListener(_move);
  }

  @override
  void detach() {
    _scroll.offset2DListenable.removeListener(_move);
    super.detach();
  }

  /// RenderShiftedBox 的绘制、命中和坐标变换共用这一份偏移。
  void _project() => (child!.parentData! as BoxParentData).offset = -_scroll.offset2D;

  void _move() {
    _project();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final cross = _scroll.axisDirectionOf(.horizontal) != null;
    child!.layout(cross ? const BoxConstraints() : constraints.widthConstraints(), parentUsesSize: true);
    _scroll.applyDimensions(viewportSize: size, contentSize: child!.size);
    _project();
  }
}

void main() {
  _Binding();
  const key = ValueKey('content');
  final body = find.byKey(key);
  final view = find.byType(Scroll).first;
  ScrollState state(WidgetTester tester) => tester.state<ScrollState>(view);
  Offset origin(WidgetTester tester) => tester.getTopLeft(body) - tester.getTopLeft(view);

  Widget frame(Widget child) => Center(child: SizedBox(width: 300, height: 200, child: child));
  Widget host(Widget child) => EventEngin.root(
    child: Directionality(textDirection: .ltr, child: frame(child)),
  );

  SemanticsNode scrollNode(WidgetTester tester) {
    final nodes = <SemanticsNode>[];
    void visit(SemanticsNode node) {
      if (node.getSemanticsData().scrollPosition != null) nodes.add(node);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.binding.renderViews.single.debugSemantics!);
    return nodes.single;
  }

  Future<void> perform(WidgetTester tester, SemanticsAction action) async {
    final node = scrollNode(tester);
    expect(node.getSemanticsData().hasAction(action), isTrue);
    tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(node.id, action);
    await tester.pumpAndSettle();
  }

  testWidgets('混排双轴在 RTL 与反向下各自沿实际方向翻页，端点只撤回本轴动作', (tester) async {
    await tester.pumpWidget(
      host(
        Directionality(
          textDirection: .rtl,
          child: Scroll(
            overflowX: true,
            reverse: true,
            physics: .clamp,
            scrollbar: const NoScrollbar(),
            children: const [SizedBox(key: key, width: 500, height: 800)],
          ),
        ),
      ),
    );
    final before = origin(tester);
    final initial = scrollNode(tester).getSemanticsData();
    expect(initial.hasAction(.scrollLeft), isFalse);
    expect(initial.hasAction(.scrollUp), isFalse);
    await perform(tester, .scrollRight);
    expect(state(tester).offset2D, const Offset(200, 0));
    expect(origin(tester), before + const .new(200, 0));
    final end = scrollNode(tester).getSemanticsData();
    expect(end.hasAction(.scrollRight), isFalse);
    expect(end.scrollPosition, 0);
    await perform(tester, .scrollDown);
    expect(state(tester).offset2D, const Offset(200, 160));
    expect(origin(tester), before + const .new(200, 160));
    await perform(tester, .scrollLeft);
    expect(state(tester).offset2D, const Offset(0, 160));
    await perform(tester, .scrollUp);
    expect(origin(tester), before);
  });

  testWidgets('横向主轴反向时，副轴仍按自身窗口高度上下翻页', (tester) async {
    await tester.pumpWidget(
      host(
        const Scroll.single(
          scrollAxis: .horizontal,
          reverse: true,
          overflowY: true,
          physics: .clamp,
          scrollbar: NoScrollbar(),
          child: SizedBox(key: key, width: 900, height: 600),
        ),
      ),
    );
    await perform(tester, .scrollUp);
    expect(state(tester).offset2D, const Offset(0, 160));
    await perform(tester, .scrollRight);
    expect(state(tester).offset2D, const Offset(240, 160));
    await perform(tester, .scrollDown);
    expect(state(tester).offset2D, const Offset(240, 0));
    expect(scrollNode(tester).getSemanticsData().hasAction(.scrollDown), isFalse);
  });

  testWidgets('表格读屏横移只移动中间列，左右固定列保持原位', (tester) async {
    final controller = TableController(
      rowKey: 'id',
      data: [
        {'id': 1},
      ],
      columns: [
        .new(title: '左', key: 'l', width: 60, fixed: .left, slotBuilder: (_, _) => 'left'),
        .new(title: '中', key: 'm', width: 320, slotBuilder: (_, _) => 'middle'),
        .new(title: '右', key: 'r', width: 60, fixed: .right, slotBuilder: (_, _) => 'right'),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MediaQuery(
        data: const .new(),
        child: host(Table(controller: controller)),
      ),
    );
    double x(String label) => tester.getTopLeft(find.byWidgetPredicate((w) => w is Div && w.child == label)).dx;
    final left = x('left'), middle = x('middle'), right = x('right');
    await perform(tester, .scrollLeft);
    expect(state(tester).offset2D, const Offset(140, 0));
    expect((x('left'), x('middle'), x('right')), (left, middle - 140, right));
    expect(scrollNode(tester).getSemanticsData().hasAction(.scrollLeft), isFalse);
    await perform(tester, .scrollRight);
    expect(x('middle'), middle);
  });

  for (final mode in ['list', 'single', 'viewport']) {
    Widget page({bool hidden = false, int? count, ScrollPhysics? physics}) {
      const item = SizedBox(key: key, width: 800, height: 1500);
      Widget hide(BuildContext _, Widget _) => const SizedBox.shrink();
      final builder = hidden ? hide : null;
      return host(switch (mode) {
        'list' => Scroll(
          overflowX: true,
          builder: builder,
          physics: physics,
          semanticChildCount: count,
          children: const [item],
        ),
        'single' => Scroll.single(
          overflowX: true,
          builder: builder,
          physics: physics,
          semanticChildCount: count,
          child: item,
        ),
        _ => Scroll.viewport(
          overflowX: true,
          builder: builder,
          physics: physics,
          semanticChildCount: count,
          viewportBuilder: (_, scroll) => _Window(scroll, child: item),
        ),
      });
    }

    testWidgets('$mode 正文和尺寸不变时读屏条目数跟随配置更新和撤销', (tester) async {
      await tester.pumpWidget(page(count: 3));
      expect(scrollNode(tester).getSemanticsData().scrollChildCount, 3);
      await tester.pumpWidget(page(count: 7));
      expect(scrollNode(tester).getSemanticsData().scrollChildCount, 7);
      await tester.pumpWidget(page());
      expect(scrollNode(tester).getSemanticsData().scrollChildCount, mode == 'list' ? 1 : null);
    });

    testWidgets('$mode 动态锁定撤销双轴读屏动作，允许程序定位，解锁后恢复', (tester) async {
      const actions = <SemanticsAction>[.scrollUp, .scrollDown, .scrollLeft, .scrollRight];
      await tester.pumpWidget(page(physics: .bounce));
      final scroll = state(tester);
      await scroll.scrollTo(x: 40, y: 90);
      await tester.pump();
      expect(actions.every(scrollNode(tester).getSemanticsData().hasAction), isTrue);

      await tester.pumpWidget(page(physics: .locked));
      expect(actions.where(scrollNode(tester).getSemanticsData().hasAction), isEmpty);
      scroll.jumpTo(100);
      await tester.pump();
      expect(scroll.offset, 100);
      await tester.pumpWidget(page(physics: .bounce));
      expect(actions.every(scrollNode(tester).getSemanticsData().hasAction), isTrue);
      await perform(tester, .scrollUp);
      expect(scroll.offset, 260);
    });

    testWidgets('$mode 锁定后尚未提交新语义树时拒绝旧读屏动作', (tester) async {
      await tester.pumpWidget(page(physics: .bounce));
      final node = scrollNode(tester);
      expect(node.getSemanticsData().hasAction(.scrollUp), isTrue);
      await tester.pumpWidget(page(physics: .locked), phase: .layout);
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(node.id, .scrollUp);
      await tester.pumpAndSettle();
      expect(state(tester).offset, 0);
    });

    testWidgets('$mode 首次添加 builder 就撤下正文时，两轴当帧失效且不接受隐藏定位', (tester) async {
      await tester.pumpWidget(page());
      final scroll = state(tester);
      await scroll.scrollTo(x: 40, y: 90);
      final motion = scroll.animateTo(590, duration: const .new(seconds: 1), curve: Curves.linear);
      await tester.pump();
      await tester.pump(const .new(milliseconds: 100));
      final before = scroll.offset2D;
      expect(before, const Offset(40, 140));

      await tester.pumpWidget(page(hidden: true));
      expect(state(tester), same(scroll));
      expect(scroll.hasDimensions, isFalse);
      expect(scroll.dimensions.value, isNull);
      expect(scroll.dimensionsOf(.horizontal), isNull);
      expect(scroll.isScrolling.value, isFalse);
      await motion;
      scroll.jumpTo(500);
      await scroll.scrollTo(x: 200);
      expect(scroll.offset2D, before);

      await tester.pumpWidget(page());
      expect(scroll.offset2D, before);
      expect(origin(tester), -before);
    });
  }

  testWidgets('换窗只撤销本层指针，保留祖先点击、长按、起拖候选及主焦点按键', (tester) async {
    var taps = 0, holds = 0, drags = 0;
    const item = SizedBox(height: 1500);
    Widget layout(bool single) => host(
      Div(
        event: .new(onTap: (_) => taps++, onLongPress: (_) => holds++, onVerticalDragUpdate: (_) => drags++),
        child: single
            ? const Scroll.single(primary: true, physics: .clamp, scrollbar: NoScrollbar(), child: item)
            : const Scroll(primary: true, physics: .clamp, scrollbar: NoScrollbar(), children: [item]),
      ),
    );
    await tester.pumpWidget(layout(false));
    final center = tester.getCenter(view);
    final focus = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.focusNode != null)).focusNode!;
    final tap = await tester.startGesture(center);
    focus.requestFocus();
    await tester.pump();
    await tester.pumpWidget(layout(true));
    expect(focus.hasFocus, isTrue);
    await tap.up();
    expect(taps, 1);
    await tester.pump(kDoubleTapTimeout);
    final hold = await tester.startGesture(center);
    await tester.pumpWidget(layout(false));
    await tester.pump(kLongPressTimeout);
    await hold.up();
    expect(holds, 1);
    final drag = await tester.startGesture(center);
    await tester.pumpWidget(layout(true));
    await drag.moveBy(const .new(0, -50));
    await drag.moveBy(const .new(0, -30));
    await drag.up();
    expect(drags, isPositive);
    expect(state(tester).offset, 0);
    expect(focus.hasFocus, isTrue);
    await tester.sendKeyEvent(.arrowDown);
    await tester.pumpAndSettle();
    expect(state(tester).offset, 50);
  });

  testWidgets('换窗时旧指仍在拖动，新指可以立即起拖且抬起不把控制权交还旧指', (tester) async {
    final k = GlobalKey<ScrollState>();
    const item = SizedBox(height: 1500);
    await tester.pumpWidget(
      host(Scroll(key: k, physics: .clamp, scrollbar: const NoScrollbar(), children: const [item])),
    );
    final scroll = state(tester);
    final center = tester.getCenter(view);
    final old = await tester.startGesture(center);
    await old.moveBy(const .new(0, -50));
    await old.moveBy(const .new(0, -30));
    expect(scroll.offset, isPositive);
    await tester.pumpWidget(host(Scroll.single(key: k, physics: .clamp, scrollbar: const NoScrollbar(), child: item)));
    final before = scroll.offset;
    final fresh = await tester.startGesture(center + const .new(40, 0));
    await fresh.moveBy(const .new(0, -50));
    await fresh.moveBy(const .new(0, -40));
    final moved = scroll.offset;
    await fresh.up();
    await tester.pumpAndSettle();
    final active = scroll.isScrolling.value;
    await old.moveBy(const .new(0, -60));
    await old.up();
    await tester.pumpAndSettle();
    expect(moved, greaterThan(before));
    expect(active, isFalse);
    expect(scroll.offset, moved);
  });

  for (final replaceRoot in [false, true]) {
    for (final started in [false, true]) {
      testWidgets('同一 State ${replaceRoot ? "自定义换根" : "混排切单盒"} 失效旧双指，允许新按压 started=$started', (tester) async {
        final k = GlobalKey<ScrollState>();
        const item = SizedBox(key: key, height: 1500);
        Widget layout(bool swapped) => host(
          replaceRoot
              ? Scroll.viewport(
                  key: k,
                  viewportBuilder: (_, scroll) => _Window(scroll, key: ValueKey(swapped), child: item),
                  physics: .clamp,
                  scrollbar: const NoScrollbar(),
                )
              : swapped
              ? Scroll.single(key: k, physics: .clamp, scrollbar: const NoScrollbar(), child: item)
              : Scroll(key: k, physics: .clamp, scrollbar: const NoScrollbar(), children: const [item]),
        );
        await tester.pumpWidget(layout(false));
        final scroll = state(tester);
        final center = tester.getCenter(view);
        final first = await tester.startGesture(center);
        if (started) {
          await first.moveBy(const .new(0, -50));
          await first.moveBy(const .new(0, -30));
          expect(scroll.offset, isPositive);
        }
        final second = await tester.startGesture(center + const .new(40, 0));
        await tester.pumpWidget(layout(true));
        expect(state(tester), same(scroll));
        final baseline = scroll.offset;
        await second.moveBy(const .new(0, -50));
        await second.moveBy(const .new(0, -70));
        await second.up();
        await first.moveBy(const .new(0, -40));
        await first.moveBy(const .new(0, -60));
        final moved = scroll.offset;
        await first.cancel();
        await tester.pumpAndSettle();
        expect(moved, baseline);
        expect(scroll.offset, baseline);
        expect(scroll.isScrolling.value, isFalse);
        await tester.drag(view, const .new(0, -80));
        await tester.pumpAndSettle();
        expect(scroll.offset, greaterThan(baseline));
        expect(origin(tester).dy, -scroll.offset);
      });
    }
  }

  for (final custom in [false, true]) {
    final mode = custom ? 'viewport' : 'single';
    Scroll page({
      Widget child = const SizedBox(key: key, width: 600, height: 1000),
      bool both = true,
      bool primary = false,
      bool bounce = false,
      bool keep = true,
      String? restorationId,
      Refresher? refresher,
      Future<void> Function()? onRefresh,
      Scrollbar bar = const NoScrollbar(),
    }) => custom
        ? Scroll.viewport(
            viewportBuilder: (_, scroll) => _Window(scroll, child: child),
            overflowX: both,
            primary: primary,
            physics: bounce ? .bounce : .clamp,
            dragStartBehavior: .down,
            scrollbar: bar,
            keepOffset: keep,
            restorationId: restorationId,
            refresher: refresher,
            onRefresh: onRefresh,
          )
        : Scroll.single(
            overflowX: both,
            primary: primary,
            physics: bounce ? .bounce : .clamp,
            dragStartBehavior: .down,
            scrollbar: bar,
            keepOffset: keep,
            restorationId: restorationId,
            refresher: refresher,
            onRefresh: onRefresh,
            child: child,
          );

    testWidgets('Scroll.$mode 只有副轴溢出时仍能读屏翻页，末页夹断并移除前进动作', (tester) async {
      await tester.pumpWidget(host(page(child: const SizedBox(key: key, width: 600, height: 100))));
      final start = scrollNode(tester).getSemanticsData();
      expect(start.hasAction(.scrollUp), isFalse);
      expect(start.hasAction(.scrollRight), isFalse);
      await perform(tester, .scrollLeft);
      expect(state(tester).offset2D, const Offset(240, 0));
      expect(origin(tester), const Offset(-240, 0));
      await perform(tester, .scrollLeft);
      expect(origin(tester), const Offset(-300, 0));
      expect(scrollNode(tester).getSemanticsData().hasAction(.scrollLeft), isFalse);
      await perform(tester, .scrollRight);
      expect(origin(tester), const Offset(-60, 0));
    });

    for (final ios in [false, true]) {
      testWidgets('Scroll.$mode 下拉不足取消，超过阈值只在松手后触发一次 ios=$ios', (tester) async {
        var calls = 0;
        await tester.pumpWidget(
          host(
            page(
              both: false,
              refresher: ios ? const IosRefresher(triggerExtent: 100) : const AndroidRefresher(),
              onRefresh: () async {
                calls++;
              },
            ),
          ),
        );
        Future<void> pull(int steps) async {
          final finger = await tester.startGesture(tester.getCenter(view));
          for (var i = 0; i < steps; i++) {
            await finger.moveBy(const .new(0, 48));
            await tester.pump(const .new(milliseconds: 16));
          }
          expect(calls, 0);
          expect(origin(tester).dy, ios ? greaterThan(0) : 0);
          await finger.up();
          await tester.pumpAndSettle();
          expect(origin(tester), Offset.zero);
          expect(state(tester).maxScrollExtent, 800);
        }

        await pull(1);
        expect(calls, 0);
        await pull(14);
        expect(calls, 1);
      });
    }

    testWidgets('Scroll.$mode 滚轮与主焦点按键分别操作两轴，同步投影和监听值', (tester) async {
      await tester.pumpWidget(host(page(primary: true)));
      final scroll = state(tester);
      final plane = scroll.offset2DListenable;
      final moves = <Offset>[];
      plane.addListener(() => moves.add(plane.value));
      final point = tester.getCenter(view);
      await tester.sendEventToBinding(
        PointerScrollEvent(kind: .mouse, position: point, scrollDelta: const .new(80, 0)),
      );
      await tester.pumpAndSettle();
      expect(moves.last, const Offset(80, 0));
      expect(origin(tester), -moves.last);
      final focus = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.focusNode != null)).focusNode!;
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.sendKeyEvent(.arrowRight);
      await tester.pumpAndSettle();
      expect(moves.last, const Offset(130, 0));
      await tester.sendKeyEvent(.pageDown);
      await tester.pumpAndSettle();
      expect(moves.last, const Offset(130, 170));
      expect(scroll.offset2D, moves.last);
      expect(origin(tester), -moves.last);
    });

    testWidgets('Scroll.$mode 鼠标实际拖动纵横滑块，不重复移动正文', (tester) async {
      await tester.pumpWidget(host(page(bar: const .new(alwaysVisible: true, thickness: 10))));
      await tester.pump();
      final scroll = state(tester);
      final bounds = tester.getRect(view);
      Future<void> drag(Offset grab, Offset delta) async {
        final mouse = await tester.startGesture(grab, kind: .mouse);
        await mouse.moveBy(delta);
        await tester.pump();
        expect(scroll.isScrolling.value, isTrue);
        expect(origin(tester), -scroll.offset2D);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(scroll.isScrolling.value, isFalse);
      }

      await drag(bounds.topRight + const Offset(-5, 12), const .new(0, 40));
      expect(scroll.offset2D, const Offset(0, 200));
      await drag(bounds.bottomLeft + const Offset(12, -5), const .new(35, 0));
      expect(scroll.offset2D, const Offset(70, 200));
    });

    testWidgets('Scroll.$mode 触摸越界后回弹，活动监听保持到归位', (tester) async {
      await tester.pumpWidget(host(page(bounce: true)));
      final scroll = state(tester);
      final activity = scroll.isScrolling;
      final changes = <bool>[];
      activity.addListener(() => changes.add(activity.value));
      final finger = await tester.startGesture(tester.getCenter(view));
      await finger.moveBy(const .new(0, 60));
      await finger.moveBy(const .new(0, 30));
      await tester.pump();
      expect(scroll.offset, isNegative);
      expect(origin(tester).dy, closeTo(-scroll.offset, .01));
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      expect(scroll.offset2D, Offset.zero);
      expect(origin(tester), Offset.zero);
    });

    testWidgets('Scroll.$mode 内层贴尾后新起手交给外层，正文只走一份位移', (tester) async {
      final inner = GlobalKey<ScrollState>();
      await tester.pumpWidget(
        host(
          page(
            both: false,
            child: SizedBox(
              key: key,
              height: 1000,
              child: Column(
                children: [
                  SizedBox(
                    height: 120,
                    child: Scroll(
                      key: inner,
                      physics: .clamp,
                      dragStartBehavior: .down,
                      scrollbar: const NoScrollbar(),
                      children: const [SizedBox(height: 500)],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await inner.currentState!.scrollToEnd();
      await tester.pump();
      final finger = await tester.startGesture(tester.getCenter(find.byKey(inner)));
      await finger.moveBy(const .new(0, -60));
      await tester.pump();
      expect(inner.currentState!.offset, 380);
      expect(state(tester).offset, 60);
      expect(origin(tester), const Offset(0, -60));
      await finger.cancel();
      await tester.pumpAndSettle();
    });

    testWidgets('Scroll.$mode 读屏前移和返回按真实窗口换算，范围与正文一致', (tester) async {
      await tester.pumpWidget(host(page(both: false)));
      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      final node = scrollNode(tester);
      final data = node.getSemanticsData();
      expect(data.scrollExtentMax, 800);
      expect(data.hasAction(.scrollUp), isTrue);
      expect(data.hasAction(.scrollDown), isFalse);
      owner.performAction(node.id, .scrollUp);
      await tester.pumpAndSettle();
      final current = scrollNode(tester).getSemanticsData();
      expect(current.scrollPosition, 160);
      expect(current.hasAction(.scrollDown), isTrue);
      expect(origin(tester), const Offset(0, -160));
      owner.performAction(node.id, .scrollDown);
      await tester.pumpAndSettle();
      expect(scrollNode(tester).getSemanticsData().scrollPosition, 0);
      expect(origin(tester), Offset.zero);
    });

    testWidgets('Scroll.$mode 焦点后代请求显露，两轴移动后仍能命中并保持焦点', (tester) async {
      final focus = FocusNode();
      var taps = 0;
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        host(
          page(
            child: Padding(
              padding: const .fromLTRB(440, 740, 140, 240),
              child: Div(
                key: key,
                focusNode: focus,
                event: .new(onTap: (_) => taps++),
                style: const .new(width: 20, height: 20, bgColor: .new(0xff2266ff)),
              ),
            ),
          ),
        ),
      );
      expect(body.hitTestable(), findsNothing);
      focus.requestFocus();
      await tester.pump();
      tester.renderObject(body).showOnScreen();
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      expect(state(tester).offset2D, const Offset(160, 560));
      expect(origin(tester), const Offset(280, 180));
      expect(body.hitTestable(), findsOneWidget);
      await tester.tap(body);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('Scroll.$mode 鼠标拖选至底边触发自动滚动，抬起后位置保持', (tester) async {
      final selection = SelectionController();
      addTearDown(selection.dispose);
      final content = Column(
        key: key,
        crossAxisAlignment: .stretch,
        mainAxisSize: .min,
        children: [
          for (var i = 0; i < 40; i++)
            Div(
              style: const .new(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem'),
              child: 'row $i',
            ),
        ],
      );
      await tester.pumpWidget(
        EventEngin.root(
          child: ElTestApp(
            home: frame(
              SelectionArea(
                controller: selection,
                child: page(both: false, child: content),
              ),
            ),
          ),
        ),
      );
      final scroll = state(tester);
      final rect = tester.getRect(view);
      final mouse = await tester.createGesture(kind: .mouse);
      await mouse.down(rect.topLeft + const Offset(1, 10));
      await mouse.moveTo(rect.bottomLeft + const Offset(80, -2));
      await tester.pump(const .new(milliseconds: 20));
      await tester.pump(const .new(milliseconds: 100));
      expect(scroll.offset, isPositive);
      expect(selection.text, isNotEmpty);
      expect(origin(tester).dy, closeTo(-scroll.offset, .01));
      await mouse.up();
      await mouse.removePointer();
      await tester.pump();
      final stopped = scroll.offset;
      await tester.pump(const .new(milliseconds: 100));
      expect(scroll.offset, stopped);
    });

    for (final keep in [false, true]) {
      testWidgets('Scroll.$mode 路由重挂首帧按 keepOffset 恢复两轴 keep=$keep', (tester) async {
        final bucket = PageStorageBucket();
        Widget stored() => host(
          PageStorage(
            bucket: bucket,
            child: KeyedSubtree(
              key: const PageStorageKey('pane'),
              child: page(keep: keep),
            ),
          ),
        );
        await tester.pumpWidget(stored());
        final previous = state(tester);
        await previous.scrollTo(x: 90, y: 260);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(stored());
        expect(state(tester), isNot(same(previous)));
        final restored = keep ? const Offset(90, 260) : Offset.zero;
        expect(state(tester).offset2D, restored);
        expect(origin(tester), -restored);
      });
    }

    testWidgets('Scroll.$mode 关闭 PageStorage 后系统恢复双轴及实际正文位置', (tester) async {
      await tester.pumpWidget(
        RootRestorationScope(
          restorationId: 'root',
          child: host(page(keep: false, restorationId: 'pane')),
        ),
      );
      await state(tester).scrollTo(x: 85, y: 510);
      await tester.pump();
      await tester.restartAndRestore();
      await tester.pumpAndSettle();
      expect(state(tester).offset2D, const Offset(85, 510));
      expect(origin(tester), const Offset(-85, -510));
    });
  }
}
