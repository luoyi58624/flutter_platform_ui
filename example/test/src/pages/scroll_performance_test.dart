import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('两列独立滚动，监控开关保留位置且图表不拦截拖动', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await tester.tap(label('滚动性能对比'));
    await tester.pumpAndSettle();

    final left = find.byType(Scroll);
    final right = find.byType(Scrollable);
    final scroll = tester.state<ScrollState>(left);
    final list = tester.state<ScrollableState>(right).position;
    final height = scroll.viewportDimension;
    final monitor = label('性能监控');
    final graph = find.byType(PerformanceOverlay);
    expect(tester.getCenter(left).dx, lessThan(tester.getCenter(right).dx));
    expect(scroll.maxScrollExtent, list.maxScrollExtent);
    expect(label('第 1 行'), findsNWidgets(2));
    expect(graph, findsNothing);

    await tester.drag(left, const .new(0, -180));
    await tester.pumpAndSettle();
    final offset = scroll.offset;
    expect(offset, greaterThan(0));
    expect(list.pixels, 0);

    await tester.tap(monitor);
    await tester.pumpAndSettle();
    expect(graph, findsOneWidget);
    expect(scroll.viewportDimension, height);
    expect(list.viewportDimension, height);
    final start = Offset(tester.getCenter(right).dx, tester.getCenter(graph).dy);
    await tester.dragFrom(start, const .new(0, -150), kind: .mouse);
    await tester.pumpAndSettle();
    expect(list.pixels, greaterThan(0));
    expect(scroll.offset, offset);

    await tester.tap(monitor);
    await tester.pumpAndSettle();
    expect(graph, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
