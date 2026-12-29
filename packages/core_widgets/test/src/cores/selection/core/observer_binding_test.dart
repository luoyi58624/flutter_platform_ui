import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/event/engin.dart' show EventInputBinding;
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with EventInputBinding {}

class _ScrollHost implements SelectionAutoScrollHost {
  final controller = GlobalKey<ScrollState>();
  final viewport = GlobalKey();

  @override
  bool get isSelectionDragActive => true;

  @override
  List<SelectionScrollTarget> get autoScrollTargets => [
    if (controller.currentState case final state?)
      SelectionScrollTarget.controller(
        controller: state.position.driver,
        renderBox: () => viewport.currentContext?.findRenderObject() as RenderBox?,
        viewportRect: (box) => Offset.zero & box.size,
      ),
  ];

  @override
  SelectionAutoScrollConfig get autoScrollConfig => SelectionAutoScrollConfig.mouse;

  @override
  Ticker createAutoScrollTicker(TickerCallback onTick) => Ticker(onTick);

  @override
  void syncSelectionAfterScrollDelta() {}
}

void main() {
  _Binding();

  testWidgets('独立根内文档拖选连续跟随鼠标并在抬起时结束', (tester) async {
    final selection = SelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      EventEngin.root(
        child: ElTestApp(
          home: DocsSelection(
            controller: selection,
            child: const Div(
              style: Style(alignment: Alignment.center),
              child: Text('abcdefghijklmnop', style: Style(fontFamily: 'Ahem', fontSize: 14)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final session = tester.allRenderObjects.whereType<RenderSelectionView>().single.session;
    final text = selectionParticipantsOf(tester.allRenderObjects).singleWhere((p) => p.selectionTextLength == 16);
    Offset point(int offset) {
      final caret = text.selectionCaretGeometryAt(offset)!;
      return text.box.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
    }

    final mouse = await tester.startGesture(point(1), kind: .mouse);
    await tester.pump();
    await mouse.moveTo(point(5));
    await tester.pump();
    expect(session.isPointerDragging, isTrue);
    expect(selection.text, 'bcde');
    await mouse.moveTo(point(10));
    await tester.pump();
    expect(selection.text, 'bcdefghij');
    await mouse.up();
    expect(session.isPointerDragging, isFalse);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('独立根中选区只兜底完整滚轮输入，部分消费与拒绝默认均不再滚动', (tester) async {
    final host = _ScrollHost();
    final driver = SelectionAutoScrollController(host);
    addTearDown(driver.dispose);
    await tester.pumpWidget(
      EventEngin.root(
        child: Directionality(
          textDirection: .ltr,
          child: Div(
            key: host.viewport,
            event: Event(
              behavior: .opaque,
              onPointerSignal: (details) {
                if (details.delta.dy == 40) details.consumePrimaryDelta(.vertical, 10);
                if (details.delta.dy == 50) details.preventDefault();
              },
            ),
            // 内容未命中时由选区观察器兜底；否则宿主已经先消费了滚轮。
            child: IgnorePointer(
              child: Scroll(key: host.controller, child: const SizedBox(height: 1800)),
            ),
          ),
        ),
      ),
    );
    final handled = <bool>[];
    final replies = <bool>[];
    addTearDown(
      EventEngin.observe((event) {
        if (event is PointerSignalEvent) handled.add(driver.dispatchPointerSignalToDragViewport(event));
      }, viewId: tester.view.viewId),
    );
    for (final dy in [30.0, 40.0, 50.0]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          kind: .mouse,
          position: const Offset(80, 120),
          scrollDelta: Offset(0, dy),
          onRespond: ({required bool allowPlatformDefault}) => replies.add(allowPlatformDefault),
        ),
      );
    }
    expect(handled, [true, false, false]);
    expect(host.controller.currentState!.offset, 30);
    expect(replies, [false, false, false]);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(host.autoScrollTargets, isEmpty);
  });
}
