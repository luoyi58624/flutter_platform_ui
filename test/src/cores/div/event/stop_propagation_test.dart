import 'package:base_ui/src/cores/div/index.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import '../support/widget_test_host.dart';
import '../support/view_test_api.dart' show ElRenderView, EventDispatcher;

void main() {
  testWidgets('ElStopPropagation 保留内部点击和外层拖拽，只拦截命中子控件的点击', (tester) async {
    final calls = <String>[];
    final outer = UniqueKey();
    const normal = Color(0xFF00FF00);
    const pressed = Color(0xFFFF0000);
    await pumpEventView(
      tester,
      ElView(
        key: outer,
        style: ElStyle(
          width: 160,
          height: 120,
          bgColor: normal,
          onTap: ElStyle(bgColor: pressed),
        ),
        event: ElEvent(
          onPointerDown: (_) => calls.add('raw'),
          onTapDown: (_) => calls.add('outerDown'),
          onTapUp: (_) => calls.add('outerUp'),
          onTap: (_) => calls.add('outerTap'),
          onHorizontalDragStart: (_) => calls.add('drag'),
        ),
        child: Center(
          child: ElStopPropagation(
            child: ElView(
              style: eventTestDefaultStyle,
              event: ElEvent(onTapDown: (_) => calls.add('down'), onTap: (_) => calls.add('tap')),
            ),
          ),
        ),
      ),
    );
    final at = tester.getCenter(find.byType(ElStopPropagation));
    final card = tester.renderObject<ElRenderView>(find.byKey(outer));
    final press = await tester.startGesture(at);
    await tester.pump();
    expect(card.committedResolvedStyle.box.bgColor, normal);
    expect(EventDispatcher.of(card)!.isTapPressed, isFalse);
    await press.up();
    await tester.pumpAndSettle();
    expect(calls, ['raw', 'down', 'tap']);

    calls.clear();
    await tester.dragFrom(at, const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(calls, ['raw', 'down', 'drag']);

    calls.clear();
    final direct = await tester.startGesture(Offset(5, 5));
    await tester.pump();
    expect(card.committedResolvedStyle.box.bgColor, pressed);
    await direct.up();
    await tester.pumpAndSettle();
    expect(calls, ['raw', 'outerDown', 'outerUp', 'outerTap']);
  });
}
