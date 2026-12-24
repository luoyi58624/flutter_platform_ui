import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_test_app.dart';

void main() {
  final more = find.byKey(ValueKey('floating-toolbar-more'));
  final bar = find.byType(FloatingToolbar);
  final panel = find.byKey(ValueKey('floating-toolbar-overflow'));
  Finder label(String value) => find.byWidgetPredicate((w) => w is Text && w.data == value);

  Widget scene({
    required FloatingToolbarInteraction interaction,
    required VoidCallback outside,
    required ValueChanged<int> run,
    FocusNode? focus,
  }) => ElTestApp(
    home: Focus(
      focusNode: focus,
      autofocus: true,
      child: Stack(
        fit: .expand,
        children: [
          Div(event: Event(onTap: (_) => outside())),
          Center(
            child: Div(
              style: Style(maxWidth: 190),
              child: FloatingToolbar(
                interaction: interaction,
                style: Style(bgColor: Color(0xff123456)),
                actionStyle: Style(fontSize: 18, fontWeight: .w600),
                overflowStyle: MenuStyle.defaultMobileStyle.copyWith(
                  style: MenuStyle.defaultMobileStyle.style!.merge(Style(fontSize: 18, fontWeight: .w600)),
                ),
                items: [
                  MenuItem(title: 'Copy', onPressed: () => run(-1)),
                  for (var i = 0; i < 2; i++) MenuItem(title: 'Long operation $i', onPressed: () => run(i)),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  testWidgets('自定义字号同时参与主栏宽度测量与绘制，锚点模式主栏不缩放且外部点击穿透', (tester) async {
    var outside = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(scene(interaction: .anchored, outside: () => outside++, run: (_) {}, focus: focus));
    await tester.pumpAndSettle();
    expect(tester.getSize(bar).width, 140);
    final rect = tester.getRect(bar);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    expect(tester.getRect(bar), rect);
    expect(focus.hasPrimaryFocus, isTrue);
    final menu = tester.widget<Menu>(find.descendant(of: panel, matching: find.byType(Menu)));
    expect(menu.touchSelection, isFalse);
    expect(menu.style.style!.fontWeight, FontWeight.w600);
    await tester.tapAt(Offset(5, 5));
    await tester.pump();
    expect(outside, 1);
    await tester.pump(Duration(milliseconds: 114));
    expect(panel, findsOneWidget);
    await tester.pump(Duration(milliseconds: 2));
    await tester.pump();
    expect(panel, findsNothing);
  });

  testWidgets('普通锚点面板拖到另一行不会滑选，单击仍执行一次且关闭', (tester) async {
    final calls = <int>[];
    await tester.pumpWidget(scene(interaction: .anchored, outside: () {}, run: calls.add));
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(label('Long operation 0')));
    await drag.moveTo(tester.getCenter(label('Long operation 1')));
    await drag.up();
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(panel, findsOneWidget);
    await tester.tap(label('Long operation 1'));
    await tester.pumpAndSettle();
    expect(calls, [1]);
    expect(panel, findsNothing);
  });
}
