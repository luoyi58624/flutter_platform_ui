import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Center(child: child),
  );

  testWidgets('骨架屏加载时排除正文焦点并暂停动画，恢复后保留原状态', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final child = StatefulBuilder(
      builder: (_, _) => Focus(focusNode: focus, child: Text('正文')),
    );
    final body = find.byWidget(child, skipOffstage: false);
    Future<void> show(bool loading) => tester.pumpWidget(host(Skeleton(loading: loading, child: child)));

    await show(false);
    final state = tester.state(body);
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    await show(true);
    await tester.pump();
    expect(find.byWidget(child), findsNothing);
    expect(focus.hasFocus, isFalse);
    expect(TickerMode.valuesOf(tester.element(body)).enabled, isFalse);
    await show(false);
    expect(tester.state(body), same(state));
    expect(TickerMode.valuesOf(tester.element(body)).enabled, isTrue);
  });

  testWidgets('骨架屏按实例颜色生成占位，限制行数并支持头像', (tester) async {
    final rows = find.byWidgetPredicate((w) => w is Div && w.style?.height == 13);
    for (final (count, expected) in <(num, int)>[(2.9, 2), (double.nan, 3), (-1, 1), (double.infinity, 10)]) {
      final bg = Color(expected.isEven ? 0xffeeeeee : 0xff333333);
      await tester.pumpWidget(host(Skeleton(rows: count, avatar: true, color: bg.deepen(8))));
      expect(rows, findsNWidgets(expected));
      expect(tester.widget<Div>(rows.first).style!.bgColor, bg.deepen(8));
      expect(find.byWidgetPredicate((w) => w is Div && w.style?.height == 42), findsOneWidget);
    }
    await tester.pumpWidget(SizedBox.shrink());
  });
}
