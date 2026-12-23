import 'package:base_ui/base_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../div/support/el_finders.dart' show ElTextFinders;

void main() {
  final panel = find.byKey(const ValueKey('floating-toolbar-overflow'));
  for (final rtl in [true, false]) {
    testWidgets('工具条按可用宽度收纳操作，保留禁用状态和方向：rtl=$rtl', (tester) async {
      int? selected;
      Widget toolbar(double width) => WidgetsApp(
        color: const Color(0xffffffff),
        builder: (_, _) => Overlay.wrap(
          child: Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: Center(
              child: SizedBox(
                width: width,
                child: ElFloatingToolbar(
                  items: List.generate(
                    5,
                    (i) => ElMenuItem(title: '$i', disabled: i == 0, onPressed: () => selected = i),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final more = find.byKey(const ValueKey('floating-toolbar-more'));
      await tester.pumpWidget(toolbar(132));
      expect(find.elText('4'), findsNothing);
      expect(tester.getCenter(more).dx < tester.getCenter(find.elText('0')).dx, rtl);
      await tester.tap(find.elText('0'));
      expect(selected, isNull);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      await tester.pumpWidget(toolbar(500));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(more, findsNothing);
      await tester.tap(find.elText('4'));
      expect(selected, 4);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('工具栏采用浅色圆角和三点，溢出动作在独立菜单内可用', (tester) async {
    int? selected;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xffffffff),
        builder: (context, _) => Overlay.wrap(
          child: ElView(
            style: const ElStyle(alignment: .center),
            child: ElView(
              style: const ElStyle(width: 186),
              child: ElFloatingToolbar(
                items: List.generate(6, (i) => ElMenuItem(title: '按钮$i', onPressed: () => selected = i)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.byType(ElFloatingToolbar);
    expect(tester.getSize(bar).height, 42);
    final surface = tester
        .widgetList<ElView>(find.descendant(of: bar, matching: find.byType(ElView)))
        .singleWhere((view) => view.style?.backdropFilter != null);
    expect(surface.style?.bgColor, const Color(0xeafdfdfd));
    expect(surface.style?.borderRadius, BorderRadius.circular(10));
    expect(find.elText('按钮5'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('floating-toolbar-more')));
    await tester.pumpAndSettle();
    expect(panel, findsOneWidget);
    await tester.tap(find.elText('按钮5'));
    await tester.pumpAndSettle();
    expect(selected, 5);
    expect(panel, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
