import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('单选框示例：点文字和圆点都能切换，分组互斥且不影响独立项', (tester) async {
    Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);
    final radios = find.byWidgetPredicate((w) => w is Radio);
    bool selected(int index) {
      final props = tester.renderObject<RenderDiv>(radios.at(index)).semantics!.properties;
      return index == 0 ? props.toggled! : props.checked!;
    }

    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    await Scroll.reveal(tester.element(label('单选框')));
    await tester.tap(label('单选框'));
    await tester.pumpAndSettle();
    expect(radios, findsNWidgets(4));
    expect(List.generate(4, selected), [false, false, true, false]);
    await tester.tap(label('记住我的选择'));
    await tester.pump();
    await tester.tap(label('宽松'));
    await tester.pump();
    expect(List.generate(4, selected), [true, false, false, true]);
    await tester.tap(label('宽松'));
    await tester.pump();
    expect(selected(3), isTrue);
    await tester.tapAt(tester.getRect(radios.at(1)).centerLeft + const Offset(9, 0));
    await tester.pump();
    expect(List.generate(4, selected), [true, true, false, false]);
  });
}
