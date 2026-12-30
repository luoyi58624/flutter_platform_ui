import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => Directionality(
    textDirection: .ltr,
    child: Center(child: child),
  );

  testWidgets('独立徽章只需传值即可显示默认底色和上限', (tester) async {
    await tester.pumpWidget(host(const Badge(value: 100)));
    final mark = tester.widget<Div>(find.byType(Div));
    expect(mark.child, '99+');
    expect(mark.style?.bgColor, const Color(0xff2861dd));
  });

  testWidgets('徽章切换位数、圆点和显隐不改变宿主尺寸与状态', (tester) async {
    final color = Color(0xffbc3456);
    final child = StatefulBuilder(builder: (_, _) => SizedBox.square(dimension: 32));
    final mark = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == color);
    Future<void> show(int value, {bool hidden = false, bool dot = false}) => tester.pumpWidget(
      host(Badge(bgColor: color, value: value, hidden: hidden, isDot: dot, showZero: false, child: child)),
    );

    await show(1);
    final state = tester.state(find.byWidget(child));
    final start = tester.getTopLeft(mark);
    await show(100);
    expect(tester.widget<Div>(mark).child, '99+');
    expect(tester.getTopLeft(mark), start);
    expect(tester.getSize(find.byType(Badge)), Size.square(32));
    await show(0);
    expect(mark, findsNothing);
    await show(0, dot: true);
    expect(tester.getSize(mark), Size.square(8));
    await show(1, hidden: true);
    expect(mark, findsNothing);
    expect(tester.state(find.byWidget(child)), same(state));
  });
}
