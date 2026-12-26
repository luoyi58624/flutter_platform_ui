import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart' hide EventDispatcher;

import '../../support/layout.dart';
import '../cores/div/support/div_test_api.dart' show RenderDiv, EventDispatcher;
import '../cores/div/support/widget_test_host.dart';

void main() {
  testWidgets('StopPropagation 保留内部点击和外层拖拽，只拦截命中子控件的点击', (tester) async {
    final calls = <String>[];
    final outer = UniqueKey();
    const normal = Color(0xFF00FF00);
    const pressed = Color(0xFFFF0000);
    await pumpEventDiv(
      tester,
      Div(
        key: outer,
        style: Style(
          width: 160,
          height: 120,
          bgColor: normal,
          onTap: Style(bgColor: pressed),
        ),
        event: Event(
          onPointerDown: (_) => calls.add('raw'),
          onTapDown: (_) => calls.add('outerDown'),
          onTapUp: (_) => calls.add('outerUp'),
          onTap: (_) => calls.add('outerTap'),
          onHorizontalDragStart: (_) => calls.add('drag'),
        ),
        child: TestFrame(
          child: StopPropagation(
            child: Div(
              style: eventTestDefaultStyle,
              event: Event(onTapDown: (_) => calls.add('down'), onTap: (_) => calls.add('tap')),
            ),
          ),
        ),
      ),
    );
    final at = tester.getCenter(find.byType(StopPropagation));
    final card = tester.renderObject<RenderDiv>(find.byKey(outer));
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
