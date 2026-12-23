import 'package:base_ui/base_ui.dart';
import 'package:base_ui/src/cores/selection/core/auto_scroll.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackedScrollController extends ScrollController {
  int listenerCount = 0;

  @override
  void addListener(VoidCallback listener) {
    listenerCount++;
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listenerCount--;
    super.removeListener(listener);
  }
}

class _ScrollFixture extends StatefulWidget {
  const _ScrollFixture({super.key, this.reverse = false});

  final bool reverse;

  @override
  State<_ScrollFixture> createState() => _ScrollFixtureState();
}

class _ScrollFixtureState extends State<_ScrollFixture>
    with TickerProviderStateMixin
    implements SelectionAutoScrollHost {
  final vertical = _TrackedScrollController();
  final horizontal = _TrackedScrollController();
  final outer = _TrackedScrollController();
  final viewportKey = GlobalKey();
  final outerViewportKey = GlobalKey();
  final contentKey = GlobalKey();
  late final driver = SelectionAutoScrollController(this);
  List<SelectionScrollTarget>? targets;
  bool active = false;
  int syncCount = 0;
  SchedulerPhase? syncPhase;
  Offset? contentOffsetAtSync;

  RenderBox get viewport => viewportKey.currentContext!.findRenderObject()! as RenderBox;

  Offset global(Offset local) => viewport.localToGlobal(local);

  SelectionScrollTarget target(
    ScrollController controller, {
    bool allowParentScroll = false,
    Rect Function(RenderBox)? viewportRect,
  }) {
    final key = identical(controller, outer) ? outerViewportKey : viewportKey;
    return SelectionScrollTarget.controller(
      controller: controller,
      renderBox: () => key.currentContext?.findRenderObject() as RenderBox?,
      viewportRect: viewportRect ?? (box) => Offset.zero & box.size,
      allowParentScroll: allowParentScroll,
    );
  }

  @override
  bool get isSelectionDragActive => active;

  @override
  List<SelectionScrollTarget> get autoScrollTargets => targets ?? [target(vertical), target(horizontal)];

  @override
  ElSelectionAutoScrollConfig get autoScrollConfig =>
      const ElSelectionAutoScrollConfig(beltExtent: 0, speedRampExtent: 100, minFrameDelta: 10, maxFrameDelta: 10);

  @override
  Ticker createAutoScrollTicker(TickerCallback onTick) => createTicker(onTick);

  @override
  void syncSelectionAfterScrollDelta() {
    syncCount++;
    syncPhase = SchedulerBinding.instance.schedulerPhase;
    final content = contentKey.currentContext!.findRenderObject()! as RenderBox;
    contentOffsetAtSync = content.localToGlobal(Offset.zero) - viewport.localToGlobal(Offset.zero);
  }

  @override
  void dispose() {
    driver.dispose();
    vertical.dispose();
    horizontal.dispose();
    outer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ElView(
        style: ElStyle(alignment: Alignment.topLeft),
        child: ElView(
          key: outerViewportKey,
          style: ElStyle(width: 200, height: 260),
          child: ElScroll(
            controller: outer,
            children: [
              Column(
                children: [
                  const ElView(style: ElStyle(height: 20)),
                  ElView(
                    key: viewportKey,
                    style: ElStyle(width: 200, height: 200),
                    child: ElScroll(
                      controller: vertical,
                      reverse: widget.reverse,
                      children: [
                        ElView(
                          style: ElStyle(width: 200, height: 1600),
                          child: ElScroll(
                            controller: horizontal,
                            scrollDirection: Axis.horizontal,
                            children: [ElView(key: contentKey, style: ElStyle(width: 1600, height: 1600))],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const ElView(style: ElStyle(height: 1200)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void main() {
  testWidgets('两个轴共用实际帧间隔推进，布局后每帧只同步一次范围', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    state.driver.updateForDrag(state.global(const Offset(250, 250)));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.offset, closeTo(9.6, 0.001));
    expect(state.horizontal.offset, closeTo(9.6, 0.001));
    expect(state.syncCount, 1);
    expect(state.syncPhase, SchedulerPhase.postFrameCallbacks);
    expect(state.contentOffsetAtSync!.dx, closeTo(-state.horizontal.offset, 0.001));
    expect(state.contentOffsetAtSync!.dy, closeTo(-state.vertical.offset, 0.001));

    await tester.pump(const Duration(milliseconds: 32));
    expect(state.vertical.offset, closeTo(28.8, 0.001));
    expect(state.horizontal.offset, closeTo(28.8, 0.001));
    expect(state.syncCount, 2);
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });

  testWidgets('同轴先滚内层，到边界后按目标策略接力祖先', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    state.targets = [state.target(state.vertical, allowParentScroll: true), state.target(state.outer)];
    state.driver.updateForDrag(state.global(const Offset(100, 280)));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.offset, greaterThan(0));
    expect(state.outer.offset, 0);

    state.vertical.jumpTo(state.vertical.position.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.outer.offset, greaterThan(0));

    state.driver.cancel();
    state.outer.jumpTo(0);
    state.targets = [state.target(state.vertical), state.target(state.outer)];
    state.driver.updateForDrag(state.global(const Offset(100, 280)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(state.outer.offset, 0);
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });

  testWidgets('边缘按正文矩形计算，不把固定区域算进滚动视口', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    state.targets = [state.target(state.vertical, viewportRect: (_) => const Rect.fromLTRB(0, 40, 200, 160))];
    state.driver.updateForDrag(state.global(const Offset(100, 180)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.offset, greaterThan(0));

    state.driver.cancel();
    state.vertical.jumpTo(0);
    state.driver.updateForDrag(state.global(const Offset(100, 155)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(state.vertical.offset, 0);
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });

  testWidgets('反向滚动从实际 ScrollPosition 读取方向', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key, reverse: true));
    final state = key.currentState!..active = true;
    state.targets = [state.target(state.vertical)];
    expect(state.vertical.position.axisDirection, AxisDirection.up);
    state.driver.updateForDrag(state.global(const Offset(100, -40)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.offset, greaterThan(0));
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });

  testWidgets('拖选视口按下 Shift 后滚轮切换为横向滚动', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    final pointer = state.global(const Offset(100, 100));
    state.driver.updateForDrag(pointer, activateAutoScroll: false);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    try {
      final event = PointerScrollEvent(
        kind: PointerDeviceKind.mouse,
        position: pointer,
        scrollDelta: const Offset(0, 30),
      );
      expect(state.driver.dispatchPointerSignalToDragViewport(event), isTrue);
      GestureBinding.instance.pointerSignalResolver.resolve(event);
      expect(state.vertical.offset, 0);
      expect(state.horizontal.offset, 30);
    } finally {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });

  testWidgets('detach 暂停并保留指针，取消和销毁清理监听与旧布局回调', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    final verticalListeners = state.vertical.listenerCount;
    final horizontalListeners = state.horizontal.listenerCount;
    final pointer = state.global(const Offset(100, 100));

    state.driver.updateForDrag(pointer, activateAutoScroll: false);
    expect(state.vertical.listenerCount, verticalListeners + 1);
    expect(state.horizontal.listenerCount, horizontalListeners + 1);
    state.vertical.jumpTo(40);
    state.driver.detach();
    await tester.pump();
    expect(state.syncCount, 0);
    expect(state.driver.lastDragGlobalPosition, pointer);
    expect(state.vertical.listenerCount, verticalListeners);
    expect(state.horizontal.listenerCount, horizontalListeners);

    state.driver.attach();
    await tester.pump();
    expect(state.syncCount, 1);
    expect(state.vertical.listenerCount, verticalListeners + 1);

    state.vertical.jumpTo(80);
    state.driver.cancel();
    state.active = false;
    await tester.pump();
    expect(state.syncCount, 1);
    expect(state.driver.lastDragGlobalPosition, isNull);
    expect(state.vertical.listenerCount, verticalListeners);

    state.active = true;
    state.driver.updateForDrag(pointer, activateAutoScroll: false);
    state.vertical.jumpTo(120);
    state.driver.dispose();
    await tester.pump();
    expect(state.syncCount, 1);
    expect(state.vertical.listenerCount, verticalListeners);
    expect(state.horizontal.listenerCount, horizontalListeners);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const ElView(style: ElStyle(width: 0, height: 0)));
  });
}
