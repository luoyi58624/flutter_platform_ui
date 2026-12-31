import 'dart:ui' show Scene, SemanticsUpdate;

import 'package:core_widgets/cores.dart' show Div, EventEngin;
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInput, EventInputBinding;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

/// 两个独立 RenderView 共用测试引擎，第二棵树不重复提交场景或语义。
class _OtherView extends TestFlutterView {
  _OtherView(TestFlutterView base)
    : viewId = base.viewId + 1,
      super(view: base, platformDispatcher: base.platformDispatcher, display: base.display);

  @override
  final int viewId;

  @override
  void render(Scene scene, {Size? size}) {}

  @override
  void updateSemantics(SemanticsUpdate update) {}
}

void main() {
  _Binding();
  const point = Offset(40, 40);

  testWidgets('同设备的两个视图并发输入：取消回调重入不重复通知，也不终止另一视图的拖动', (tester) async {
    final first = tester.view, second = _OtherView(first);
    final observed = <int>[], cancelled = <int>[], moved = <int>[];
    final view = second.viewId;
    await tester.pumpWidget(
      ViewCollection(
        views: [
          View(
            view: first,
            child: EventEngin.root(
              child: Div(event: Event(onHorizontalDragUpdate: (e) => moved.add(e.pointer))),
            ),
          ),
          View(
            view: second,
            child: EventEngin.root(
              child: Div(
                event: Event(
                  onPointerDown: (_) {},
                  onPointerCancel: (e) {
                    cancelled.add(e.pointer);
                    if (e.pointer == 12) EventInput.cancelDevices(view);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      wrapWithView: false,
    );
    addTearDown(
      EventEngin.observe((e) {
        if (e is PointerCancelEvent) observed.add(e.pointer);
      }, viewId: view),
    );
    final a = TestPointer(11), b = TestPointer(12), c = TestPointer(13);
    final send = tester.sendEventToBinding;
    await send(a.down(point, view: first));
    await send(a.move(const Offset(80, 40), view: first));
    await send(b.down(point, view: second));
    await send(c.down(point, view: second));
    EventInput.cancelDevices(view);
    await send(a.move(const Offset(96, 40), view: first));
    await send(a.up(view: first));
    await send(b.up(view: second));
    await send(c.up(view: second));
    expect(cancelled, [12, 13]);
    expect(observed, unorderedEquals([12, 13]));
    expect(moved, [11]);
  });

  testWidgets('同一盒子跨视图重挂：旧按下只取消，新视图仍可独立点击', (tester) async {
    final first = tester.view, second = _OtherView(first);
    final key = GlobalKey();
    final cancelled = <int>[], tapped = <int>[];
    final box = Div(
      key: key,
      event: Event(onPointerCancel: (e) => cancelled.add(e.viewId), onTap: (e) => tapped.add(e.pointerEvent!.viewId)),
    );
    Future<void> mount(bool moved) => tester.pumpWidget(
      ViewCollection(
        views: [
          View(
            view: first,
            child: EventEngin.root(child: moved ? box : const SizedBox()),
          ),
          View(
            view: second,
            child: EventEngin.root(child: moved ? const SizedBox() : box),
          ),
        ],
      ),
      wrapWithView: false,
    );
    await mount(false);
    final render = tester.renderObject(find.byKey(key));
    final pointer = TestPointer(32);
    await tester.sendEventToBinding(pointer.down(point, view: second));
    await mount(true);
    expect(tester.renderObject(find.byKey(key)), same(render));
    await tester.sendEventToBinding(pointer.up(view: second));
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 100));
    expect(cancelled, [second.viewId]);
    expect(tapped, [first.viewId]);
  });

  testWidgets('非默认视图主动退出触控板序列，补发的结束沿用原视图和最后时间', (tester) async {
    final view = _OtherView(tester.view);
    final ended = <PointerEvent>[];
    await tester.pumpWidget(
      View(
        view: view,
        child: EventEngin.root(
          child: Div(event: Event(onPointerPanZoomEnd: (e) => ended.add(e.originalEvent))),
        ),
      ),
      wrapWithView: false,
    );
    final pad = TestPointer(24, PointerDeviceKind.trackpad, 7);
    const at = Duration(milliseconds: 10);
    await tester.sendEventToBinding(pad.panZoomStart(point, view: view, timeStamp: at));
    EventEngin.of(tester.renderObject(find.byType(Div)))!.cancel();
    await tester.sendEventToBinding(pad.panZoomEnd(view: view));
    final end = ended.single;
    expect((end.viewId, end.pointer, end.device, end.timeStamp), (view.viewId, 24, 7, at));
  });
}
