import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';

/// 包装真实通知通道，只计数选区订阅，不接管位置。
class _TrackedAxis implements Listenable {
  final key = GlobalKey<ScrollState>();
  int listenerCount = 0;
  @override
  void addListener(VoidCallback listener) {
    listenerCount++;
    key.currentState!.offsetListenable.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    listenerCount--;
    key.currentState?.offsetListenable.removeListener(listener);
  }
}

class _Target extends SelectionScrollTarget {
  _Target(this.scrollOffsetListenable, GlobalKey key, bool allowParentScroll, Rect Function(RenderBox)? rect)
    : super.controller(
        controller: scrollOffsetListenable.key.currentState!.position.driver,
        renderBox: () => key.currentContext?.findRenderObject() as RenderBox?,
        viewportRect: rect ?? (box) => Offset.zero & box.size,
        allowParentScroll: allowParentScroll,
      );
  @override
  final _TrackedAxis scrollOffsetListenable;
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
  final vertical = _TrackedAxis();
  final horizontal = _TrackedAxis();
  final outer = _TrackedAxis();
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
    _TrackedAxis controller, {
    bool allowParentScroll = false,
    Rect Function(RenderBox)? viewportRect,
  }) {
    final key = identical(controller, outer) ? outerViewportKey : viewportKey;
    return _Target(controller, key, allowParentScroll, viewportRect);
  }

  @override
  bool get isSelectionDragActive => active;

  @override
  List<SelectionScrollTarget> get autoScrollTargets => targets ?? [target(vertical), target(horizontal)];

  @override
  SelectionAutoScrollConfig get autoScrollConfig =>
      const SelectionAutoScrollConfig(beltExtent: 0, speedRampExtent: 100, minFrameDelta: 10, maxFrameDelta: 10);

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        style: Style(alignment: Alignment.topLeft),
        child: Div(
          key: outerViewportKey,
          style: Style(width: 200, height: 260),
          child: Scroll(
            key: outer.key,
            child: [
              Column(
                children: [
                  const Div(style: Style(height: 20)),
                  Div(
                    key: viewportKey,
                    style: Style(width: 200, height: 200),
                    child: Scroll(
                      key: vertical.key,
                      reverse: widget.reverse,
                      child: [
                        Div(
                          style: Style(width: 200, height: 1600),
                          child: Scroll(
                            key: horizontal.key,
                            scrollDirection: Axis.horizontal,
                            child: [Div(key: contentKey, style: Style(width: 1600, height: 1600))],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Div(style: Style(height: 1200)),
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
    expect(state.vertical.key.currentState!.offset, closeTo(9.6, 0.001));
    expect(state.horizontal.key.currentState!.offset, closeTo(9.6, 0.001));
    expect(state.syncCount, 1);
    expect(state.syncPhase, SchedulerPhase.postFrameCallbacks);
    expect(state.contentOffsetAtSync!.dx, closeTo(-state.horizontal.key.currentState!.offset, 0.001));
    expect(state.contentOffsetAtSync!.dy, closeTo(-state.vertical.key.currentState!.offset, 0.001));

    await tester.pump(const Duration(milliseconds: 32));
    expect(state.vertical.key.currentState!.offset, closeTo(28.8, 0.001));
    expect(state.horizontal.key.currentState!.offset, closeTo(28.8, 0.001));
    expect(state.syncCount, 2);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  });

  testWidgets('同轴先滚内层，到边界后按目标策略接力祖先', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    state.targets = [state.target(state.vertical, allowParentScroll: true), state.target(state.outer)];
    state.driver.updateForDrag(state.global(const Offset(100, 280)));

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.key.currentState!.offset, greaterThan(0));
    expect(state.outer.key.currentState!.offset, 0);

    state.vertical.key.currentState!.jumpTo(state.vertical.key.currentState!.maxScrollExtent);
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.outer.key.currentState!.offset, greaterThan(0));

    state.driver.cancel();
    state.outer.key.currentState!.jumpTo(0);
    state.targets = [state.target(state.vertical), state.target(state.outer)];
    state.driver.updateForDrag(state.global(const Offset(100, 280)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(state.outer.key.currentState!.offset, 0);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  });

  testWidgets('边缘按正文矩形计算，不把固定区域算进滚动视口', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key));
    final state = key.currentState!..active = true;
    state.targets = [state.target(state.vertical, viewportRect: (_) => const Rect.fromLTRB(0, 40, 200, 160))];
    state.driver.updateForDrag(state.global(const Offset(100, 180)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.key.currentState!.offset, greaterThan(0));

    state.driver.cancel();
    state.vertical.key.currentState!.jumpTo(0);
    state.driver.updateForDrag(state.global(const Offset(100, 155)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(state.vertical.key.currentState!.offset, 0);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  });

  testWidgets('反向滚动从实际 ScrollHostPosition 读取方向', (tester) async {
    final key = GlobalKey<_ScrollFixtureState>();
    await tester.pumpWidget(_ScrollFixture(key: key, reverse: true));
    final state = key.currentState!..active = true;
    state.targets = [state.target(state.vertical)];
    expect(state.vertical.key.currentState!.axisDirection, AxisDirection.up);
    state.driver.updateForDrag(state.global(const Offset(100, -40)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(state.vertical.key.currentState!.offset, greaterThan(0));
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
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
      await tester.sendEventToBinding(event);
      await tester.pump();
      expect(state.vertical.key.currentState!.offset, 0);
      expect(state.horizontal.key.currentState!.offset, 30);
    } finally {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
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
    state.vertical.key.currentState!.jumpTo(40);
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

    state.vertical.key.currentState!.jumpTo(80);
    state.driver.cancel();
    state.active = false;
    await tester.pump();
    expect(state.syncCount, 1);
    expect(state.driver.lastDragGlobalPosition, isNull);
    expect(state.vertical.listenerCount, verticalListeners);

    state.active = true;
    state.driver.updateForDrag(pointer, activateAutoScroll: false);
    state.vertical.key.currentState!.jumpTo(120);
    state.driver.dispose();
    await tester.pump();
    expect(state.syncCount, 1);
    expect(state.vertical.listenerCount, verticalListeners);
    expect(state.horizontal.listenerCount, horizontalListeners);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const Div(style: Style(width: 0, height: 0)));
  });
}
