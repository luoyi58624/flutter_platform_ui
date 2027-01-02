import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget scene(Object? title, {bool bounded = true}) => Directionality(
    textDirection: .rtl,
    child: Center(
      child: SizedBox(
        width: bounded ? 260 : null,
        child: GroupBox(
          title: title,
          style: .new(
            vars: {
              Tokens.groupBox: GroupBoxThemeData(
                titleStyle: Style(padding: .fromLTRB(16, 16, 16, 8), fontSize: 14, lineHeight: 1),
              ),
            },
          ),
          child: _Counter(),
        ),
      ),
    ),
  );
  testWidgets('标题是独立读屏标题，切换标题不会重建正文状态', (tester) async {
    await tester.pumpWidget(scene('标题'));
    final state = tester.state<_CounterState>(find.byType(_Counter));
    expect(tester.getSize(find.byType(GroupBox)).width, 260);
    final header = tester.widget<Div>(find.byWidgetPredicate((w) => w is Div && w.child == '标题'));
    expect(header.semantics!.properties.header, true);
    expect(header.style?.fontWeight, isNull);
    expect(tester.getTopLeft(find.byType(_Counter)).dy - tester.getTopLeft(find.byType(GroupBox)).dy, 38);
    await tester.pumpWidget(scene(null));
    expect(tester.state(find.byType(_Counter)), same(state));
    expect(tester.getSize(find.byType(GroupBox)).height, 30);
    await tester.pumpWidget(scene('新标题'));
    expect(tester.state(find.byType(_Counter)), same(state));
  });
  testWidgets('无界宽度按正文收缩，不溢出也不要求外层 Expanded', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: .ltr,
        child: Center(
          child: UnconstrainedBox(
            child: GroupBox(title: 'x', child: SizedBox(width: 80, height: 20)),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GroupBox)).width, 80);
    final header = tester.widget<Div>(find.byKey(const ValueKey(#groupTitle)));
    expect(header.style?.fontWeight, FontWeight.w600);
    expect(header.style?.padding, const EdgeInsets.only(bottom: 8));
    expect(tester.takeException(), isNull);
  });
}

class _Counter extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  Widget build(BuildContext context) => SizedBox(width: 100, height: 30);
}
